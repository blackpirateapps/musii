import 'dart:async';

import '../../library/domain/entities/music_entities.dart';
import 'listenbrainz_api.dart';
import 'listenbrainz_repository.dart';

class ListenBrainzPlaybackCoordinator {
  ListenBrainzPlaybackCoordinator(
    this._repository, {
    Duration Function()? elapsed,
    DateTime Function()? now,
  }) : _elapsed = elapsed ?? _monotonicTime(),
       _now = now ?? DateTime.now;

  final ListenBrainzRepository _repository;
  final Duration Function() _elapsed;
  final DateTime Function() _now;
  _ListeningSession? _session;

  static Duration Function() _monotonicTime() {
    final clock = Stopwatch()..start();
    return () => clock.elapsed;
  }

  void update(
    Track track, {
    required bool playing,
    required Duration? duration,
  }) {
    final durationMs = duration != null && duration > Duration.zero
        ? duration.inMilliseconds
        : track.durationMs;
    var session = _session;
    if (session?.trackId != track.id) {
      if (!playing) return;
      session = _ListeningSession(
        track.id,
        _now().millisecondsSinceEpoch ~/ 1000,
      );
      _session = session;
      final nowPlaying = listenBrainzPayload(track, durationMs: durationMs);
      if (nowPlaying != null) {
        final started = session;
        unawaited(
          _repository.sendPlayingNow(
            nowPlaying,
            isCurrent: () =>
                identical(_session, started) && started.resumedAt != null,
          ),
        );
      }
    }
    if (session == null) return;

    final now = _elapsed();
    final resumedAt = session.resumedAt;
    final played =
        session.played + (resumedAt == null ? Duration.zero : now - resumedAt);
    if (playing) {
      session.resumedAt ??= now;
    } else {
      session.played = played;
      session.resumedAt = null;
    }

    // Time spent paused, buffering, or seeking past audio cannot earn a listen.
    final thresholdMs = durationMs <= 0
        ? 240000
        : ((durationMs + 1) ~/ 2).clamp(1, 240000);
    if (session.recorded || played.inMilliseconds < thresholdMs) return;
    final payload = listenBrainzPayload(
      track,
      durationMs: durationMs,
      listenedAt: session.listenedAt,
      playedMs: played.inMilliseconds,
    );
    if (payload == null) return;
    session.recorded = true;
    unawaited(
      _repository.recordListen(
        trackId: track.id,
        listenedAt: session.listenedAt,
        payload: payload,
      ),
    );
  }

  void endSession() => _session = null;
}

class _ListeningSession {
  _ListeningSession(this.trackId, this.listenedAt);

  final String trackId;
  final int listenedAt;
  Duration played = Duration.zero;
  Duration? resumedAt;
  bool recorded = false;
}
