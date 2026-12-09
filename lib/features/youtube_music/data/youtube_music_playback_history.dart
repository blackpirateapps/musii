import 'dart:async';
import 'dart:math';

import '../../../core/error/failures.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/youtube_music_account.dart';
import 'youtube_music_client.dart';

class YouTubeMusicPlaybackHistory {
  YouTubeMusicPlaybackHistory(
    this._client, {
    required String Function(YouTubeMusicAccount) cookieFor,
    required void Function(YouTubeMusicAccount) onAuthenticationFailure,
    Duration Function()? elapsed,
  }) : _cookieFor = cookieFor,
       _onAuthenticationFailure = onAuthenticationFailure,
       _elapsed = elapsed ?? _monotonicTime();

  final YouTubeMusicClient _client;
  final String Function(YouTubeMusicAccount) _cookieFor;
  final void Function(YouTubeMusicAccount) _onAuthenticationFailure;
  final Duration Function() _elapsed;
  YouTubeMusicAccount? _account;
  int _authorizationVersion = 0;
  _PlaybackListen? _listen;

  static Duration Function() _monotonicTime() {
    final clock = Stopwatch()..start();
    return () => clock.elapsed;
  }

  void configure(YouTubeMusicAccount? account) {
    if (identical(_account, account)) return;
    _account = account;
    _authorizationVersion++;
    _listen = null;
  }

  void update(
    String? videoId, {
    required bool playing,
    required Duration position,
    required double speed,
  }) {
    final account = _account;
    if (account == null || videoId == null) return;
    var listen = _listen;
    if (listen?.videoId != videoId) {
      endSession();
      if (!playing) return;
      _listen = listen = _PlaybackListen(
        videoId,
        account,
        _authorizationVersion,
      );
    }
    if (listen == null || listen.failed) return;

    final now = _elapsed();
    final sample = listen.sample;
    listen.sample = playing ? (time: now, position: position) : null;
    if (sample != null) {
      final delta = position.inMilliseconds - sample.position.inMilliseconds;
      final expected = (now - sample.time).inMilliseconds * speed;
      // A discontinuity can arrive from the player before its state changes.
      if (delta > 0 && delta <= expected + 350) {
        listen.addRange(
          sample.position.inMilliseconds,
          position.inMilliseconds,
        );
      }
    }
    _flush(listen, partial: !playing && listen.started);
  }

  void endSession({bool completed = false}) {
    final listen = _listen;
    _listen = null;
    if (listen != null) _flush(listen, partial: completed || listen.started);
  }

  bool _authorized(_PlaybackListen listen) =>
      listen.authorizationVersion == _authorizationVersion;

  void _flush(_PlaybackListen listen, {bool partial = false}) {
    if (!_authorized(listen) || listen.failed) return;
    if (listen.pending.isEmpty) return;
    listen.flushPartial |= partial;
    if (listen.sending) return;
    final intervalMs = listen.started ? 20000 : 5000;
    if (!listen.flushPartial &&
        listen.pendingMs < intervalMs &&
        listen.pending.length < 20) {
      return;
    }
    final ranges = listen.pending.take(20).toList();
    listen.pending.removeRange(0, ranges.length);
    for (final range in ranges) {
      listen.pendingMs -= range.endMs - range.startMs;
    }
    listen.sending = true;
    listen.started = true;
    if (listen.pending.isEmpty) listen.flushPartial = false;
    unawaited(_send(listen, ranges));
  }

  Future<void> _send(
    _PlaybackListen listen,
    List<YouTubeWatchRange> ranges,
  ) async {
    try {
      final cookie = _cookieFor(listen.account);
      final nonce = listen.nonce ??= _playbackNonce();
      var tracking = listen.tracking;
      final starting = tracking == null;
      if (tracking == null) {
        tracking = await _client.getPlaybackTracking(
          listen.videoId,
          nonce,
          cookie,
        );
        if (!_authorized(listen)) return;
        if (tracking == null) {
          listen.failed = true;
          return;
        }
        listen.tracking = tracking;
        await _client.reportPlayback(
          tracking.playback,
          'playback',
          nonce,
          cookie,
        );
      }
      if (!_authorized(listen)) return;
      await _client.reportPlayback(
        tracking.watchtime,
        'watchtime',
        nonce,
        cookie,
        ranges: ranges,
      );
      final atr = tracking.atr;
      if (starting && _authorized(listen) && atr != null) {
        try {
          await _client.reportPlayback(atr, 'atr', nonce, cookie);
        } on NetworkFailure {
          // Watch time was accepted. An unavailable ATR endpoint can be skipped.
        }
      }
    } on AuthenticationFailure {
      listen.failed = true;
      if (_authorized(listen)) _onAuthenticationFailure(listen.account);
    } catch (_) {
      listen.failed = true;
      AppLogger.debug(
        LogCategory.playback,
        'Could not report YouTube Music history',
      );
    } finally {
      listen.sending = false;
      _flush(listen);
    }
  }

  String _playbackNonce() {
    const alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
    final random = Random.secure();
    return String.fromCharCodes(
      List.generate(
        16,
        (_) => alphabet.codeUnitAt(random.nextInt(alphabet.length)),
      ),
    );
  }
}

class _PlaybackListen {
  _PlaybackListen(this.videoId, this.account, this.authorizationVersion);

  final String videoId;
  final YouTubeMusicAccount account;
  final int authorizationVersion;
  final pending = <YouTubeWatchRange>[];
  int pendingMs = 0;
  ({Duration time, Duration position})? sample;
  bool sending = false;
  bool started = false;
  bool failed = false;
  bool flushPartial = false;
  String? nonce;
  YouTubePlaybackTracking? tracking;

  void addRange(int startMs, int endMs) {
    pendingMs += endMs - startMs;
    if (pending.isNotEmpty && pending.last.endMs == startMs) {
      pending.last = (startMs: pending.last.startMs, endMs: endMs);
    } else {
      pending.add((startMs: startMs, endMs: endMs));
    }
  }
}
