import 'package:flutter_test/flutter_test.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_image_options.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_model.dart';
import 'package:musii/features/lyrics/domain/services/lrc_parser.dart';
import 'package:musii/features/lyrics/domain/services/lyric_image_selection.dart';

const _track = Track(
  id: 'song',
  sourceId: 'library',
  title: 'Paper Kites',
  normalizedTitle: 'paper kites',
  durationMs: 41000,
  artworkPath: '/cache/local-cover.jpg',
);
const _policy = LyricImagePolicy();

TrackLyrics _lyrics(
  String text, {
  LyricSource source = LyricSource.sidecarLrc,
}) {
  final parsed = LrcParser.parse(text);
  return TrackLyrics(
    id: 'stored',
    trackId: 'song',
    source: source,
    isSynchronized: parsed.isSynchronized,
    rawText: parsed.rawText,
    lines: parsed.lines,
  );
}

LyricImageSelection _session(TrackLyrics lyrics, {Track track = _track}) =>
    LyricImageSelection(
      LyricImageSnapshot(
        track: track,
        lyrics: lyrics,
        rows: lyricImageRows(lyrics),
        queueItemId: 'occurrence-two',
      ),
    );

void main() {
  test(
    'active selection uses sung timing, with no future or instrumental row',
    () {
      final selection = _session(
        _lyrics(
          '[00:02.00]Paper kites\n[00:07.00]\n[00:09.00]A violet sky\n'
          '[00:17.00]The window glows',
        ),
      );
      final snapshot = selection.snapshot;
      int? at(int ms) => snapshot.activeRow(Duration(milliseconds: ms));
      expect(at(1999), isNull);
      expect(at(2500), 0);
      expect(at(7000), isNull);
      expect(at(9300), 2);
      expect(at(15300), isNull);
      expect(at(40000), isNull);
      expect(
        _session(_lyrics('Dawn passes')).snapshot.activeRow(Duration.zero),
        isNull,
      );
    },
  );

  test('word-timed export uses original line text and real stanza spacing', () {
    final selection = _session(
      _lyrics(
        '[ti:Paper Kites]\n'
        '[00:03.00]<00:03.00>A  <00:03.50>quiet shore.\n\n\n'
        '[00:09.00]<00:09.00>My <00:09.40>window glows.',
      ),
    );
    expect(selection.snapshot.activeRow(const Duration(milliseconds: 3500)), 0);
    expect(
      selection.snapshot.activeRow(const Duration(milliseconds: 4300)),
      isNull,
    );
    selection.toggle(0, _policy);
    selection.toggle(1, _policy);
    final excerpt = selection.excerpt(_policy, confirmed: true)!;
    expect(excerpt.lines, ['A  quiet shore.', '', '', 'My window glows.']);
    expect(excerpt.timing, (positionMs: 3000, durationMs: 41000));
    expect(excerpt.lineCount, 2);
  });

  test(
    'plain ranges preserve occurrences and gaps through extension and trim',
    () {
      final selection = _session(
        _lyrics(
          '   A kite unfolds.  \n\n\nPaper kites\nThe valley listens\nPaper kites\n'
          'One last ribbon\nAcross the road',
        ),
      );
      expect(selection.toggle(0, _policy), LyricImageSelectionChange.changed);
      expect(selection.toggle(5, _policy), LyricImageSelectionChange.changed);
      final first = selection.excerpt(_policy, confirmed: true)!;
      expect(first.lines, [
        '   A kite unfolds.  ',
        '',
        '',
        'Paper kites',
        'The valley listens',
        'Paper kites',
        'One last ribbon',
      ]);
      expect(first.lineCount, 5);
      expect(first.timing, isNull);
      expect(selection.toggle(6, _policy), LyricImageSelectionChange.limit);
      expect(selection.count, 5);
      selection.toggle(3, _policy);
      expect(selection.excerpt(_policy, confirmed: true)!.lineCount, 2);
      expect(selection.contains(2), isTrue);
      expect(selection.contains(4), isFalse);
      selection.toggle(0, _policy);
      expect(selection.count, 1);
      selection.toggle(2, _policy);
      expect(selection.count, 0);
      selection.toggle(4, _policy);
      selection.clear();
      expect(selection.excerpt(_policy, confirmed: true), isNull);
      expect(first.lineCount, 5);
      expect(() => first.lines.clear(), throwsUnsupportedError);
    },
  );

  test(
    'instrumental or invalid content blocks ranges instead of being skipped',
    () {
      final selection = _session(
        _lyrics('Rain falls\n♪ Instrumental\nThe city wakes.'),
      );
      selection.toggle(0, _policy);
      expect(selection.toggle(2, _policy), LyricImageSelectionChange.excluded);
      expect(selection.count, 1);
      expect(selection.toggle(1, _policy), LyricImageSelectionChange.excluded);
      expect(
        lyricImageRows(_lyrics('♪\n...\n[ar:Metadata]'))
            .any((row) => row.selectable),
        isFalse,
      );
    },
  );

  test(
    'excerpts require confirmation, verified provenance and current limits',
    () {
      const tighter = LyricImagePolicy(maxLines: 1, maxCharacters: 6);
      final selection = _session(_lyrics('Rain\nThe city wakes.'));
      expect(selection.toggle(0, tighter), LyricImageSelectionChange.changed);
      expect(selection.toggle(1, tighter), LyricImageSelectionChange.limit);
      expect(selection.excerpt(tighter, confirmed: false), isNull);
      selection.toggle(1, _policy);
      expect(selection.excerpt(tighter, confirmed: true), isNull);
      final unknown = _session(_lyrics('Rain', source: LyricSource.none));
      unknown.toggle(0, _policy);
      expect(unknown.excerpt(_policy, confirmed: true), isNull);
      expect(_policy.allowsArtwork(_track), isTrue);
      expect(
        _policy.allowsArtwork(_track.copyWith(youtubeVideoId: 'video')),
        isFalse,
      );
    },
  );

  test('all approved online sources require a real title and artist', () {
    final credited = _track.copyWith(artistName: 'The Cloud Surveyors');
    for (final source in [
      LyricSource.lrclib,
      LyricSource.youtubeMusic,
      LyricSource.netease,
      LyricSource.qqMusic,
    ]) {
      final lyrics = _lyrics('Rain comes softly.', source: source);
      final selection = _session(lyrics, track: credited);
      selection.toggle(0, _policy);
      final excerpt = selection.excerpt(_policy, confirmed: false)!;
      expect(excerpt.requiresFullCredits, isTrue);
      expect(excerpt.snapshot.track.title, 'Paper Kites');
      expect(excerpt.snapshot.track.artistName, 'The Cloud Surveyors');
      for (final missing in [
        _track,
        _track.copyWith(artistName: 'Unknown Artist'),
        credited.copyWith(title: '   '),
      ]) {
        final missingCredit = _session(lyrics, track: missing);
        missingCredit.toggle(0, _policy);
        expect(missingCredit.excerpt(_policy, confirmed: true), isNull);
      }
    }
  });

  test(
    'edits to the lyric revision and live track cannot mutate a snapshot',
    () {
      final mutable = [
        const LyricLine(timestampMs: 5000, text: 'A kite unfolds.'),
      ];
      final lyrics = TrackLyrics(
        id: 'stored',
        trackId: _track.id,
        source: LyricSource.embeddedSynced,
        isSynchronized: true,
        lines: mutable,
      );
      final session = _session(lyrics);
      session.toggle(0, _policy);
      final card = session.excerpt(_policy, confirmed: true)!;
      expect(session.snapshot.matches(lyrics), isTrue);
      mutable[0] = const LyricLine(timestampMs: 4000, text: 'Another revision');
      expect(session.snapshot.matches(lyrics), isFalse);
      expect(card.lines.single, 'A kite unfolds.');
      expect(card.snapshot.queueItemId, 'occurrence-two');
      expect(card.snapshot.track.title, 'Paper Kites');
      expect(card.snapshot.track.artworkPath, '/cache/local-cover.jpg');
      expect(
        _track.copyWith(artworkPath: '/new-cover').artworkPath,
        isNot(card.snapshot.track.artworkPath),
      );
      final unknown = _session(
        _lyrics('[00:02.00]Rain'),
        track: _track.copyWith(durationMs: 0),
      );
      unknown.toggle(0, _policy);
      expect(unknown.excerpt(_policy, confirmed: true)?.timing, isNull);
    },
  );

  test('settings restore compatible defaults and only contain presentation options', () {
    expect(LyricImageOptions.decode('broken').format, LyricImageFormat.story);
    final decoded = LyricImageOptions.decode(
      '{"format":"invalid","style":"minimal","palette":1,"thumbnail":false,"light":true}',
    );
    expect(decoded.style, LyricImageStyle.minimal);
    expect(decoded.palette, LyricImagePalette.album);
    expect(decoded.format, LyricImageFormat.story);
    expect(decoded.thumbnail, isFalse);
    expect(decoded.light, isTrue);
    expect(
      LyricImageOptions.decode(decoded.encode()).encode(),
      decoded.encode(),
    );
  });
}
