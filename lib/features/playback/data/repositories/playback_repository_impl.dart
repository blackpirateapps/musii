import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:drift/drift.dart' as drift;
import 'package:just_audio/just_audio.dart';

import '../../../../core/database/app_database.dart' hide PlaybackState;
import '../../../../core/error/failures.dart';
import '../../../../core/filesystem/app_file_system.dart';
import '../../../../core/logging/app_logger.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../cache/domain/entities/cache_entry.dart';
import '../../../jam/domain/jam_protocol.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../last_fm/data/services/last_fm_playback_coordinator.dart';
import '../../../listenbrainz/data/listenbrainz_playback_coordinator.dart';
import '../../../metadata/domain/services/metadata_normalization_service.dart';
import '../../../playlists/domain/entities/playlist_entities.dart';
import '../../../recently_played/data/repositories/recently_played_repository_impl.dart';
import '../../../youtube_music/data/youtube_music_album_lookup.dart';
import '../../../youtube_music/data/youtube_music_client.dart';
import '../../../youtube_music/data/youtube_music_playback_history.dart';
import '../../domain/entities/playback_repository.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/entities/sleep_timer.dart';

class MusiiAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AudioPlayer _player;
  final CacheRepository _cacheRepository;
  final RecentlyPlayedRepository _recentlyPlayedRepository;
  final AppDatabase _database;
  final ConnectivityService _connectivityService;
  final YouTubeMusicClient _youtubeMusic;
  final SoloSleepTimerController _sleepTimer;
  LastFmPlaybackCoordinator? _lastFmCoordinator;
  JamPlaybackDelegate? _jam;
  String? _jamEntryId;
  String? _jamStartedEntry;
  String? _jamCompletedEntry;
  ({
    PlayerStateSnapshot snapshot,
    List<QueueItem> originalOrder,
    int nextCount,
  })?
  _solo;
  ListenBrainzPlaybackCoordinator? listenBrainzCoordinator;
  YouTubeMusicPlaybackHistory? youtubeMusicHistory;

  List<QueueItem> _currentQueue = [];
  int _currentIndex = 0;
  AudioRepeatMode _repeatMode = AudioRepeatMode.off;
  bool _shuffleMode = false;
  List<QueueItem> _unshuffledQueue = [];
  int _playNextCount = 0;
  int _loadGeneration = 0;
  String? _loadedTrackId;
  String? _loadingTrackId;
  bool _retryingStream = false;

  final StreamController<PlayerStateSnapshot> _stateController =
      StreamController<PlayerStateSnapshot>.broadcast();

  PlayerStateSnapshot _snapshot = const PlayerStateSnapshot();

  MusiiAudioHandler({
    required CacheRepository cacheRepository,
    required RecentlyPlayedRepository recentlyPlayedRepository,
    required AppDatabase database,
    ConnectivityService? connectivityService,
    LastFmPlaybackCoordinator? lastFmCoordinator,
    this.listenBrainzCoordinator,
    this.youtubeMusicHistory,
    YouTubeMusicClient youtubeMusic = const YouTubeMusicClient(),
    AudioPlayer? player,
    SoloSleepTimerController? sleepTimer,
  }) : _player = player ?? AudioPlayer(),
       _sleepTimer = sleepTimer ?? SoloSleepTimerController(),
       _cacheRepository = cacheRepository,
       _recentlyPlayedRepository = recentlyPlayedRepository,
       _database = database,
       _connectivityService = connectivityService ?? ConnectivityService(),
       _youtubeMusic = youtubeMusic,
       _lastFmCoordinator = lastFmCoordinator {
    _initAudioSession();
    _listenToPlayerEvents();
  }

  set lastFmCoordinator(LastFmPlaybackCoordinator? coordinator) =>
      _lastFmCoordinator = coordinator;

  PlayerStateSnapshot get currentSnapshot => _snapshot;
  Stream<PlayerStateSnapshot> get snapshotStream => _stateController.stream;

  bool setSleepTimer({required int minutes, bool finishCurrentSong = true}) {
    if (_jam != null || !sleepTimerMinutes.contains(minutes)) return false;
    _sleepTimer.start(
      SoloSleepTimer.timed(
        minutes: minutes,
        endsAt: DateTime.now().add(Duration(minutes: minutes)),
        finishCurrentSong: finishCurrentSong,
      ),
      () {
        final item = _currentQueueItem;
        if (finishCurrentSong &&
            item != null &&
            item.track.id == _loadedTrackId &&
            _player.playing) {
          _sleepTimer.finishSong(item.id);
        } else {
          _sleepTimer.cancel();
          unawaited(pause());
        }
      },
    );
    return true;
  }

  Future<void> _initAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());

      session.becomingNoisyEventStream.listen((_) {
        final jam = _jam;
        if (jam == null) {
          unawaited(pause());
        } else {
          jam.suspendLocally();
        }
      });
      session.interruptionEventStream.listen((event) {
        if (event.begin && event.type != AudioInterruptionType.duck) {
          _jam?.suspendLocally();
        }
      });
    } catch (e) {
      AppLogger.warning(
        LogCategory.playback,
        'Failed to configure AudioSession',
        e,
      );
    }
  }

  bool get jamReady =>
      _loadedTrackId != null &&
      _player.processingState == ProcessingState.ready &&
      !_snapshot.hasLoadError;

  bool get jamLoaded =>
      jamReady ||
      (_loadedTrackId != null &&
          _player.processingState == ProcessingState.completed);

  Duration get jamPosition => _player.position;
  Duration? get jamDuration => _player.duration;

  Duration? verifiedJamPosition(Track track) =>
      _loadedTrackId == track.id && _loadingTrackId == null
      ? _player.position
      : null;

  Future<bool> beginJam(
    JamPlaybackDelegate delegate, {
    JamSnapshot? createdRoom,
  }) async {
    if (_jam != null) return false;
    _sleepTimer.cancel();
    final current = _snapshot.currentTrack;
    final anchor = createdRoom?.active;
    final continueTrack =
        createdRoom != null &&
        current != null &&
        !_snapshot.hasLoadError &&
        _player.processingState != ProcessingState.idle &&
        _player.processingState != ProcessingState.completed &&
        verifiedJamPosition(current) != null &&
        (anchor == null
            ? _player.playing
            : anchor.videoId == current.youtubeVideoId);
    final soloState = _snapshot.copyWith(
      position: _loadedTrackId != null ? _player.position : _snapshot.position,
      isPlaying: false,
      isBuffering: false,
      isLoadingTrack: false,
    );
    _solo = (
      snapshot: soloState,
      originalOrder: List.of(_unshuffledQueue),
      nextCount: _playNextCount,
    );
    final savedPosition = _persistState();
    _jam = delegate;
    _cacheRepository.setJamCacheWindow(const []);
    if (continueTrack) {
      _jamEntryId = anchor?.entryId;
      if (_player.playing) _jamStartedEntry = _jamEntryId;
      updateJamControls();
      await savedPosition;
      return true;
    }
    _updateListeningPlayback(playing: false);
    listenBrainzCoordinator?.endSession();
    youtubeMusicHistory?.endSession();
    _loadGeneration++;
    _loadedTrackId = _loadingTrackId = null;
    _cacheRepository.setCurrentlyPlayingTrackId(null);
    await _player.pause();
    if (_jam != delegate) return false;
    _currentQueue = [];
    _unshuffledQueue = [];
    _currentIndex = _playNextCount = 0;
    _shuffleMode = false;
    _repeatMode = AudioRepeatMode.off;
    _syncMediaQueue();
    mediaItem.add(null);
    _emitSnapshot(const PlayerStateSnapshot());
    _broadcastPlaybackState();
    await savedPosition;
    return false;
  }

  Future<void> endJam(JamPlaybackDelegate delegate) async {
    final solo = _solo;
    if (solo == null || _jam != delegate) return;
    _cacheRepository.setJamCacheWindow(null);
    _updateListeningPlayback(playing: false);
    listenBrainzCoordinator?.endSession();
    youtubeMusicHistory?.endSession();
    _loadGeneration++;
    _loadedTrackId = _loadingTrackId = null;
    _jamEntryId = _jamStartedEntry = _jamCompletedEntry = null;
    try {
      await _player.stop();
      await _player.setSpeed(1);
    } catch (_) {
      // Restore the solo selection even if the local player was interrupted.
    }
    _cacheRepository.setCurrentlyPlayingTrackId(null);
    _jam = null;
    _solo = null;
    _currentQueue = List.of(solo.snapshot.queueItems);
    _unshuffledQueue = solo.originalOrder;
    _currentIndex = solo.snapshot.queueIndex;
    _playNextCount = solo.nextCount;
    _repeatMode = solo.snapshot.repeatMode;
    _shuffleMode = solo.snapshot.shuffleMode;
    _syncMediaQueue();
    final track = solo.snapshot.currentTrack;
    mediaItem.add(track == null ? null : _toMediaItem(track));
    _emitSnapshot(solo.snapshot);
    _broadcastPlaybackState(isRestore: track != null);
    await _persistState();
  }

  void updateJamControls() {
    if (_jam == null) return;
    _emitSnapshot(_snapshot);
    _broadcastPlaybackState();
  }

  void setJamCacheWindow(JamPlaybackDelegate delegate, List<String> trackIds) {
    if (_jam == delegate) _cacheRepository.setJamCacheWindow(trackIds);
  }

  Future<void> cacheUpcomingJamTrack(
    JamPlaybackDelegate delegate,
    Track track,
  ) async {
    if (_jam == delegate) await _cacheRepository.cacheUpcomingJamTrack(track);
  }

  Future<YouTubeAudioStream?> prefetchJamTrack(
    String videoId, {
    bool skipCached = false,
  }) async {
    try {
      if (skipCached &&
          await _cacheRepository.isTrackCached('youtube_$videoId')) {
        return null;
      }
      return await _youtubeMusic.resolveAudio(videoId);
    } catch (_) {
      return null;
    }
  }

  Future<void> prepareJamTrack(
    JamPlaybackDelegate delegate,
    String entryId,
    Track track, {
    required Duration position,
    required bool Function() stillCurrent,
    Future<YouTubeAudioStream?>? prefetched,
  }) async {
    if (_jam != delegate || !stillCurrent()) return;
    _jamEntryId = entryId;
    _currentQueue = [QueueItem(id: entryId, track: track)];
    _unshuffledQueue = [];
    _currentIndex = _playNextCount = 0;
    _shuffleMode = false;
    _repeatMode = AudioRepeatMode.off;
    _syncMediaQueue();
    await _loadCurrentTrack(
      track,
      position: position,
      autoplay: false,
      stillCurrent: stillCurrent,
      prefetched: prefetched,
    );
  }

  Future<void> followJam(
    JamPlaybackDelegate delegate,
    String entryId, {
    required Duration position,
    bool seek = true,
    required bool playing,
    bool replay = false,
    required bool Function() stillCurrent,
  }) async {
    bool valid() =>
        _jam == delegate && _jamEntryId == entryId && stillCurrent();
    if (!valid() || _loadedTrackId == null) return;
    final wasPlaying = _player.playing;
    if (wasPlaying && (!playing || delegate.locallySuspended)) {
      await _player.pause();
    }
    if (!valid()) return;
    if (wasPlaying &&
        !playing &&
        _jamStartedEntry == entryId &&
        _jamCompletedEntry != entryId) {
      unawaited(_recordJamPosition(completed: false));
    }
    if (replay) {
      _updateListeningPlayback(playing: false);
      listenBrainzCoordinator?.endSession();
      _jamStartedEntry = _jamCompletedEntry = null;
    }
    if (seek || replay) await _seekPlayer(position, restartsTrack: replay);
    if (valid() && playing && !delegate.locallySuspended) {
      if (!_player.playing) {
        unawaited(_startPlayback());
      } else if (_currentTrack case final track? when replay && jamReady) {
        _markJamTrackStarted(track);
        _updateListeningPlayback(playing: true);
      }
    }
  }

  void _markJamTrackStarted(Track track) {
    if (_jamEntryId == _jamStartedEntry) return;
    _jamStartedEntry = _jamEntryId;
    if (_lastFmCoordinator?.currentTrack?.id == track.id) {
      _lastFmCoordinator?.onTrackReplayed(track);
    } else {
      _lastFmCoordinator?.onTrackStarted(track);
    }
  }

  Future<void> setJamSpeed(JamPlaybackDelegate delegate, double speed) async {
    if (_jam != delegate || _player.speed == speed) return;
    await _player.setSpeed(speed);
  }

  Future<void> pauseJamLocally(JamPlaybackDelegate delegate) async {
    if (_jam != delegate) return;
    await _player.pause();
    await setJamSpeed(delegate, 1);
    if (_jamStartedEntry == _jamEntryId && _jamEntryId != null) {
      await _recordJamPosition(completed: false);
    }
    updateJamControls();
  }

  Future<void> _recordJamPosition({required bool completed}) async {
    final current = _snapshot.currentTrack;
    if (current == null) return;
    await _recentlyPlayedRepository.recordPlayback(
      current.id,
      _player.position.inMilliseconds,
      completed,
    );
  }

  Track _resolveTrackArtwork(Track track) {
    if (track.youtubeVideoId != null ||
        (track.artworkPath != null && track.artworkPath!.isNotEmpty)) {
      return track;
    }
    final resolved =
        _resolveArtworkPath(track.albumName, track.albumArtist) ??
        _resolveArtworkPath(track.albumName, track.artistName);
    return resolved != null ? track.copyWith(artworkPath: resolved) : track;
  }

  MediaItem _toMediaItem(Track track) {
    Uri? artUri = Uri.tryParse(track.artworkUrl ?? '');
    if (artUri?.scheme != 'https') artUri = null;
    final artworkPath =
        (track.artworkPath != null && track.artworkPath!.isNotEmpty)
        ? track.artworkPath
        : (_resolveArtworkPath(track.albumName, track.albumArtist) ??
              _resolveArtworkPath(track.albumName, track.artistName));
    if (artworkPath != null && artworkPath.isNotEmpty) {
      final file = File(artworkPath);
      if (file.existsSync()) {
        artUri = Uri.file(file.path);
      }
    }

    return MediaItem(
      id: track.id,
      album: track.displayAlbumName,
      title: track.title,
      artist: track.artistName ?? 'Unknown Artist',
      duration: Duration(milliseconds: track.durationMs),
      artUri: artUri,
      displayTitle: track.title,
      displaySubtitle: track.artistName ?? 'Unknown Artist',
      displayDescription: track.displayAlbumName,
    );
  }

  String? _resolveArtworkPath(String? album, String? artist) {
    if (album == null && artist == null) return null;
    final key = MetadataNormalizationService.computeArtworkKey(album, artist);
    final file = AppFileSystem.instance.getArtworkCacheFile(key);
    return file.existsSync() ? file.path : null;
  }

  void _syncMediaQueue() {
    queue.add(_currentQueue.map((item) => _toMediaItem(item.track)).toList());
  }

  AudioServiceShuffleMode get _mediaShuffleMode =>
      (_jam?.shuffleMode ?? _shuffleMode)
      ? AudioServiceShuffleMode.all
      : AudioServiceShuffleMode.none;

  void _broadcastPlaybackState({
    bool isRestore = false,
    bool jumpStart = false,
  }) {
    if (_loadingTrackId != null) return;
    final isPlaying = !_snapshot.hasLoadError && (jumpStart || _player.playing);
    final jam = _jam;
    final controls = jam == null
        ? [
            MediaControl.skipToPrevious,
            if (isPlaying) MediaControl.pause else MediaControl.play,
            MediaControl.skipToNext,
            MediaControl.stop,
          ]
        : [
            if (jam.locallySuspended)
              MediaControl.play
            else if (jam.controlsPlayback) ...[
              if (isPlaying) MediaControl.pause else MediaControl.play,
              MediaControl.skipToNext,
            ] else if (jam.canRetryLocalPlayback)
              MediaControl.play,
            if (isPlaying) MediaControl.stop,
          ];
    final processing = _player.processingState;

    final audioProcessing = switch (processing) {
      ProcessingState.idle =>
        isRestore ? AudioProcessingState.ready : AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };

    playbackState.add(
      PlaybackState(
        controls: controls,
        systemActions: jam == null
            ? const {
                MediaAction.seek,
                MediaAction.seekForward,
                MediaAction.seekBackward,
                MediaAction.setShuffleMode,
                MediaAction.setRepeatMode,
                MediaAction.skipToQueueItem,
              }
            : jam.controlsPlayback
            ? {
                MediaAction.seek,
                if (jam.supportsPlaybackModes) ...{
                  MediaAction.setShuffleMode,
                  MediaAction.setRepeatMode,
                },
              }
            : const {},
        androidCompactActionIndices: [
          for (var i = 0; i < min(controls.length, 3); i++) i,
        ],
        processingState: _snapshot.hasLoadError
            ? AudioProcessingState.error
            : audioProcessing,
        errorMessage: _snapshot.hasLoadError
            ? _snapshot.loadErrorMessage ?? 'Unable to start playback'
            : null,
        playing: isPlaying,
        updatePosition: isRestore ? _snapshot.position : _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _currentIndex,
        shuffleMode: _mediaShuffleMode,
        repeatMode: switch (jam?.repeatMode ?? _repeatMode) {
          AudioRepeatMode.off => AudioServiceRepeatMode.none,
          AudioRepeatMode.all => AudioServiceRepeatMode.all,
          AudioRepeatMode.one => AudioServiceRepeatMode.one,
        },
        updateTime: DateTime.now(),
      ),
    );
  }

  void _listenToPlayerEvents() {
    _player.errorStream.listen((_) {
      final track = _currentTrack;
      if (track != null &&
          track.youtubeVideoId != null &&
          _loadedTrackId == track.id &&
          _loadingTrackId == null) {
        unawaited(_recoverStream(track, _snapshot.position));
      }
    });
    _player.playbackEventStream.listen((PlaybackEvent event) {
      if (_loadingTrackId != null || _loadedTrackId != _currentTrack?.id) {
        return;
      }
      _broadcastPlaybackState();
      _emitSnapshot(
        _snapshot.copyWith(
          position: _player.position,
          duration: _player.duration ?? _snapshot.duration,
          isPlaying: _player.playing,
          isBuffering:
              _player.processingState == ProcessingState.buffering ||
              _player.processingState == ProcessingState.loading,
        ),
      );
    });

    _player.playerStateStream.listen((state) {
      if (_loadingTrackId != null || _loadedTrackId != _currentTrack?.id) {
        return;
      }
      final jam = _jam;
      final track = _currentTrack;
      if (jam?.locallySuspended == true && state.playing) {
        unawaited(_player.pause());
        return;
      }
      if (state.playing && track != null) {
        if (jam == null) {
          _lastFmCoordinator?.onTrackStarted(track);
        } else if (state.processingState == ProcessingState.ready) {
          _markJamTrackStarted(track);
        }
      }
      if (state.processingState == ProcessingState.ready) {
        jam?.playbackReady();
      } else if (state.processingState == ProcessingState.buffering) {
        jam?.playbackBuffering();
      }
      _updateListeningPlayback(
        playing:
            state.playing && state.processingState == ProcessingState.ready,
      );
      _broadcastPlaybackState();
      _emitSnapshot(
        _snapshot.copyWith(
          isPlaying: state.playing,
          isBuffering:
              state.processingState == ProcessingState.buffering ||
              state.processingState == ProcessingState.loading,
        ),
      );
      if (state.processingState == ProcessingState.completed &&
          (state.playing ||
              jam != null ||
              _sleepTimer.value?.isFinishingSong == true)) {
        _onTrackCompleted();
      }
    });

    _player.positionStream.listen((pos) {
      if (_loadingTrackId != null || _loadedTrackId != _currentTrack?.id) {
        return;
      }
      if (_jam == null ||
          (_player.playing && jamReady && _jamStartedEntry == _jamEntryId)) {
        _lastFmCoordinator?.onPositionUpdated(
          pos,
          _player.duration,
          detectReplay: _jam == null,
        );
      }
      _updateListeningPlayback(
        playing:
            _player.playing &&
            _player.processingState == ProcessingState.ready &&
            _jam?.locallySuspended != true,
      );
      _emitSnapshot(_snapshot.copyWith(position: pos));
    });

    _player.durationStream.listen((dur) {
      if (_loadingTrackId != null || _loadedTrackId != _currentTrack?.id) {
        return;
      }
      if (dur != null) {
        _emitSnapshot(_snapshot.copyWith(duration: dur));
      }
    });
  }

  void _updateListeningPlayback({required bool playing}) {
    final track = _snapshot.currentTrack;
    if (track != null) {
      listenBrainzCoordinator?.update(
        track,
        playing: playing,
        duration: _player.duration,
      );
    }
    _updateYouTubeMusicHistory(playing: playing);
  }

  void _updateYouTubeMusicHistory({required bool playing}) {
    final track = _snapshot.currentTrack;
    if (track != null &&
        _loadedTrackId == track.id &&
        track.youtubeVideoId != null) {
      youtubeMusicHistory?.update(
        track.youtubeVideoId,
        playing: playing,
        position: _player.position,
        speed: _player.speed,
      );
    }
  }

  void _emitSnapshot(PlayerStateSnapshot snapshot) {
    _snapshot = snapshot.copyWith(
      shuffleMode: _jam?.shuffleMode,
      repeatMode: _jam?.repeatMode,
      canSeek:
          _loadedTrackId != null &&
          _loadedTrackId == snapshot.currentTrack?.id &&
          !snapshot.hasLoadError &&
          (_jam?.controlsPlayback ?? true),
    );
    _stateController.add(_snapshot);
  }

  Future<void> _onTrackCompleted() async {
    final inJam = _jam != null;
    if (inJam && _jamEntryId != null) {
      if (_jamEntryId != _jamStartedEntry ||
          _jamEntryId == _jamCompletedEntry) {
        return;
      }
      _jamCompletedEntry = _jamEntryId;
    } else if (inJam) {
      // A host may still be finishing a device-only song before shared playback.
      if (_loadedTrackId == null || !_player.playing) return;
      unawaited(_player.pause());
    }
    final generation = _loadGeneration;
    final current = _snapshot.currentTrack;
    final itemId = _currentQueueItem?.id;
    final timer = _sleepTimer.value;
    var stopAtEnd =
        !inJam &&
        timer != null &&
        ((itemId != null && timer.queueItemId == itemId) ||
            timer.endsAt?.isAfter(DateTime.now()) == false);
    if (stopAtEnd) {
      _sleepTimer.cancel();
      await _player.pause();
    }
    youtubeMusicHistory?.endSession(completed: true);
    if (current != null) {
      listenBrainzCoordinator?.complete(
        current,
        duration: _player.duration,
        position: _player.position,
      );
      _lastFmCoordinator?.onTrackCompleted();
      await _recentlyPlayedRepository.recordPlayback(
        current.id,
        _player.position.inMilliseconds,
        true,
      );
    }
    if (inJam || generation != _loadGeneration) return;

    if (!stopAtEnd &&
        itemId != null &&
        _sleepTimer.value?.queueItemId == itemId) {
      stopAtEnd = true;
      _sleepTimer.cancel();
      await _player.pause();
    }

    if (stopAtEnd) {
      _broadcastPlaybackState();
      await _persistState();
    } else if (_repeatMode == AudioRepeatMode.one) {
      await seek(Duration.zero);
      if (current != null) {
        _lastFmCoordinator?.onTrackReplayed(current);
      }
      await play();
    } else if (_repeatMode == AudioRepeatMode.all ||
        _currentIndex < _currentQueue.length - 1) {
      await skipToNext();
    } else {
      await stop();
    }
  }

  Track? get _currentTrack =>
      (_currentQueue.isNotEmpty &&
          _currentIndex >= 0 &&
          _currentIndex < _currentQueue.length)
      ? _currentQueue[_currentIndex].track
      : null;

  QueueItem? get _currentQueueItem =>
      (_currentQueue.isNotEmpty &&
          _currentIndex >= 0 &&
          _currentIndex < _currentQueue.length)
      ? _currentQueue[_currentIndex]
      : null;

  Future<void> loadAndPlayTrack(
    Track track, {
    List<Track>? queue,
    List<QueueItem>? queueItems,
    int? queueIndex,
    bool? shuffle,
    Duration initialPosition = Duration.zero,
  }) async {
    if (_jam case final jam?) {
      jam.intent(
        jam.controlsPlayback ? JamAction.playTrack : JamAction.enqueue,
        track: track,
      );
      return;
    }
    if (queueItems != null) {
      _currentQueue = queueItems
          .map((q) => QueueItem(id: q.id, track: _resolveTrackArtwork(q.track)))
          .toList();
      _unshuffledQueue = List.from(_currentQueue);
      _currentIndex =
          queueIndex ?? _currentQueue.indexWhere((q) => q.track.id == track.id);
      if (_currentIndex == -1) _currentIndex = 0;
      _playNextCount = 0;
    } else if (queue != null) {
      _currentQueue = queue
          .asMap()
          .entries
          .map(
            (e) => QueueItem(
              id: 'q_${e.key}_${e.value.id}',
              track: _resolveTrackArtwork(e.value),
            ),
          )
          .toList();
      _unshuffledQueue = List.from(_currentQueue);
      _currentIndex =
          queueIndex ?? _currentQueue.indexWhere((q) => q.track.id == track.id);
      if (_currentIndex == -1) _currentIndex = 0;
      _playNextCount = 0;
    } else if (!_currentQueue.any((q) => q.track.id == track.id)) {
      final item = QueueItem.fromTrack(_resolveTrackArtwork(track));
      _currentQueue = [item];
      _unshuffledQueue = [item];
      _currentIndex = 0;
      _playNextCount = 0;
    } else {
      _currentIndex =
          queueIndex ?? _currentQueue.indexWhere((q) => q.track.id == track.id);
      if (_currentIndex == -1) _currentIndex = 0;
      _playNextCount = 0;
    }

    if (shuffle != null) {
      _shuffleMode = shuffle;
      if (shuffle) _shuffleQueue();
    }

    // Sync media session queue immediately
    _syncMediaQueue();
    unawaited(_persistQueue());
    await _loadCurrentTrack(
      _currentTrack ?? _resolveTrackArtwork(track),
      position: initialPosition,
    );
  }

  Future<void> _loadCurrentTrack(
    Track targetTrack, {
    Duration position = Duration.zero,
    bool retryingStream = false,
    bool autoplay = true,
    bool Function()? stillCurrent,
    Future<YouTubeAudioStream?>? prefetched,
  }) async {
    final stopAtSelection =
        _jam == null &&
        _sleepTimer.value?.isFinishingSong == true &&
        _sleepTimer.value?.queueItemId != _currentQueueItem?.id;
    if (stopAtSelection) _sleepTimer.cancel();
    _updateListeningPlayback(playing: false);
    if (!retryingStream) {
      listenBrainzCoordinator?.endSession();
      youtubeMusicHistory?.endSession();
    }
    final videoId = targetTrack.youtubeVideoId;
    _cacheRepository.setCurrentlyPlayingTrackId(targetTrack.id);
    final currentGen = ++_loadGeneration;
    bool obsolete() =>
        currentGen != _loadGeneration || stillCurrent?.call() == false;
    _loadingTrackId = targetTrack.id;
    _loadedTrackId = null;
    _retryingStream = retryingStream;

    // Emit loading state immediately
    _emitSnapshot(
      _snapshot.copyWith(
        currentTrack: targetTrack,
        isBuffering: true,
        isLoadingTrack: true,
        hasLoadError: false,
        isPlaying: false,
        shuffleMode: _shuffleMode,
        queueItems: _currentQueue,
        queueIndex: _currentIndex,
        position: position,
        duration: Duration(milliseconds: targetTrack.durationMs),
      ),
    );
    final saveSelection = _persistState();

    // Update MediaItem for system notification
    mediaItem.add(_toMediaItem(targetTrack));

    // Immediately post loading playback state with active notification controls
    if (_jam == null) {
      playbackState.add(
        PlaybackState(
          controls: [
            MediaControl.skipToPrevious,
            MediaControl.pause,
            MediaControl.skipToNext,
            MediaControl.stop,
          ],
          systemActions: const {
            MediaAction.seek,
            MediaAction.seekForward,
            MediaAction.seekBackward,
            MediaAction.setShuffleMode,
            MediaAction.setRepeatMode,
            MediaAction.skipToQueueItem,
          },
          androidCompactActionIndices: const [0, 1, 2],
          processingState: AudioProcessingState.loading,
          playing: autoplay && !stopAtSelection,
          updatePosition: position,
          bufferedPosition: Duration.zero,
          speed: 1.0,
          queueIndex: _currentIndex,
          shuffleMode: _mediaShuffleMode,
          updateTime: DateTime.now(),
        ),
      );
    }

    try {
      // Pause audio without dropping the Android foreground service.
      await _player.pause();
      if (obsolete()) return;

      var loadedTrack = targetTrack;
      YouTubeAudioStream? activeStream;
      final localAudio = videoId != null && !retryingStream
          ? await _cacheRepository.getCachedAudioFile(targetTrack.id)
          : null;
      if (obsolete()) return;
      if (localAudio != null) {
        final row = await (_database.select(
          _database.tracks,
        )..where((row) => row.id.equals(targetTrack.id))).getSingleOrNull();
        if (obsolete()) return;
        await _player.setFilePath(localAudio.path, initialPosition: position);
        if (row != null) {
          loadedTrack = targetTrack.copyWith(
            format: row.format,
            bitrate: row.bitrate,
            sampleRate: row.sampleRate,
            channels: row.channels,
            fileSize: row.fileSize,
            localPath: row.localPath,
            isCached: row.isCached,
            isPinnedOffline: row.isPinnedOffline,
          );
        }
      } else if (videoId != null) {
        final prepared = prefetched == null ? null : await prefetched;
        if (obsolete()) return;
        final stream = prepared ?? await _youtubeMusic.resolveAudio(videoId);
        if (obsolete()) return;
        await _player.setUrl(stream.uri.toString(), initialPosition: position);
        activeStream = stream;
        loadedTrack = targetTrack.copyWith(
          format: stream.format,
          bitrate: stream.bitrate,
          sampleRate: stream.sampleRate,
          channels: stream.channels,
          fileSize: stream.fileSize,
        );
      } else {
        final fileResult = await _cacheRepository.getOrDownloadTrack(
          targetTrack,
        );
        if (obsolete()) return;
        if (fileResult.isFailure) {
          _publishLoadFailure();
          return;
        }
        await _player.setFilePath(
          fileResult.dataOrNull!.path,
          initialPosition: position,
        );
      }

      if (obsolete()) return;

      _loadedTrackId = targetTrack.id;
      _loadingTrackId = null;
      _emitSnapshot(
        _snapshot.copyWith(
          currentTrack: loadedTrack,
          isLoadingTrack: false,
          isBuffering: _player.processingState == ProcessingState.buffering,
          duration: _player.duration,
        ),
      );

      // just_audio's play future stays pending while the track is playing.
      if (autoplay && !stopAtSelection) unawaited(_startPlayback());
      if (_jam case final jam?) {
        _broadcastPlaybackState();
        jam.playbackReady(reloaded: true);
      }
      if (videoId != null &&
          localAudio == null &&
          loadedTrack.albumName == null) {
        unawaited(_updateYouTubeAlbum(videoId, currentGen));
      }
      if (activeStream != null) {
        unawaited(
          _cacheRepository.cacheYouTubeStream(targetTrack, activeStream),
        );
      }
      unawaited(_precacheUpcomingWifiTracks());
      await _persistState();
    } catch (e, st) {
      if (obsolete()) return;
      if (videoId != null) {
        if (e is PlayerException) {
          await _recoverStream(
            targetTrack,
            position,
            autoplay: autoplay && !stopAtSelection,
            stillCurrent: stillCurrent,
          );
        } else {
          _publishLoadFailure(
            e is AppFailure ? e.message : 'Could not load the YouTube track.',
          );
        }
      } else {
        AppLogger.error(
          LogCategory.playback,
          'Playback error for ${targetTrack.title}',
          e,
          st,
        );
        _publishLoadFailure();
      }
    } finally {
      await saveSelection;
    }
  }

  Future<void> _updateYouTubeAlbum(String videoId, int generation) async {
    final names = await resolveYouTubeAlbums(_database, _youtubeMusic, [
      videoId,
    ]);
    final album = names[videoId];
    final current = _snapshot.currentTrack;
    if (generation != _loadGeneration ||
        album == null ||
        current == null ||
        current.youtubeVideoId != videoId ||
        current.albumName != null) {
      return;
    }

    QueueItem withAlbum(QueueItem item) =>
        item.track.youtubeVideoId == videoId && item.track.albumName == null
        ? QueueItem(
            id: item.id,
            track: item.track.copyWith(albumName: album),
          )
        : item;
    _currentQueue = _currentQueue.map(withAlbum).toList();
    _unshuffledQueue = _unshuffledQueue.map(withAlbum).toList();
    final track = current.copyWith(albumName: album);
    _syncMediaQueue();
    mediaItem.add(_toMediaItem(track));
    _emitSnapshot(
      _snapshot.copyWith(currentTrack: track, queueItems: _currentQueue),
    );
  }

  Future<void> _startPlayback() async {
    final generation = _loadGeneration;
    try {
      await _player.play();
    } catch (_) {
      final track = _currentTrack;
      if (generation != _loadGeneration || _loadedTrackId == null) return;
      if (track != null && track.youtubeVideoId != null) {
        await _recoverStream(track, _snapshot.position);
      } else {
        _publishLoadFailure();
      }
    }
  }

  Future<void> _recoverStream(
    Track track,
    Duration position, {
    bool? autoplay,
    bool Function()? stillCurrent,
  }) async {
    if (_retryingStream) {
      _publishLoadFailure('YouTube audio stopped. Tap Play to retry.');
    } else {
      await _loadCurrentTrack(
        track,
        position: position,
        retryingStream: true,
        autoplay: autoplay ?? _jam == null,
        stillCurrent: stillCurrent,
      );
    }
  }

  void _publishLoadFailure([String? message]) {
    _updateListeningPlayback(playing: false);
    youtubeMusicHistory?.endSession();
    _loadingTrackId = null;
    _loadedTrackId = null;
    _cacheRepository.setCurrentlyPlayingTrackId(null);
    _emitSnapshot(
      _snapshot.copyWith(
        isLoadingTrack: false,
        isBuffering: false,
        isPlaying: false,
        hasLoadError: true,
        loadErrorMessage: message,
      ),
    );
    _jam?.playbackFailed();
    _broadcastPlaybackState();
  }

  Future<void> _precacheUpcomingWifiTracks() async {
    try {
      final isWifi = await _connectivityService.isWifiConnected();
      if (!isWifi) return;

      final nextTracks = _currentQueue
          .skip(_currentIndex + 1)
          .map((item) => item.track)
          .where((track) => track.driveFileId != null)
          .take(3)
          .toList();

      for (final track in nextTracks) {
        if (!await _cacheRepository.isTrackCached(track.id)) {
          AppLogger.debug(
            LogCategory.cache,
            'Wi-Fi pre-caching upcoming track: ${track.title} (${track.id})',
          );
          await _cacheRepository.getOrDownloadTrack(track);
        }
      }
    } catch (e) {
      AppLogger.warning(
        LogCategory.cache,
        'Wi-Fi pre-caching encountered an issue',
        e,
      );
    }
  }

  @override
  Future<void> play() async {
    if (_jam case final jam?) {
      jam.intent(JamAction.play);
      return;
    }
    final target = _currentTrack ?? _snapshot.currentTrack;
    if (target == null) return;

    if (_loadedTrackId == target.id &&
        _loadingTrackId == null &&
        _player.processingState != ProcessingState.idle) {
      if (_player.processingState == ProcessingState.completed) {
        await seek(Duration.zero);
      }
      unawaited(_startPlayback());
      _broadcastPlaybackState();
      await _persistState();
    } else if (_loadingTrackId == target.id) {
      // Already loading target track; it will automatically play when ready.
      return;
    } else {
      // Target track is not loaded in player; load and play it now.
      await _loadCurrentTrack(target, position: _snapshot.position);
    }
  }

  @override
  Future<void> pause() async {
    if (_jam case final jam?) {
      if (_jamEntryId == null && _loadedTrackId != null) {
        await _player.pause();
      } else {
        jam.intent(JamAction.pause);
      }
      return;
    }
    if (_loadingTrackId != null) {
      final cancelledGeneration = ++_loadGeneration;
      _loadingTrackId = null;
      _loadedTrackId = null;
      _cacheRepository.setCurrentlyPlayingTrackId(null);
      _emitSnapshot(
        _snapshot.copyWith(
          isLoadingTrack: false,
          isBuffering: false,
          isPlaying: false,
        ),
      );

      // The cache may finish a shared download, but this request can no longer
      // start playback or publish a load result.
      await _player.pause();
      if (cancelledGeneration == _loadGeneration) {
        _broadcastPlaybackState(isRestore: true);
        await _persistState();
      }
      return;
    }

    await _player.pause();
    _broadcastPlaybackState();
    final current = _snapshot.currentTrack;
    if (current != null) {
      await _recentlyPlayedRepository.recordPlayback(
        current.id,
        _player.position.inMilliseconds,
        false,
      );
    }
    await _persistState();
  }

  @override
  Future<void> stop() async {
    if (_jam case final jam?) {
      jam.suspendLocally();
      return;
    }
    if (_sleepTimer.value?.isFinishingSong == true) _sleepTimer.cancel();
    _updateListeningPlayback(playing: false);
    listenBrainzCoordinator?.endSession();
    youtubeMusicHistory?.endSession();
    final stoppedGeneration = ++_loadGeneration;
    _loadedTrackId = null;
    _loadingTrackId = null;
    _cacheRepository.setCurrentlyPlayingTrackId(null);
    await _player.stop();
    if (stoppedGeneration != _loadGeneration) return;
    _emitSnapshot(
      _snapshot.copyWith(
        isPlaying: false,
        isBuffering: false,
        isLoadingTrack: false,
        hasLoadError: false,
      ),
    );
    _broadcastPlaybackState();
    await _persistState();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_jam case final jam?) {
      jam.intent(JamAction.seek, position: position);
      return;
    }
    final restartsTrack =
        _player.position > const Duration(seconds: 10) &&
        position < const Duration(seconds: 2);
    final generation = _loadGeneration;
    await _seekPlayer(position, restartsTrack: restartsTrack);
    if (restartsTrack && generation == _loadGeneration) {
      listenBrainzCoordinator?.endSession();
      _updateListeningPlayback(
        playing:
            _player.playing && _player.processingState == ProcessingState.ready,
      );
    }
    _lastFmCoordinator?.onPositionUpdated(position, _player.duration);
    _broadcastPlaybackState();
  }

  Future<void> _seekPlayer(
    Duration position, {
    bool restartsTrack = false,
  }) async {
    _updateYouTubeMusicHistory(playing: false);
    if (restartsTrack) youtubeMusicHistory?.endSession();
    await _player.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    if (_jam case final jam?) {
      jam.intent(JamAction.next);
      return;
    }
    _playNextCount = 0;
    if (_currentQueue.isEmpty) return;

    if (_currentIndex < _currentQueue.length - 1) {
      _currentIndex++;
      await _loadCurrentTrack(_currentQueue[_currentIndex].track);
    } else if (_repeatMode == AudioRepeatMode.all) {
      _currentIndex = 0;
      await _loadCurrentTrack(_currentQueue[_currentIndex].track);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_jam != null) return;
    _playNextCount = 0;
    if (_snapshot.position.inSeconds > 3 && _loadedTrackId != null) {
      await seek(Duration.zero);
      return;
    }

    if (_currentIndex > 0) {
      _currentIndex--;
      await _loadCurrentTrack(_currentQueue[_currentIndex].track);
    } else {
      await seek(Duration.zero);
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (_jam != null) return;
    _playNextCount = 0;
    if (index >= 0 && index < _currentQueue.length) {
      _currentIndex = index;
      await _loadCurrentTrack(_currentQueue[_currentIndex].track);
    }
  }

  Future<void> skipToQueueItemById(String queueItemId) async {
    if (_jam != null) return;
    _playNextCount = 0;
    final index = _currentQueue.indexWhere((q) => q.id == queueItemId);
    if (index != -1) {
      await skipToQueueItem(index);
    }
  }

  @override
  Future<void> fastForward([
    Duration interval = const Duration(seconds: 10),
  ]) async {
    final target = _player.position + interval;
    final duration = _player.duration ?? _snapshot.duration;
    await seek(target > duration ? duration : target);
  }

  @override
  Future<void> rewind([Duration interval = const Duration(seconds: 10)]) async {
    final target = _player.position - interval;
    await seek(target < Duration.zero ? Duration.zero : target);
  }

  @override
  Future<void> onNotificationDeleted() async {
    await stop();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final enable =
        shuffleMode == AudioServiceShuffleMode.all ||
        shuffleMode == AudioServiceShuffleMode.group;
    if (_jam case final jam?) {
      if (jam.shuffleMode != enable) jam.setPlaybackMode(shuffle: enable);
      return;
    }
    if (_shuffleMode != enable) {
      toggleShuffle();
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    final target = switch (repeatMode) {
      AudioServiceRepeatMode.none => AudioRepeatMode.off,
      AudioServiceRepeatMode.all => AudioRepeatMode.all,
      AudioServiceRepeatMode.one => AudioRepeatMode.one,
      AudioServiceRepeatMode.group => AudioRepeatMode.all,
    };
    if (_jam case final jam?) {
      if (jam.repeatMode != target) jam.setPlaybackMode(repeat: target);
      return;
    }
    if (_repeatMode != target) {
      _repeatMode = target;
      _emitSnapshot(_snapshot.copyWith(repeatMode: _repeatMode));
      unawaited(_persistState());
    }
  }

  void _shuffleQueue() {
    final current = _currentQueueItem;
    final copy = List<QueueItem>.from(_unshuffledQueue);
    if (current != null) copy.removeWhere((q) => q.id == current.id);
    copy.shuffle();
    if (current != null) copy.insert(0, current);
    _currentQueue = copy;
    _currentIndex = 0;
  }

  void toggleShuffle() {
    if (_jam case final jam?) {
      jam.setPlaybackMode(shuffle: !jam.shuffleMode);
      return;
    }
    _shuffleMode = !_shuffleMode;
    if (_shuffleMode) {
      _shuffleQueue();
    } else {
      final current = _currentQueueItem;
      _currentQueue = List.from(_unshuffledQueue);
      if (current != null) {
        _currentIndex = _currentQueue.indexWhere((q) => q.id == current.id);
        if (_currentIndex == -1) _currentIndex = 0;
      }
    }
    _playNextCount = 0;
    _syncMediaQueue();
    _emitSnapshot(
      _snapshot.copyWith(
        shuffleMode: _shuffleMode,
        queueItems: _currentQueue,
        queueIndex: _currentIndex,
      ),
    );
    final mediaState = playbackState.value;
    playbackState.add(
      mediaState.copyWith(
        shuffleMode: _mediaShuffleMode,
        queueIndex: _currentIndex,
        updatePosition: mediaState.position,
      ),
    );
    unawaited(_persistState());
    unawaited(_persistQueue());
  }

  void cycleRepeatMode() {
    if (_jam case final jam?) {
      jam.setPlaybackMode(repeat: jam.repeatMode.next);
      return;
    }
    _repeatMode = _repeatMode.next;
    _emitSnapshot(_snapshot.copyWith(repeatMode: _repeatMode));
    unawaited(_persistState());
  }

  void playNext(Track track) {
    if (_jam case final jam?) {
      jam.intent(JamAction.enqueue, track: track);
      return;
    }
    AppLogger.info(LogCategory.playback, 'Queue play next: ${track.title}');
    final resolvedTrack = _resolveTrackArtwork(track);
    if (_currentQueue.isEmpty) {
      loadAndPlayTrack(resolvedTrack);
      return;
    }
    final item = QueueItem.fromTrack(resolvedTrack);
    final insertIndex = (_currentIndex + 1 + _playNextCount).clamp(
      0,
      _currentQueue.length,
    );
    _currentQueue.insert(insertIndex, item);
    _unshuffledQueue.add(item);
    _playNextCount++;
    _syncMediaQueue();
    _emitSnapshot(
      _snapshot.copyWith(queueItems: _currentQueue, queueIndex: _currentIndex),
    );
    unawaited(_persistQueue());
  }

  void playLast(Track track) {
    if (_jam case final jam?) {
      jam.intent(JamAction.enqueue, track: track);
      return;
    }
    AppLogger.info(LogCategory.playback, 'Queue add to end: ${track.title}');
    final resolvedTrack = _resolveTrackArtwork(track);
    if (_currentQueue.isEmpty) {
      loadAndPlayTrack(resolvedTrack);
      return;
    }
    final item = QueueItem.fromTrack(resolvedTrack);
    _currentQueue.add(item);
    _unshuffledQueue.add(item);
    _syncMediaQueue();
    _emitSnapshot(
      _snapshot.copyWith(queueItems: _currentQueue, queueIndex: _currentIndex),
    );
    unawaited(_persistQueue());
  }

  Future<void> addTracksToQueue(List<Track> tracks, {bool next = false}) async {
    if (tracks.isEmpty) return;
    if (_jam case final jam?) {
      await jam.enqueueCollection(tracks, next: next);
      return;
    }
    final wasEmpty = _currentQueue.isEmpty;
    final items = tracks
        .map((track) => QueueItem.fromTrack(_resolveTrackArtwork(track)))
        .toList();
    _currentQueue = List.of(_currentQueue);
    if (next && !wasEmpty) {
      _currentQueue.insertAll(_currentIndex + 1, items);
      _playNextCount += items.length;
    } else {
      _currentQueue.addAll(items);
    }
    _unshuffledQueue.addAll(items);
    if (wasEmpty) {
      final current = items.first.track;
      _currentIndex = _playNextCount = 0;
      mediaItem.add(_toMediaItem(current));
      _emitSnapshot(
        PlayerStateSnapshot(
          currentTrack: current,
          duration: Duration(milliseconds: current.durationMs),
          shuffleMode: _shuffleMode,
          repeatMode: _repeatMode,
          queueItems: _currentQueue,
        ),
      );
      _broadcastPlaybackState(isRestore: true);
    } else {
      _emitSnapshot(_snapshot.copyWith(queueItems: _currentQueue));
    }
    _syncMediaQueue();
    await _persistQueue();
    if (wasEmpty) await _persistState();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (_jam != null) return;
    if (oldIndex < 0 ||
        oldIndex >= _currentQueue.length ||
        newIndex < 0 ||
        newIndex > _currentQueue.length) {
      return;
    }
    final currentItem = _currentQueueItem;
    _currentQueue = List.of(_currentQueue);
    final item = _currentQueue.removeAt(oldIndex);
    final insertAt = (oldIndex < newIndex) ? newIndex - 1 : newIndex;
    _currentQueue.insert(insertAt, item);

    if (currentItem != null) {
      final idx = _currentQueue.indexWhere((q) => q.id == currentItem.id);
      if (idx != -1) _currentIndex = idx;
    }

    _playNextCount = 0;
    _syncMediaQueue();
    _emitSnapshot(
      _snapshot.copyWith(queueItems: _currentQueue, queueIndex: _currentIndex),
    );
    unawaited(_persistQueue());
    AppLogger.debug(
      LogCategory.playback,
      'Queue reordered: $oldIndex -> $newIndex',
    );
  }

  void moveQueueItemNext(String queueItemId) {
    if (_jam != null) return;
    final nextIndex = _currentIndex + 1;
    final oldIndex = _currentQueue.indexWhere((q) => q.id == queueItemId);
    if (oldIndex > nextIndex) reorderQueue(oldIndex, nextIndex);
  }

  void moveQueueItem(String queueItemId, int destinationIndex) {
    if (_jam != null) return;
    final oldIndex = _currentQueue.indexWhere((q) => q.id == queueItemId);
    if (oldIndex == -1) return;
    reorderQueue(oldIndex, destinationIndex);
  }

  void removeFromQueue(int index) {
    if (_jam != null) return;
    if (index < 0 || index >= _currentQueue.length) return;
    final isCurrent = index == _currentIndex;
    final removedItem = _currentQueue.removeAt(index);
    _unshuffledQueue.removeWhere((q) => q.id == removedItem.id);
    _playNextCount = 0;

    AppLogger.info(
      LogCategory.playback,
      'Queue item removed: ${removedItem.track.title}',
    );

    if (_currentQueue.isEmpty) {
      stop();
      _syncMediaQueue();
      _emitSnapshot(const PlayerStateSnapshot());
    } else {
      _syncMediaQueue();
      if (isCurrent) {
        if (_currentIndex >= _currentQueue.length) {
          _currentIndex = _currentQueue.length - 1;
        }
        unawaited(_loadCurrentTrack(_currentQueue[_currentIndex].track));
      } else if (index < _currentIndex) {
        _currentIndex--;
        _emitSnapshot(
          _snapshot.copyWith(
            queueItems: _currentQueue,
            queueIndex: _currentIndex,
          ),
        );
      } else {
        _emitSnapshot(
          _snapshot.copyWith(
            queueItems: _currentQueue,
            queueIndex: _currentIndex,
          ),
        );
      }
    }
    unawaited(_persistQueue());
  }

  @override
  Future<void> addQueueItem(MediaItem mediaItem) async {
    if (_jam == null) await super.addQueueItem(mediaItem);
  }

  @override
  Future<void> addQueueItems(List<MediaItem> mediaItems) async {
    if (_jam == null) await super.addQueueItems(mediaItems);
  }

  @override
  Future<void> insertQueueItem(int index, MediaItem mediaItem) async {
    if (_jam == null) await super.insertQueueItem(index, mediaItem);
  }

  @override
  Future<void> updateQueue(List<MediaItem> queue) async {
    if (_jam == null) await super.updateQueue(queue);
  }

  @override
  Future<void> updateMediaItem(MediaItem mediaItem) async {
    if (_jam == null) await super.updateMediaItem(mediaItem);
  }

  @override
  Future<void> removeQueueItem(MediaItem mediaItem) async {
    removeQueueItemById(mediaItem.id);
  }

  void removeQueueItemById(String queueItemId) {
    if (_jam != null) return;
    final index = _currentQueue.indexWhere((q) => q.id == queueItemId);
    if (index != -1) {
      removeFromQueue(index);
    }
  }

  void clearUpNext() {
    if (_jam case final jam?) {
      jam.intent(JamAction.clearUpNext);
      return;
    }
    if (_currentQueue.isEmpty || _currentIndex >= _currentQueue.length - 1) {
      return;
    }
    final removedItems = _currentQueue.sublist(_currentIndex + 1);
    final removedIds = removedItems.map((q) => q.id).toSet();
    _currentQueue = _currentQueue.sublist(0, _currentIndex + 1);
    _unshuffledQueue.removeWhere((q) => removedIds.contains(q.id));
    _playNextCount = 0;

    AppLogger.info(
      LogCategory.playback,
      'Cleared up next queue, remaining: ${_currentQueue.length}',
    );

    _syncMediaQueue();
    _emitSnapshot(
      _snapshot.copyWith(queueItems: _currentQueue, queueIndex: _currentIndex),
    );
    unawaited(_persistQueue());
  }

  void clearQueue() {
    if (_jam != null) {
      clearUpNext();
      return;
    }
    stop();
    _currentQueue.clear();
    _unshuffledQueue.clear();
    _currentIndex = 0;
    _playNextCount = 0;
    _syncMediaQueue();
    _emitSnapshot(const PlayerStateSnapshot());
    unawaited(_persistQueue());
  }

  Future<void> _persistState() async {
    if (_jam != null) return;
    try {
      final loaded = _loadedTrackId != null;
      await _database
          .into(_database.playbackStates)
          .insertOnConflictUpdate(
            PlaybackStatesCompanion(
              id: const drift.Value('current'),
              currentTrackId: drift.Value(_currentTrack?.id),
              positionMs: drift.Value(
                (loaded ? _player.position : _snapshot.position).inMilliseconds,
              ),
              durationMs: drift.Value(
                ((loaded ? _player.duration : null) ?? _snapshot.duration)
                    .inMilliseconds,
              ),
              isPlaying: drift.Value(loaded && _player.playing),
              shuffleMode: drift.Value(_shuffleMode),
              repeatMode: drift.Value(_repeatMode.value),
              queueIndex: drift.Value(_currentIndex),
              updatedAt: drift.Value(DateTime.now()),
            ),
          );
    } catch (e) {
      AppLogger.warning(
        LogCategory.playback,
        'Failed to persist playback state',
        e,
      );
    }
  }

  Future<void> _persistQueue() async {
    if (_jam != null) return;
    final items = List.of(_currentQueue);
    try {
      await _database.transaction(() async {
        await _database.delete(_database.playbackQueue).go();
        for (int i = 0; i < items.length; i++) {
          final item = items[i];
          await _database
              .into(_database.playbackQueue)
              .insert(
                PlaybackQueueCompanion(
                  id: drift.Value(item.id),
                  trackId: drift.Value(item.track.id),
                  sortOrder: drift.Value(i),
                  addedAt: drift.Value(DateTime.now()),
                ),
              );
        }
      });
    } catch (e) {
      AppLogger.warning(LogCategory.playback, 'Failed to persist queue', e);
    }
  }

  Future<void> restoreSavedState() async {
    try {
      final savedState = await (_database.select(
        _database.playbackStates,
      )..where((tbl) => tbl.id.equals('current'))).getSingleOrNull();

      final queueEntries =
          await (_database.select(_database.playbackQueue).join([
                drift.innerJoin(
                  _database.tracks,
                  _database.tracks.id.equalsExp(
                    _database.playbackQueue.trackId,
                  ),
                ),
              ])..orderBy([
                drift.OrderingTerm.asc(_database.playbackQueue.sortOrder),
              ]))
              .get();

      if (queueEntries.isNotEmpty) {
        final restoredItems = queueEntries.map((row) {
          final qRow = row.readTable(_database.playbackQueue);
          final t = row.readTable(_database.tracks);
          final track = Track(
            id: t.id,
            driveFileId: t.driveFileId,
            youtubeVideoId: t.youtubeVideoId,
            artworkUrl: t.artworkUrl,
            sourceId: t.sourceId,
            title: t.title,
            normalizedTitle: t.normalizedTitle,
            artistId: t.artistId,
            artistName: t.artistName,
            albumId: t.albumId,
            albumName: t.albumName,
            albumArtist: t.albumArtist,
            genre: t.genre,
            trackNumber: t.trackNumber,
            discNumber: t.discNumber,
            year: t.year,
            format: t.format,
            durationMs: t.durationMs,
            bitrate: t.bitrate,
            sampleRate: t.sampleRate,
            bitDepth: t.bitDepth,
            channels: t.channels,
            fileSize: t.fileSize,
            mimeType: t.mimeType,
            driveModifiedAt: t.driveModifiedAt,
            isCached: t.isCached,
            isPinnedOffline: t.isPinnedOffline,
            localPath: t.localPath,
            artworkPath:
                t.artworkPath ??
                (t.driveFileId == null
                    ? null
                    : _resolveArtworkPath(t.albumName, t.albumArtist) ??
                          _resolveArtworkPath(t.albumName, t.artistName)),
          );
          return QueueItem(id: qRow.id, track: track);
        }).toList();

        _currentQueue = restoredItems;
        _unshuffledQueue = List.from(restoredItems);
        _currentIndex = savedState?.queueIndex ?? 0;
        if (_currentIndex >= _currentQueue.length) _currentIndex = 0;
        _playNextCount = 0;

        _shuffleMode = savedState?.shuffleMode ?? false;
        _repeatMode = AudioRepeatMode.fromString(
          savedState?.repeatMode ?? 'off',
        );

        _syncMediaQueue();

        final current = _currentTrack;
        if (current != null) {
          mediaItem.add(_toMediaItem(current));
          _emitSnapshot(
            PlayerStateSnapshot(
              currentTrack: current,
              position: Duration(milliseconds: savedState?.positionMs ?? 0),
              duration: Duration(milliseconds: current.durationMs),
              isPlaying: false,
              shuffleMode: _shuffleMode,
              repeatMode: _repeatMode,
              queueItems: _currentQueue,
              queueIndex: _currentIndex,
            ),
          );
        }

        _broadcastPlaybackState(isRestore: true, jumpStart: true);
        Future.delayed(const Duration(milliseconds: 150), () {
          _broadcastPlaybackState(isRestore: true, jumpStart: false);
        });
      }
    } catch (e) {
      AppLogger.warning(
        LogCategory.playback,
        'Could not restore saved playback state',
        e,
      );
    }
  }
}

class PlaybackRepositoryImpl implements PlaybackRepository {
  final MusiiAudioHandler _audioHandler;

  PlaybackRepositoryImpl({required MusiiAudioHandler audioHandler})
    : _audioHandler = audioHandler;

  @override
  PlayerStateSnapshot get currentState => _audioHandler.currentSnapshot;

  @override
  Stream<PlayerStateSnapshot> watchPlayerState() =>
      _audioHandler.snapshotStream;

  @override
  Future<void> playTrack(
    Track track, {
    List<Track>? queue,
    int? queueIndex,
    Duration initialPosition = Duration.zero,
  }) {
    return _audioHandler.loadAndPlayTrack(
      track,
      queue: queue,
      queueIndex: queueIndex,
      initialPosition: initialPosition,
    );
  }

  @override
  Future<void> playCollection(
    List<Track> tracks, {
    required int startIndex,
    required bool shuffle,
  }) {
    if (tracks.isEmpty) return Future.value();
    final jam = _playJamCollection(tracks, startIndex, shuffle: shuffle);
    if (jam != null) return jam;
    final index = shuffle ? Random().nextInt(tracks.length) : startIndex;
    return _audioHandler.loadAndPlayTrack(
      tracks[index],
      queue: tracks,
      queueIndex: index,
      shuffle: shuffle,
    );
  }

  Future<void>? _playJamCollection(
    List<Track> tracks,
    int startIndex, {
    bool shuffle = false,
  }) {
    final jam = _audioHandler._jam;
    if (jam == null) return null;
    final index = startIndex >= 0 && startIndex < tracks.length
        ? startIndex
        : 0;
    final ordered = shuffle
        ? (List.of(tracks)..shuffle())
        : tracks.sublist(index);
    return jam.playCollection(ordered);
  }

  @override
  Future<void> playAlbum(
    Album album,
    List<Track> tracks, {
    int startIndex = 0,
  }) {
    if (tracks.isEmpty) return Future.value();
    final effectiveTracks = tracks.map((t) {
      if (t.artworkPath != null && t.artworkPath!.isNotEmpty) return t;
      final resolved =
          album.artworkPath ??
          _audioHandler._resolveArtworkPath(t.albumName, t.albumArtist) ??
          _audioHandler._resolveArtworkPath(t.albumName, t.artistName);
      return resolved != null ? t.copyWith(artworkPath: resolved) : t;
    }).toList();
    final jam = _playJamCollection(effectiveTracks, startIndex);
    if (jam != null) return jam;
    final startTrack = (startIndex >= 0 && startIndex < effectiveTracks.length)
        ? effectiveTracks[startIndex]
        : effectiveTracks.first;
    return _audioHandler.loadAndPlayTrack(
      startTrack,
      queue: effectiveTracks,
      queueIndex: startIndex,
    );
  }

  @override
  Future<void> playPlaylist(
    Playlist playlist,
    List<Track> tracks, {
    int startIndex = 0,
  }) {
    if (tracks.isEmpty) return Future.value();
    final effectiveTracks = tracks.map((t) {
      if (t.artworkPath != null && t.artworkPath!.isNotEmpty) return t;
      final resolved =
          playlist.artworkPath ??
          _audioHandler._resolveArtworkPath(t.albumName, t.albumArtist) ??
          _audioHandler._resolveArtworkPath(t.albumName, t.artistName);
      return resolved != null ? t.copyWith(artworkPath: resolved) : t;
    }).toList();
    final jam = _playJamCollection(effectiveTracks, startIndex);
    if (jam != null) return jam;
    final startTrack = (startIndex >= 0 && startIndex < effectiveTracks.length)
        ? effectiveTracks[startIndex]
        : effectiveTracks.first;
    return _audioHandler.loadAndPlayTrack(
      startTrack,
      queue: effectiveTracks,
      queueIndex: startIndex,
    );
  }

  @override
  Future<void> pause() => _audioHandler.pause();

  @override
  Future<void> resume() => _audioHandler.play();

  @override
  Future<void> seek(Duration position) => _audioHandler.seek(position);

  @override
  Future<void> skipToNext() => _audioHandler.skipToNext();

  @override
  Future<void> skipToPrevious() => _audioHandler.skipToPrevious();

  @override
  Future<void> toggleShuffle() async => _audioHandler.toggleShuffle();

  @override
  Future<void> cycleRepeatMode() async => _audioHandler.cycleRepeatMode();

  @override
  Future<void> playNext(Track track) async => _audioHandler.playNext(track);

  @override
  Future<void> moveQueueItemNext(String queueItemId) async =>
      _audioHandler.moveQueueItemNext(queueItemId);

  @override
  Future<void> playLast(Track track) async => _audioHandler.playLast(track);

  @override
  Future<void> addTracksToQueue(List<Track> tracks, {bool next = false}) =>
      _audioHandler.addTracksToQueue(tracks, next: next);

  @override
  Future<void> reorderQueue(int oldIndex, int newIndex) async =>
      _audioHandler.reorderQueue(oldIndex, newIndex);

  @override
  Future<void> moveQueueItem(String queueItemId, int destinationIndex) async =>
      _audioHandler.moveQueueItem(queueItemId, destinationIndex);

  @override
  Future<void> removeFromQueue(int index) async =>
      _audioHandler.removeFromQueue(index);

  @override
  Future<void> removeQueueItem(String queueItemId) async =>
      _audioHandler.removeQueueItemById(queueItemId);

  @override
  Future<void> clearQueue() async => _audioHandler.clearQueue();

  @override
  Future<void> clearUpNext() async => _audioHandler.clearUpNext();

  @override
  Future<void> skipToQueueItem(int index) async =>
      _audioHandler.skipToQueueItem(index);

  @override
  Future<void> skipToQueueItemById(String queueItemId) async =>
      _audioHandler.skipToQueueItemById(queueItemId);

  @override
  Future<void> restoreSavedState() => _audioHandler.restoreSavedState();
}
