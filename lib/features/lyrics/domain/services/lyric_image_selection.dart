import 'dart:math' as math;

import '../../../library/domain/entities/music_entities.dart';
import '../entities/lyric_model.dart';
import 'lrc_parser.dart';

enum LyricImageEligibility { library, creditedOnline, unavailable }

class LyricImagePolicy {
  const LyricImagePolicy({this.maxLines = 5, this.maxCharacters = 1800})
    : assert(maxLines > 0 && maxLines <= 5),
      assert(maxCharacters > 0);

  final int maxLines;
  final int maxCharacters;

  LyricImageEligibility source(LyricSource source) => switch (source) {
    LyricSource.embeddedSynced ||
    LyricSource.embeddedPlain ||
    LyricSource.sidecarLrc => LyricImageEligibility.library,
    LyricSource.youtubeMusic ||
    LyricSource.lrclib ||
    LyricSource.netease ||
    LyricSource.qqMusic => LyricImageEligibility.creditedOnline,
    LyricSource.none => LyricImageEligibility.unavailable,
  };

  bool allowsLyrics(Track track, LyricSource provenance) =>
      switch (source(provenance)) {
        LyricImageEligibility.library => true,
        LyricImageEligibility.creditedOnline =>
          track.title.trim().isNotEmpty &&
              (track.artistName?.trim().isNotEmpty ?? false) &&
              track.artistName!.trim().toLowerCase() != 'unknown artist',
        LyricImageEligibility.unavailable => false,
      };

  bool allowsArtwork(Track track) =>
      track.youtubeVideoId == null && (track.artworkPath?.isNotEmpty ?? false);
}

enum LyricImageRowKind { lyric, stanza, excluded }

final _placeholder = RegExp(
  r'^(?:[\s♪♫♬.·•…\-–—]+|[\s♪♫♬\[(]*instrumental[\s♪♫♬\])]*)$',
  caseSensitive: false,
);
final _markup = RegExp(
  r'\[(?:[a-z]+\s*:|\d+:\d)|<\d+:\d|^v1:',
  caseSensitive: false,
);
final _invalidControl = RegExp(r'[\x00-\x08\x0A-\x1F\x7F-\x9F]');

class LyricImageRow {
  const LyricImageRow(
    this.text,
    this.kind, {
    this.timestampMs,
    this.stanzaBefore = 0,
  });

  factory LyricImageRow.fromLine(
    LyricLine line, {
    required bool synced,
    int stanzaBefore = 0,
  }) {
    final text = line.text.trim();
    final kind = text.isEmpty && !synced
        ? LyricImageRowKind.stanza
        : text.isEmpty ||
              _placeholder.hasMatch(text) ||
              _markup.hasMatch(text) ||
              _invalidControl.hasMatch(line.text)
        ? LyricImageRowKind.excluded
        : LyricImageRowKind.lyric;
    return LyricImageRow(
      line.text,
      kind,
      timestampMs: synced ? line.timestampMs : null,
      stanzaBefore: stanzaBefore,
    );
  }

  final String text;
  final LyricImageRowKind kind;
  final int? timestampMs;
  final int stanzaBefore;
  bool get selectable => kind == LyricImageRowKind.lyric;
}

/// Canonical occurrences stay indexed like the normal sheet. Raw library
/// material restores whitespace only when it agrees with the parsed revision.
List<LyricImageRow> lyricImageRows(TrackLyrics lyrics) {
  final raw = lyrics.rawText;
  final canonical = !lyrics.isSynchronized && raw != null
      ? LrcParser.parse(raw).lines
      : lyrics.lines;
  final spaced = raw == null
      ? null
      : LrcParser.parse(raw, preserveSpacing: true);
  final ordinary = lyrics.isSynchronized && raw != null
      ? LrcParser.parse(raw)
      : null;
  final useRaw =
      spaced != null &&
      spaced.isSynchronized == lyrics.isSynchronized &&
      (!lyrics.isSynchronized ||
          (ordinary!.lines.length == canonical.length &&
              spaced.lines.length == canonical.length &&
              Iterable.generate(canonical.length).every(
                (i) =>
                    ordinary.lines[i].text == canonical[i].text &&
                    ordinary.lines[i].timestampMs == canonical[i].timestampMs,
              )));
  if (!lyrics.isSynchronized && useRaw) {
    return [
      for (var i = 0; i < spaced.lines.length; i++)
        LyricImageRow.fromLine(
          spaced.lines[i],
          synced: false,
          stanzaBefore: spaced.stanzaBreaksBefore[i] ?? 0,
        ),
    ];
  }
  return [
    for (var i = 0; i < canonical.length; i++)
      LyricImageRow.fromLine(
        useRaw ? spaced.lines[i] : canonical[i],
        synced: lyrics.isSynchronized,
        stanzaBefore: useRaw ? spaced.stanzaBreaksBefore[i] ?? 0 : 0,
      ),
  ];
}

class LyricImageSnapshot {
  LyricImageSnapshot({
    required this.track,
    required TrackLyrics lyrics,
    required Iterable<LyricImageRow> rows,
    this.queueItemId,
    int? durationMs,
  }) : durationMs = durationMs ?? track.durationMs,
       _offsetMs = lyrics.offsetMs,
       lyricId = lyrics.id,
       source = lyrics.source,
       synchronized = lyrics.isSynchronized,
       _raw = lyrics.rawText,
       _lines = List.unmodifiable(
         lyrics.lines.map(
           (line) => LyricLine(
             timestampMs: line.timestampMs,
             text: line.text,
             sequence: line.sequence,
             words: List.unmodifiable(line.words),
           ),
         ),
       ),
       rows = List.unmodifiable(rows);

  final Track track;
  final String? queueItemId;
  final int durationMs;
  final int _offsetMs;
  final String lyricId;
  final LyricSource source;
  final bool synchronized;
  final String? _raw;
  final List<LyricLine> _lines;
  final List<LyricImageRow> rows;

  bool matches(TrackLyrics? lyrics) =>
      lyrics != null &&
      lyrics.trackId == track.id &&
      lyrics.id == lyricId &&
      lyrics.source == source &&
      lyrics.isSynchronized == synchronized &&
      lyrics.rawText == _raw &&
      lyrics.offsetMs == _offsetMs &&
      lyrics.lines.length == _lines.length &&
      Iterable.generate(_lines.length)
          .every((i) => lyrics.lines[i] == _lines[i]);

  int? activeRow(Duration position) {
    if (!synchronized) return null;
    final index = TrackLyrics.calculateActiveIndex(_lines, position);
    if (index < 0 || !rows[index].selectable) return null;
    final line = _lines[index];
    final end = index + 1 < _lines.length
        ? math.min(
            estimatedLyricEndMs(_lines, index),
            _lines[index + 1].timestampMs,
          )
        : estimatedLyricEndMs(_lines, index);
    final ms = position.inMilliseconds;
    if (ms >= end || (durationMs > 0 && ms >= durationMs)) {
      return null;
    }
    if (line.hasWords &&
        !line.words.any((word) => ms >= word.startMs && ms < word.endMs)) {
      return null;
    }
    return index;
  }
}

enum LyricImageSelectionChange { changed, excluded, limit }

class LyricImageSelection {
  LyricImageSelection(this.snapshot);

  final LyricImageSnapshot snapshot;
  int? _first;
  int? _last;
  int _count = 0;
  int get count => _count;

  bool contains(int index) =>
      _first != null &&
      index >= _first! &&
      index <= _last! &&
      snapshot.rows[index].selectable;

  void clear() {
    _first = _last = null;
    _count = 0;
  }

  LyricImageSelectionChange toggle(int index, LyricImagePolicy policy) {
    final rows = snapshot.rows;
    if (!rows[index].selectable) return LyricImageSelectionChange.excluded;
    final first = _first ?? index;
    final last = _last ?? index;
    var start = math.min(first, index);
    var end = math.max(last, index);
    if (contains(index)) {
      if (first == last) {
        clear();
        return LyricImageSelectionChange.changed;
      }
      if (index == first) {
        start = _nextLyric(first + 1, 1);
      } else if (index == last) {
        end = _nextLyric(last - 1, -1);
      } else {
        // Measure distance in logical lines. A tie keeps the earlier side.
        final earlier = rows
            .getRange(first, index)
            .where((row) => row.selectable)
            .length;
        if (earlier <= count - earlier - 1) {
          end = _nextLyric(index - 1, -1);
        } else {
          start = _nextLyric(index + 1, 1);
        }
      }
    }

    var newCount = 0;
    var length = 0;
    for (var i = start; i <= end; i++) {
      final row = rows[i];
      if (row.kind == LyricImageRowKind.excluded) {
        return LyricImageSelectionChange.excluded;
      }
      if (row.selectable) newCount++;
      length += row.text.runes.length + (i == start ? 0 : 1 + row.stanzaBefore);
      if (newCount > policy.maxLines || length > policy.maxCharacters) {
        return LyricImageSelectionChange.limit;
      }
    }
    _first = start;
    _last = end;
    _count = newCount;
    return LyricImageSelectionChange.changed;
  }

  int _nextLyric(int index, int step) {
    while (!snapshot.rows[index].selectable) {
      index += step;
    }
    return index;
  }

  LyricImageExcerpt? excerpt(
    LyricImagePolicy policy, {
    required bool confirmed,
  }) {
    final first = _first;
    final needsConfirmation =
        policy.source(snapshot.source) == LyricImageEligibility.library;
    if (first == null ||
        !policy.allowsLyrics(snapshot.track, snapshot.source) ||
        (needsConfirmation && !confirmed)) {
      return null;
    }
    final lines = <String>[];
    for (var i = first; i <= _last!; i++) {
      final row = snapshot.rows[i];
      if (row.kind == LyricImageRowKind.excluded) return null;
      if (i != first) lines.addAll(List.filled(row.stanzaBefore, ''));
      lines.add(row.text);
    }
    if (count > policy.maxLines ||
        lines.join('\n').runes.length > policy.maxCharacters) {
      return null;
    }
    final time = snapshot.rows[first].timestampMs;
    final duration = snapshot.durationMs;
    return LyricImageExcerpt._(
      snapshot,
      List.unmodifiable(lines),
      count,
      requiresFullCredits: !needsConfirmation,
      timing: time != null && time >= 0 && time < duration
          ? (positionMs: time, durationMs: duration)
          : null,
    );
  }
}

class LyricImageExcerpt {
  const LyricImageExcerpt._(
    this.snapshot,
    this.lines,
    this.lineCount, {
    required this.requiresFullCredits,
    required this.timing,
  });

  final LyricImageSnapshot snapshot;
  final List<String> lines;
  final int lineCount;
  final bool requiresFullCredits;
  final ({int positionMs, int durationMs})? timing;
}
