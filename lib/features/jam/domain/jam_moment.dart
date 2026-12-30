import 'dart:convert';
import 'dart:math' as math;

import '../../library/domain/entities/music_entities.dart';
import '../../lyrics/domain/entities/lyric_model.dart';
import '../../lyrics/domain/services/lrc_parser.dart';
import 'jam_protocol.dart';

const jamMomentMaxSegmentMs = 30000;
const jamMomentMaxLyricIntervalMs = 60000;
const jamMomentMaxLyricLines = 4;
const jamMomentMinimumSegmentMs = 1000;

enum JamMomentAction { jump, now, next, append }

bool jamCanShareLyrics(LyricSource source) => switch (source) {
  LyricSource.lrclib ||
  LyricSource.youtubeMusic ||
  LyricSource.netease ||
  LyricSource.qqMusic => true,
  _ => false,
};

String jamMomentTime(int ms) {
  final seconds = ms ~/ 1000;
  final minutes = seconds ~/ 60;
  final remainder = (seconds % 60).toString().padLeft(2, '0');
  return minutes < 60
      ? '$minutes:$remainder'
      : '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}:$remainder';
}

final _lyricControls = RegExp(
  r'[\x00-\x1f\x7f-\x9f\uD800-\uDFFF]',
  unicode: true,
);

class JamMomentLyrics {
  JamMomentLyrics(this.source, this.synchronized, Iterable<String> lines)
    : lines = List.unmodifiable(lines.map((line) => line.trim()));

  final LyricSource source;
  final bool synchronized;
  final List<String> lines;

  bool get valid {
    final text = lines.join('\n');
    return jamCanShareLyrics(source) &&
        lines.isNotEmpty &&
        lines.length <= jamMomentMaxLyricLines &&
        lines.every(
          (line) => line.isNotEmpty && !_lyricControls.hasMatch(line),
        ) &&
        text.runes.length <= 400 &&
        utf8.encode(text).length <= 1024;
  }

  JamJson toJson() => {
    'source': source.value,
    'timing': synchronized ? 'synchronized' : 'manual',
    'lines': lines,
  };
}

class JamMoment {
  const JamMoment(this.track, {this.startMs, this.endMs, this.lyrics});

  final Track track;
  final int? startMs;
  final int? endMs;
  final JamMomentLyrics? lyrics;

  String get label {
    final start = startMs;
    if (start == null) return 'Lyrics';
    final end = endMs;
    return end == null
        ? jamMomentTime(start)
        : '${jamMomentTime(start)}–${jamMomentTime(end)}';
  }

  String get excerpt => '♫ ${track.title} · $label';

  JamJson? toJson() {
    final song = JamEntry.trackPayload(track, allowUnknownDuration: true);
    final start = startMs;
    final end = endMs;
    final excerpt = lyrics;
    final timed = excerpt?.synchronized == true;
    if (song == null || (excerpt != null && !excerpt.valid)) return null;
    if (start == null) {
      if (excerpt == null || timed || end != null) return null;
    } else if (start < 0 ||
        start >= (track.durationMs > 0 ? track.durationMs : 7200000) ||
        (end != null &&
            (end > track.durationMs ||
                end - start < (timed ? 1 : jamMomentMinimumSegmentMs) ||
                end - start >
                    (timed
                        ? jamMomentMaxLyricIntervalMs
                        : jamMomentMaxSegmentMs)))) {
      return null;
    }
    return {
      'schemaVersion': 1,
      'track': song,
      'startMs': ?start,
      'endMs': ?end,
      if (excerpt != null) 'lyrics': excerpt.toJson(),
    };
  }

  static JamMoment? tryDecode(Object? json) {
    if (json is! JamJson ||
        json['schemaVersion'] != 1 ||
        json['track'] is! JamJson) {
      return null;
    }
    try {
      JamMomentLyrics? lyrics;
      if (json['lyrics'] case final JamJson excerpt) {
        final timing = excerpt['timing'];
        if (timing != 'synchronized' && timing != 'manual') return null;
        lyrics = JamMomentLyrics(
          LyricSource.fromString(excerpt['source'] as String),
          timing == 'synchronized',
          (excerpt['lines'] as List).cast<String>(),
        );
      } else if (json['lyrics'] != null) {
        return null;
      }
      final moment = JamMoment(
        JamEntry.trackFromPayload(json['track'] as JamJson),
        startMs: json['startMs'] as int?,
        endMs: json['endMs'] as int?,
        lyrics: lyrics,
      );
      return moment.toJson() == null ? null : moment;
    } on TypeError {
      return null;
    }
  }
}

List<LyricLine> jamMomentLines(TrackLyrics lyrics) {
  if (lyrics.isSynchronized || lyrics.rawText == null) return lyrics.lines;
  return LrcParser.parse(lyrics.rawText!).lines;
}

/// Parsed timestamps already include the LRC offset. Empty rows remain timing
/// boundaries, and repeated lines retain their occurrence indices.
int? jamLyricEnd(List<LyricLine> lines, int index, int durationMs) {
  final line = lines[index];
  final start = math.max(0, line.timestampMs);
  if (start >= durationMs) return null;
  final next = lines
      .skip(index + 1)
      .map((line) => line.timestampMs)
      .where((position) => position > start)
      .firstOrNull;
  final estimatedEnd = estimatedLyricEndMs(lines, index);
  final end = line.hasWords || next == null || next - estimatedEnd >= 3500
      ? math.min(estimatedEnd, next ?? durationMs)
      : next;
  return end > start ? math.min(end, durationMs) : null;
}

int? jamLyricAt(TrackLyrics lyrics, int positionMs, int durationMs) {
  final index = lyrics.findActiveIndex(Duration(milliseconds: positionMs));
  if (index < 0 || lyrics.lines[index].text.trim().isEmpty) return null;
  final end = jamLyricEnd(lyrics.lines, index, durationMs);
  return end != null && positionMs < end ? index : null;
}

List<int>? jamChangeLyricSelection(
  List<LyricLine> lines,
  List<int> selected,
  int index,
) {
  if (index < 0 || index >= lines.length || lines[index].text.trim().isEmpty) {
    return null;
  }
  if (selected.isEmpty) return [index];
  if (index == selected.first) return selected.skip(1).toList();
  if (index == selected.last) {
    return selected.take(selected.length - 1).toList();
  }
  if (selected.length >= jamMomentMaxLyricLines) return null;
  if (index == selected.first - 1) return [index, ...selected];
  if (index == selected.last + 1) return [...selected, index];
  return null;
}
