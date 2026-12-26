import 'dart:io';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/error/failures.dart';
import '../../core/database/app_database.dart';
import '../../core/filesystem/app_file_system.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/storage/secure_credential_store.dart';
import '../../features/authentication/data/repositories/google_auth_repository.dart';
import '../../features/authentication/domain/entities/auth_user.dart';
import '../../features/cache/data/repositories/cache_repository_impl.dart';
import '../../features/cache/domain/entities/cache_entry.dart';
import '../../features/favorites/data/repositories/album_favorite_repository.dart';
import '../../features/favorites/data/repositories/favorite_repository_impl.dart';
import '../../features/favorites/domain/album_favorite.dart';
import '../../features/google_drive/data/repositories/google_drive_repository_impl.dart';
import '../../features/google_drive/domain/entities/drive_item.dart';
import '../../features/library/data/repositories/music_library_repository_impl.dart';
import '../../features/library/domain/entities/music_entities.dart';
import '../../features/library/domain/entities/sync_progress.dart';
import '../../features/metadata/data/datasources/artist_artwork_downloader.dart';
import '../../features/metadata/data/repositories/metadata_extractor_impl.dart';
import '../../features/lyrics/data/repositories/lyrics_repository_impl.dart';
import '../../features/lyrics/data/online_lyrics_client.dart';
import '../../features/lyrics/data/repositories/online_lyrics_repository.dart';
import '../../features/lyrics/domain/entities/lyric_model.dart';
import '../../features/lyrics/domain/repositories/lyrics_repository.dart';
import '../../features/playback/data/repositories/playback_repository_impl.dart';
import '../../features/playback/domain/entities/playback_repository.dart';
import '../../features/playback/domain/entities/playback_state.dart';
import '../../features/playback/domain/entities/sleep_timer.dart';
import '../../features/playlists/domain/entities/playlist.dart';
import '../../features/playlists/domain/repositories/playlist_repository.dart';
import '../../features/playlists/data/repositories/playlist_repository_impl.dart';
import '../../features/recently_played/domain/recent_playback.dart';
import '../../features/recently_played/data/repositories/recently_played_repository_impl.dart';
import '../../features/search/data/repositories/search_repository_impl.dart';
import '../../features/settings/data/repositories/settings_repository_impl.dart';
import '../../features/settings/domain/entities/app_theme_mode.dart';
import '../../features/last_fm/presentation/providers/last_fm_providers.dart';
import '../../features/listenbrainz/presentation/listenbrainz_providers.dart';
import '../../features/youtube_music/data/youtube_music_account_repository.dart';
import '../../features/youtube_music/data/youtube_music_client.dart';
import '../../features/youtube_music/data/youtube_music_playback_history.dart';
import '../../features/youtube_music/data/youtube_music_repository.dart';
import '../../features/youtube_music/domain/youtube_music_account.dart';
import '../../features/youtube_music/domain/youtube_music_collection.dart';

// Database & File System
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final appFileSystemProvider = Provider<AppFileSystem>((ref) {
  return AppFileSystem.instance;
});

// Authentication
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return GoogleAuthRepository(database: db);
});

final currentUserProvider = StreamProvider<AuthUser?>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  return repo.watchCurrentUser();
});

// Google Drive
final googleDriveRepositoryProvider = Provider<GoogleDriveRepository>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return GoogleDriveRepositoryImpl(authRepository: auth);
});

// Metadata
final metadataExtractorProvider = Provider<MetadataExtractor>(
  (ref) => MetadataExtractor(),
);

// Cache
final cacheRepositoryProvider = Provider<CacheRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final drive = ref.watch(googleDriveRepositoryProvider);
  final fs = ref.watch(appFileSystemProvider);
  return CacheRepositoryImpl(
    database: db,
    driveRepository: drive,
    fileSystem: fs,
    youtubeMusic: ref.watch(youtubeMusicClientProvider),
  );
});

final cacheSizeProvider = StreamProvider<int>((ref) {
  final cache = ref.watch(cacheRepositoryProvider);
  return cache.watchCacheSize();
});

// Recently Played
final recentlyPlayedRepositoryProvider = Provider<RecentlyPlayedRepository>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  final fs = ref.watch(appFileSystemProvider);
  return RecentlyPlayedRepositoryImpl(database: db, fileSystem: fs);
});

final playbackHistoryProvider = StreamProvider<List<RecentPlayback>>((ref) {
  return ref.watch(recentlyPlayedRepositoryProvider).watchHistory();
});

// Favorites
final albumFavoriteRepositoryProvider = Provider<AlbumFavoriteRepository>(
  (ref) => AlbumFavoriteRepository(ref.watch(appDatabaseProvider)),
);

final isAlbumFavoriteProvider = StreamProvider.autoDispose
    .family<bool, AlbumIdentity>((ref, identity) {
      return ref
          .watch(albumFavoriteRepositoryProvider)
          .watchIsFavorite(identity);
    });

final favoriteRepositoryProvider = Provider<FavoriteRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final fs = ref.watch(appFileSystemProvider);
  return FavoriteRepositoryImpl(
    database: db,
    fileSystem: fs,
    syncLike: (videoId, liked) async {
      final savedAccount = await ref.read(youtubeMusicAccountProvider.future);
      if (savedAccount == null ||
          !await ref
              .read(settingsRepositoryProvider)
              .getYouTubeMusicLikesEnabled()) {
        return;
      }
      final account = ref.read(activeYouTubeMusicAccountProvider);
      if (!identical(account, savedAccount)) {
        throw const AuthenticationFailure(
          'Reconnect YouTube Music to sync likes.',
        );
      }
      final accounts = ref.read(youtubeMusicAccountRepositoryProvider);
      try {
        await ref
            .read(youtubeMusicClientProvider)
            .setSongLiked(
              videoId,
              liked: liked,
              cookie: accounts.cookieFor(savedAccount),
            );
      } on AuthenticationFailure {
        if (ref.mounted) {
          ref
              .read(youtubeMusicExpiredAccountProvider.notifier)
              .expire(savedAccount);
        }
        rethrow;
      }
    },
  );
});

final favoriteTracksProvider = StreamProvider<List<Track>>((ref) {
  final repo = ref.watch(favoriteRepositoryProvider);
  return repo.watchFavoriteTracks();
});

final isTrackFavoriteProvider = StreamProvider.family<bool, String>((
  ref,
  trackId,
) {
  final repo = ref.watch(favoriteRepositoryProvider);
  return repo.watchIsFavorite(trackId);
});

// Playlists
final playlistRepositoryProvider = Provider<PlaylistRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final fs = ref.watch(appFileSystemProvider);
  return PlaylistRepositoryImpl(
    database: db,
    fileSystem: fs,
    youtubeMusic: ref.watch(youtubeMusicClientProvider),
    youtubeMusicCookie: () async {
      await ref.read(youtubeMusicAccountProvider.future);
      final account = ref.read(activeYouTubeMusicAccountProvider);
      if (account == null) {
        throw const AuthenticationFailure(
          'Connect YouTube Music to sync playlists.',
        );
      }
      return ref.read(youtubeMusicAccountRepositoryProvider).cookieFor(account);
    },
  );
});

final playlistsProvider = StreamProvider<List<Playlist>>((ref) {
  final repo = ref.watch(playlistRepositoryProvider);
  return repo.watchPlaylists();
});

final drivePlaylistsProvider = StreamProvider<List<Playlist>>((ref) {
  return ref.watch(playlistRepositoryProvider).watchPlaylists(driveOnly: true);
});

final playlistEntriesProvider =
    StreamProvider.family<List<PlaylistEntry>, String>((ref, playlistId) {
      return ref
          .watch(playlistRepositoryProvider)
          .watchPlaylistEntries(playlistId);
    });

final playlistTracksProvider = StreamProvider.family<List<Track>, String>((
  ref,
  playlistId,
) {
  final repo = ref.watch(playlistRepositoryProvider);
  return repo.watchPlaylistTracks(playlistId);
});

// Settings
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SettingsRepositoryImpl(database: db);
});

class ThemeModeNotifier extends Notifier<AppThemeMode> {
  @override
  AppThemeMode build() {
    final settings = ref.watch(settingsRepositoryProvider);
    settings.getThemeMode().then((mode) {
      state = mode;
    });
    return AppThemeMode.system;
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    state = mode;
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setThemeMode(mode);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, AppThemeMode>(
  ThemeModeNotifier.new,
);

class InlineLyricsNotifier extends Notifier<bool> {
  @override
  bool build() {
    final settings = ref.watch(settingsRepositoryProvider);
    settings.getInlineLyricsEnabled().then((enabled) {
      state = enabled;
    });
    return true;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setInlineLyricsEnabled(enabled);
  }
}

final inlineLyricsEnabledProvider =
    NotifierProvider<InlineLyricsNotifier, bool>(InlineLyricsNotifier.new);

// Connectivity
final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  return ConnectivityService();
});

// Playback & AudioHandler
final youtubeMusicClientProvider = Provider<YouTubeMusicClient>((ref) {
  return const YouTubeMusicClient();
});

final youtubeMusicAccountRepositoryProvider =
    Provider<YouTubeMusicAccountRepository>((ref) {
      return YouTubeMusicAccountRepository(
        Platform.isAndroid
            ? ref.watch(secureCredentialStoreProvider)
            : InMemoryCredentialStore(),
        ref.watch(youtubeMusicClientProvider),
      );
    });

final youtubeMusicAccountProvider =
    AsyncNotifierProvider<YouTubeMusicAccountNotifier, YouTubeMusicAccount?>(
      YouTubeMusicAccountNotifier.new,
      retry: (_, _) => null,
    );

class YouTubeMusicAccountNotifier extends AsyncNotifier<YouTubeMusicAccount?> {
  bool _busy = false;

  @override
  Future<YouTubeMusicAccount?> build() =>
      ref.watch(youtubeMusicAccountRepositoryProvider).restore();

  Future<void> signIn() async {
    if (_busy) return;
    _busy = true;
    try {
      final account = await ref
          .read(youtubeMusicAccountRepositoryProvider)
          .signIn();
      if (ref.mounted && account != null) state = AsyncData(account);
    } finally {
      _busy = false;
    }
  }

  Future<void> signOut() async {
    if (_busy) return;
    _busy = true;
    try {
      await ref.read(youtubeMusicAccountRepositoryProvider).signOut();
      if (ref.mounted) state = const AsyncData(null);
    } finally {
      _busy = false;
    }
  }
}

final youtubeMusicRepositoryProvider = Provider<YouTubeMusicRepository>((ref) {
  return YouTubeMusicRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(youtubeMusicClientProvider),
    ref.watch(youtubeMusicAccountRepositoryProvider),
  );
});

final youtubeMusicExpiredAccountProvider =
    NotifierProvider<YouTubeMusicExpiredAccountNotifier, YouTubeMusicAccount?>(
      YouTubeMusicExpiredAccountNotifier.new,
    );

class YouTubeMusicExpiredAccountNotifier
    extends Notifier<YouTubeMusicAccount?> {
  @override
  YouTubeMusicAccount? build() {
    ref.watch(youtubeMusicAccountProvider.select((state) => state.value));
    return null;
  }

  void expire(YouTubeMusicAccount account) {
    if (identical(ref.read(youtubeMusicAccountProvider).value, account)) {
      state = account;
    }
  }
}

final activeYouTubeMusicAccountProvider = Provider<YouTubeMusicAccount?>((ref) {
  final account = ref.watch(youtubeMusicAccountProvider.select((s) => s.value));
  return identical(ref.watch(youtubeMusicExpiredAccountProvider), account)
      ? null
      : account;
});

final youtubeMusicHistoryEnabledProvider =
    AsyncNotifierProvider<YouTubeMusicHistoryEnabledNotifier, bool>(
      YouTubeMusicHistoryEnabledNotifier.new,
      retry: (_, _) => null,
    );

class YouTubeMusicHistoryEnabledNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() =>
      ref.watch(settingsRepositoryProvider).getYouTubeMusicHistoryEnabled();

  Future<void> setEnabled(bool enabled) async {
    final previous = state.value;
    if (previous == null || previous == enabled || state.isLoading) return;
    state = const AsyncLoading();
    try {
      await ref
          .read(settingsRepositoryProvider)
          .setYouTubeMusicHistoryEnabled(enabled);
      if (ref.mounted) state = AsyncData(enabled);
    } catch (_) {
      if (ref.mounted) state = AsyncData(previous);
      rethrow;
    }
  }
}

final _youtubeMusicHistoryAccountProvider = Provider<YouTubeMusicAccount?>((
  ref,
) {
  if (ref.watch(youtubeMusicHistoryEnabledProvider).value != true) return null;
  return ref.watch(activeYouTubeMusicAccountProvider);
});

final youtubeMusicPlaybackHistoryProvider =
    Provider<YouTubeMusicPlaybackHistory>((ref) {
      final history = YouTubeMusicPlaybackHistory(
        ref.watch(youtubeMusicClientProvider),
        cookieFor: ref.watch(youtubeMusicAccountRepositoryProvider).cookieFor,
        onAuthenticationFailure: (account) => ref
            .read(youtubeMusicExpiredAccountProvider.notifier)
            .expire(account),
      );
      // Playback outlives widget subscriptions, including when the screen is locked.
      final accountSubscription = ref.container.listen(
        _youtubeMusicHistoryAccountProvider,
        (_, account) => history.configure(account),
        fireImmediately: true,
      );
      ref.onDispose(() {
        accountSubscription.close();
        history.configure(null);
      });
      return history;
    });

final youtubeMusicAccountPhotoProvider = FutureProvider.autoDispose
    .family<String?, YouTubeMusicAccount>((ref, account) {
      return ref
          .watch(youtubeMusicAccountRepositoryProvider)
          .loadPhoto(account);
    }, retry: (_, _) => null);

final youtubeMusicMixesProvider = FutureProvider.autoDispose
    .family<YouTubeMusicBrowsePage, YouTubeMusicAccount>((ref, account) async {
      try {
        final repository = ref.watch(youtubeMusicRepositoryProvider);
        final first = await repository.browseMixes(account);
        final sections = [...first.sections];
        final visited = <String>{};
        var nextPage = first.nextPage;
        // A sparse first page can still fill the Home preview. Bound the work
        // so a long run of empty shelves does not hold up the preview.
        while (ref.mounted &&
            nextPage != null &&
            visited.length < 3 &&
            youtubeMusicPlaylists(
                  sections.expand((section) => section.collections),
                ).length <
                youtubeMusicMixPreviewLimit) {
          try {
            final page = await repository.browseMixes(
              account,
              nextPage: nextPage,
            );
            visited.add(nextPage);
            sections.addAll(page.sections);
            nextPage = visited.contains(page.nextPage) ? null : page.nextPage;
          } on AuthenticationFailure {
            rethrow;
          } catch (_) {
            // Keep the preview and let the collection page retry this token.
            break;
          }
        }
        return (sections: sections, nextPage: nextPage);
      } on AuthenticationFailure {
        // A synchronous failure must finish building before updating another provider.
        await Future<void>.value();
        if (ref.mounted) {
          ref.read(youtubeMusicExpiredAccountProvider.notifier).expire(account);
        }
        rethrow;
      }
    }, retry: (_, _) => null);

final youtubeMusicCommunityPlaylistsProvider = FutureProvider.autoDispose
    .family<YouTubeMusicBrowsePage, (YouTubeMusicAccount, String)>((
      ref,
      request,
    ) async {
      final (account, region) = request;
      try {
        return await ref
            .watch(youtubeMusicRepositoryProvider)
            .browseCommunityPlaylists(account, region);
      } on AuthenticationFailure {
        await Future<void>.value();
        if (ref.mounted) {
          ref.read(youtubeMusicExpiredAccountProvider.notifier).expire(account);
        }
        rethrow;
      }
    }, retry: (_, _) => null);

final soloSleepTimerProvider = Provider<SoloSleepTimerController>((ref) {
  final timer = SoloSleepTimerController();
  ref.onDispose(timer.dispose);
  return timer;
});

final musiiAudioHandlerProvider = Provider<MusiiAudioHandler>((ref) {
  final cache = ref.watch(cacheRepositoryProvider);
  final recents = ref.watch(recentlyPlayedRepositoryProvider);
  final db = ref.watch(appDatabaseProvider);
  final connectivity = ref.watch(connectivityServiceProvider);
  final lastFmCoordinator = ref.watch(lastFmPlaybackCoordinatorProvider);

  final handler = MusiiAudioHandler(
    cacheRepository: cache,
    recentlyPlayedRepository: recents,
    database: db,
    connectivityService: connectivity,
    lastFmCoordinator: lastFmCoordinator,
    sleepTimer: ref.watch(soloSleepTimerProvider),
    listenBrainzCoordinator: ref.watch(listenBrainzPlaybackCoordinatorProvider),
    youtubeMusicHistory: ref.watch(youtubeMusicPlaybackHistoryProvider),
    youtubeMusic: ref.watch(youtubeMusicClientProvider),
  );
  return handler;
});

final playbackRepositoryProvider = Provider<PlaybackRepository>((ref) {
  final handler = ref.watch(musiiAudioHandlerProvider);
  return PlaybackRepositoryImpl(audioHandler: handler);
});

final playerStateProvider = StreamProvider<PlayerStateSnapshot>((ref) {
  final repo = ref.watch(playbackRepositoryProvider);
  return repo.watchPlayerState();
});

// Track equality uses the ID, so select metadata that can arrive during playback.
final currentTrackDetailsProvider = Provider((ref) {
  return ref.watch(
    playerStateProvider.select((state) {
      final track = state.value?.currentTrack;
      return (
        track: track,
        title: track?.title,
        artist: track?.artistName,
        album: track?.albumName,
        artworkPath: track?.artworkPath,
        artworkUrl: track?.artworkUrl,
        format: track?.format,
        bitrate: track?.bitrate,
        sampleRate: track?.sampleRate,
        channels: track?.channels,
        fileSize: track?.fileSize,
      );
    }),
  );
});

/// High-frequency position stream provider. Only widgets showing
/// real-time progress bars/scrubbers should watch this provider.
final playbackPositionProvider = Provider<Duration>((ref) {
  return ref.watch(
    playerStateProvider.select((s) => s.value?.position ?? Duration.zero),
  );
});

// Lyrics
final lyricsRepositoryProvider = Provider<LyricsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return LyricsRepositoryImpl(database: db);
});

final onlineLyricsRepositoryProvider = Provider<OnlineLyricsRepository>((ref) {
  final httpClient = http.Client();
  ref.onDispose(httpClient.close);
  return OnlineLyricsRepository(
    ref.watch(appDatabaseProvider),
    OnlineLyricsClient(httpClient, ref.watch(youtubeMusicClientProvider)),
  );
});

typedef LyricsRequest = ({LyricsTrack track, LyricSource? source});

final availableOnlineLyricsSourcesProvider = Provider.autoDispose
    .family<List<LyricSource>, LyricsTrack>(
      (ref, track) => onlineLyricSources(
        track,
        supportsYouTube:
            !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
      ),
    );

final onlineLyricsProvider = FutureProvider.autoDispose
    .family<TrackLyrics?, LyricsRequest>((ref, request) {
      final (:track, :source) = request;
      final available = ref.watch(availableOnlineLyricsSourcesProvider(track));
      final sources = source == null
          ? available
          : available.where((s) => s == source).toList();
      if (sources.isEmpty) return null;
      final player = ref.read(playerStateProvider).value;
      final duration = player?.currentTrack?.id == track.id
          ? player?.duration.inMilliseconds ?? 0
          : 0;
      var cancelled = false;
      ref.onDispose(() => cancelled = true);
      return ref
          .watch(onlineLyricsRepositoryProvider)
          .resolve(
            track,
            sources,
            durationMs: duration > 0 ? duration : track.durationMs,
            isCancelled: () => cancelled,
          );
    }, retry: (_, _) => null);

final resolvedLyricsProvider = Provider.autoDispose
    .family<AsyncValue<TrackLyrics?>, LyricsRequest>((ref, request) {
      final local = ref.watch(trackLyricsProvider(request.track.id));
      final stored = local.value;
      if (stored?.hasLyrics == true &&
          (request.source == null || stored?.source == request.source)) {
        return AsyncData(stored);
      }
      if (local.isLoading) return const AsyncLoading();
      if (local.hasError && request.source == null) return local;
      return ref.watch(onlineLyricsProvider(request));
    });

final lyricsPlaybackItemProvider =
    Provider<({String? trackId, String? itemId})>(
      (ref) => ref.watch(
        playerStateProvider.select(
          (state) => (
            trackId: state.value?.currentTrack?.id,
            itemId: state.value?.currentQueueItem?.id,
          ),
        ),
      ),
    );

final lyricsSourceSelectionProvider =
    NotifierProvider<LyricsSourceSelection, LyricSource?>(
      LyricsSourceSelection.new,
    );

class LyricsSourceSelection extends Notifier<LyricSource?> {
  @override
  LyricSource? build() {
    ref.watch(lyricsPlaybackItemProvider);
    return null;
  }

  void select(LyricSource? source) => state = source;
}

final trackLyricsProvider = StreamProvider.autoDispose
    .family<TrackLyrics?, String>((ref, trackId) {
      final repo = ref.watch(lyricsRepositoryProvider);
      return repo.watchLyricsForTrack(trackId);
    });

final currentTrackLyricsProvider = StreamProvider<TrackLyrics?>((ref) {
  final trackId = ref.watch(
    playerStateProvider.select((s) => s.value?.currentTrack?.id),
  );
  if (trackId == null) return Stream.value(null);
  final repo = ref.watch(lyricsRepositoryProvider);
  return repo.watchLyricsForTrack(trackId);
});

// Artist Artwork Downloader
final artistArtworkDownloaderProvider = Provider<ArtistArtworkDownloader>((
  ref,
) {
  final fs = ref.watch(appFileSystemProvider);
  final db = ref.watch(appDatabaseProvider);
  return ArtistArtworkDownloader(fileSystem: fs, database: db);
});

// Library
final musicLibraryRepositoryProvider = Provider<MusicLibraryRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final drive = ref.watch(googleDriveRepositoryProvider);
  final extractor = ref.watch(metadataExtractorProvider);
  final lyrics = ref.watch(lyricsRepositoryProvider);
  final fs = ref.watch(appFileSystemProvider);
  final downloader = ref.watch(artistArtworkDownloaderProvider);

  final repository = MusicLibraryRepositoryImpl(
    database: db,
    driveRepository: drive,
    authRepository: ref.watch(authRepositoryProvider),
    metadataExtractor: extractor,
    lyricsRepository: lyrics,
    fileSystem: fs,
    artistArtworkDownloader: downloader,
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final allTracksProvider = StreamProvider.family<List<Track>, String?>((
  ref,
  sortBy,
) {
  final repo = ref.watch(musicLibraryRepositoryProvider);
  return repo.watchAllTracks(sortBy: sortBy);
});

final allAlbumsProvider = StreamProvider<List<Album>>((ref) {
  final repo = ref.watch(musicLibraryRepositoryProvider);
  return repo.watchAllAlbums();
});

final allArtistsProvider = StreamProvider<List<Artist>>((ref) {
  final repo = ref.watch(musicLibraryRepositoryProvider);
  return repo.watchAllArtists();
});

final albumDetailProvider = StreamProvider.family<AlbumWithTracks?, String>((
  ref,
  albumId,
) {
  final repo = ref.watch(musicLibraryRepositoryProvider);
  return repo.watchAlbum(albumId);
});

final artistDetailProvider = StreamProvider.family<ArtistWithAlbums?, String>((
  ref,
  artistId,
) {
  final repo = ref.watch(musicLibraryRepositoryProvider);
  return repo.watchArtist(artistId);
});

final syncProgressProvider = StreamProvider<SyncProgress>((ref) {
  final repo = ref.watch(musicLibraryRepositoryProvider);
  return repo.watchSyncProgress();
});

final savedMusicSourceProvider = FutureProvider.autoDispose<MusicSource?>((
  ref,
) {
  final user = ref.watch(currentUserProvider).value;
  if (user == null) return Future.value(null);
  ref.watch(syncProgressProvider.select((p) => p.value?.phase));
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.musicSources)
        ..where((row) => row.id.equals('source_gdrive_${user.id}')))
      .getSingleOrNull();
});

// Search
final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final fs = ref.watch(appFileSystemProvider);
  return SearchRepositoryImpl(database: db, fileSystem: fs);
});

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  @override
  set state(String value) => super.state = value;
}

final searchQueryStateProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

final searchResultsProvider = FutureProvider.autoDispose<SearchResults>((
  ref,
) async {
  final query = ref.watch(searchQueryStateProvider);
  final repo = ref.watch(searchRepositoryProvider);
  if (query.trim().isEmpty) return const SearchResults();
  final db = ref.watch(appDatabaseProvider);
  final changes = db
      .tableUpdates(
        TableUpdateQuery.onAllTables([
          db.tracks,
          db.albums,
          db.artists,
          db.playlists,
        ]),
      )
      .listen((_) => ref.invalidateSelf());
  ref.onDispose(changes.cancel);
  final result = await repo.search(query);
  return result.fold(
    onSuccess: (results) => results,
    onFailure: (failure) => throw failure,
  );
}, retry: (_, _) => null);
