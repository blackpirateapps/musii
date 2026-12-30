import 'package:flutter_test/flutter_test.dart';
import 'package:musii/features/jam/data/jam_chat.dart';
import 'package:musii/features/jam/domain/jam_moment.dart';
import 'package:musii/features/jam/domain/jam_protocol.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_model.dart';
import 'package:musii/features/lyrics/domain/services/lrc_parser.dart';

final _track = JamEntry.trackFromPayload({
  'videoId': 'fixture1234',
  'title': 'Above the Glass',
  'artist': 'Mira Vale',
  'durationMs': 3800000,
});

void main() {
  test(
    'round-trips timestamp, range, Unicode lyrics and lyrics-only moments',
    () {
      final lyrics = JamMomentLyrics(LyricSource.youtubeMusic, false, [
        'Two quiet windows let the daylight in ✨',
        'شمس صغيرة',
      ]);
      for (final moment in [
        JamMoment(_track, startMs: 0),
        JamMoment(_track, startMs: 3732000, endMs: 3744000, lyrics: lyrics),
        JamMoment(_track, lyrics: lyrics),
      ]) {
        expect(JamMoment.tryDecode(moment.toJson())!.toJson(), moment.toJson());
      }
      expect(jamMomentTime(3732000), '1:02:12');
      expect(
        JamMoment(_track, lyrics: lyrics).toJson(),
        isNot(contains('startMs')),
      );
      expect(JamMoment.tryDecode({'schemaVersion': 90}), isNull);
      expect(
        JamMoment.tryDecode({'schemaVersion': 1, 'track': 'invalid'}),
        isNull,
      );
    },
  );

  test('rejects invalid timing and restricted or oversized excerpts', () {
    for (final moment in [
      JamMoment(_track, startMs: -1),
      JamMoment(_track, startMs: _track.durationMs),
      JamMoment(_track, startMs: 2, endMs: 1),
      JamMoment(_track, startMs: 2, endMs: 2),
      JamMoment(_track, startMs: 2000, endMs: 2001),
      JamMoment(_track, startMs: 2000, endMs: 32001),
      JamMoment(_track, endMs: 3000),
      JamMoment(
        _track,
        startMs: 2,
        lyrics: JamMomentLyrics(LyricSource.sidecarLrc, false, ['Line']),
      ),
      JamMoment(
        _track,
        startMs: 2,
        lyrics: JamMomentLyrics(LyricSource.lrclib, false, ['🌖' * 400]),
      ),
      JamMoment(
        _track,
        lyrics: JamMomentLyrics(LyricSource.lrclib, true, ['Line']),
      ),
    ]) {
      expect(moment.toJson(), isNull);
    }
    expect(
      JamMoment(_track, startMs: _track.durationMs - 1).toJson(),
      isNotNull,
    );
  });

  test(
    'maps normalized word and line timing without filling instrumental gaps',
    () {
      final parsed = LrcParser.parse('''
[offset:-500]
[00:03.00]<00:03.00>Paper <00:03.40>stars
[00:05.00]We wait for the blue
[00:24.00]We wait for the blue
[00:24.00]A motionless window
[00:29.00]
[00:39.00]Only a ladder of light
''');
      final lyrics = TrackLyrics(
        id: 'lyrics',
        trackId: _track.id,
        source: LyricSource.lrclib,
        isSynchronized: true,
        lines: parsed.lines,
        offsetMs: parsed.offsetMs,
      );
      expect(jamLyricAt(lyrics, 2499, 60000), isNull);
      final index = jamLyricAt(lyrics, 2650, 60000);
      expect(index, 0);
      expect(lyrics.lines[index!].text, 'Paper stars');
      expect(jamLyricAt(lyrics, 12000, 60000), isNull);
      expect(jamLyricAt(lyrics, 23500, 60000), 3);
      expect(jamLyricAt(lyrics, 30000, 60000), isNull);
      expect(jamLyricAt(lyrics, 58000, 60000), isNull);
      expect(jamLyricEnd(lyrics.lines, 3, 60000), 28500);
    },
  );

  test('line indices preserve repeated occurrences and enforce consecutive selection', () {
    const lyrics = TrackLyrics(
      id: 'plain',
      trackId: 'track',
      source: LyricSource.youtubeMusic,
      isSynchronized: false,
      rawText: 'Paper stars\nPaper stars\nThe window\nThe road\nThe trees',
    );
    final lines = jamMomentLines(lyrics);
    expect(jamLyricAt(lyrics, 2000, 90000), isNull);
    expect(jamChangeLyricSelection(lines, [0], 1), [0, 1]);
    expect(jamChangeLyricSelection(lines, [0, 1], 3), isNull);
    expect(jamChangeLyricSelection(lines, [0, 1, 2, 3], 4), isNull);
    expect(jamChangeLyricSelection(lines, [0, 1, 2, 3], 1), isNull);
    expect(jamChangeLyricSelection(lines, [0, 1, 2, 3], 0), [1, 2, 3]);
  });

  test('chat retries the same payload, preserves drafts, and prunes an expired moment', () {
    var now = 1000;
    final frames = <JamJson>[];
    final chat = JamChat(
      send: (frame) {
        frames.add(frame);
        return true;
      },
      recover: () {},
      serverTime: () => now,
    );
    addTearDown(chat.dispose);
    void ready({bool supported = true}) {
      chat.connect(
        supported: true,
        supportsReplies: true,
        supportsMoments: supported,
      );
      chat.receive({'type': 'chat_replay', 'complete': true, 'highWater': 0});
    }

    chat.start('member');
    ready(supported: false);
    final moment = JamMoment(_track, startMs: 84000);
    expect(chat.submitMoment(moment, '', null), isFalse);
    ready();
    chat.setDraft('Saved draft');
    expect(chat.submitMoment(moment, '', null), isTrue);
    final send = frames.last;
    expect(chat.submitMoment(moment, '', null), isFalse);
    chat.disconnect();
    expect(chat.submitMoment(moment, '', null), isFalse);
    ready();
    chat.retry();
    expect(frames.last, send);
    chat.receive({
      'type': 'chat_message',
      'message': {
        'kind': 'song_moment',
        'sequence': 1,
        'clientId': send['clientId'],
        'senderId': 'member',
        'senderName': 'Host',
        'acceptedAt': now,
        'body': '',
        'moment': moment.toJson(),
      },
    });
    expect(chat.pending, isNull);
    expect(chat.draft, 'Saved draft');
    expect(chat.latestMessage?.moment?.label, '1:24');
    now += 15 * 60000;
    chat.refreshExpiry();
    expect(chat.latestMessage, isNull);
    expect(chat.messageCount, 0);
  });

  test('legacy queue entries decode at zero and moment occurrences keep their own offsets', () {
    final json = {'entryId': 'id', ...JamEntry.trackPayload(_track)!};
    expect(JamEntry.fromJson(json).initialPositionMs, 0);
    expect(
      JamEntry.fromJson({...json, 'initialPositionMs': 12000})
          .initialPositionMs,
      12000,
    );
    expect(
      JamEntry.fromJson({...json, 'initialPositionMs': 21000})
          .initialPositionMs,
      21000,
    );
  });
}
