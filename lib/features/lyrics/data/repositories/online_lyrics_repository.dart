import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/lyric_model.dart';
import '../../domain/services/lrc_parser.dart';
import '../online_lyrics_client.dart';

typedef _CacheKey = ({LyricsTrack track, LyricSource source});

class OnlineLyricsRepository {
  OnlineLyricsRepository(this._database, this._client);

  final AppDatabase _database;
  final OnlineLyricsClient _client;
  final _inFlight = <_CacheKey, Future<TrackLyrics?>>{};
  final _misses = <_CacheKey, DateTime>{};

  Future<TrackLyrics?> resolve(
    LyricsTrack track,
    List<LyricSource> sources, {
    required int durationMs,
    bool Function()? isCancelled,
  }) async {
    Object? firstError;
    StackTrace? firstStackTrace;
    for (final source in sources) {
      if (isCancelled?.call() == true) return null;
      try {
        final lyrics = await _load(track, source, durationMs);
        if (lyrics != null) return lyrics;
      } catch (error, stackTrace) {
        firstError ??= error;
        firstStackTrace ??= stackTrace;
      }
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace!);
    }
    return null;
  }

  Future<TrackLyrics?> _load(
    LyricsTrack track,
    LyricSource source,
    int durationMs,
  ) {
    final key = (track: track, source: source);
    return _inFlight.putIfAbsent(
      key,
      () => _readOrFetch(key, durationMs).whenComplete(() {
        _inFlight.remove(key);
      }),
    );
  }

  Future<TrackLyrics?> _readOrFetch(_CacheKey key, int durationMs) async {
    final (:track, :source) = key;
    final metadataKey = jsonEncode([
      track.title,
      track.artist,
      track.album,
      track.videoId,
      track.durationMs,
    ]);
    final query = _database.select(_database.onlineLyrics)
      ..where(
        (table) =>
            table.trackId.equals(track.id) &
            table.source.equals(source.value) &
            table.metadataKey.equals(metadataKey),
      );
    final cached = await query.getSingleOrNull();
    final parsed = _parse(track.id, source, cached?.rawText);
    if (parsed != null) return parsed;

    final missUntil = _misses.remove(key);
    if (missUntil != null && missUntil.isAfter(DateTime.now())) {
      _misses[key] = missUntil;
      return null;
    }

    final text = await _client.fetch(track, source, durationMs: durationMs);
    final fetched = _parse(track.id, source, text);
    if (fetched == null) {
      if (_misses.length >= 128) _misses.remove(_misses.keys.first);
      _misses[key] = DateTime.now().add(const Duration(minutes: 5));
      return null;
    }
    await _database
        .into(_database.onlineLyrics)
        .insertOnConflictUpdate(
          OnlineLyricsCompanion.insert(
            trackId: track.id,
            source: source.value,
            metadataKey: metadataKey,
            rawText: text!,
          ),
        );
    return fetched;
  }

  static TrackLyrics? _parse(String trackId, LyricSource source, String? text) {
    final parsed = LrcParser.parse(text);
    if (!parsed.lines.any((line) => line.text.isNotEmpty)) return null;
    return TrackLyrics(
      id: 'online_${source.value}_$trackId',
      trackId: trackId,
      source: source,
      isSynchronized: parsed.isSynchronized,
      rawText: parsed.rawText,
      offsetMs: parsed.offsetMs,
      lines: parsed.lines,
    );
  }
}
