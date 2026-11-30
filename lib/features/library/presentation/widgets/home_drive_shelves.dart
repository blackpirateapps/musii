import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../google_drive/presentation/pages/drive_connect_page.dart';
import '../../../google_drive/presentation/pages/drive_folder_picker_page.dart';
import '../../../playlists/presentation/pages/playlist_detail_page.dart';
import '../../domain/entities/music_entities.dart';
import '../pages/album_detail_page.dart';
import '../pages/artist_detail_page.dart';
import '../pages/home_track_list_page.dart';
import '../pages/library_page.dart';
import '../providers/home_feed_provider.dart';
import 'home_artwork_card.dart';
import 'home_sections.dart';
import 'sync_progress_sheet.dart';

class HomeDriveShelves extends ConsumerWidget {
  const HomeDriveShelves({super.key, required this.showSetup});

  final bool showSetup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoriteTracksProvider);
    final recentTracks = ref.watch(allTracksProvider('recent'));
    final albums = ref.watch(allAlbumsProvider);
    final artists = ref.watch(allArtistsProvider);
    final playlists = ref.watch(drivePlaylistsProvider);

    void open(Widget page) =>
        Navigator.of(context)
            .push(CupertinoPageRoute<void>(builder: (_) => page));

    return SliverMainAxisGroup(
      slivers: [
        if (showSetup) const SliverToBoxAdapter(child: _DriveStatus()),
        _DriveSongs(title: 'Favorites', provider: favoriteTracksProvider),
        _DriveSongs(
          title: 'Recently Added',
          provider: allTracksProvider('recent'),
        ),
        _DriveShelf(
          title: 'Albums',
          state: albums,
          onRetry: () => ref.invalidate(allAlbumsProvider),
          onSeeAll: () =>
              open(const LibraryPage(initialCategory: LibraryCategory.albums)),
          itemBuilder: (album, width) => HomeArtworkCard.fromAlbum(
            key: ValueKey(album.id),
            album: album,
            width: width,
            onTap: () => open(AlbumDetailPage(albumId: album.id)),
          ),
        ),
        _DriveShelf(
          title: 'Playlists',
          state: playlists,
          onRetry: () => ref.invalidate(drivePlaylistsProvider),
          onSeeAll: () => open(
            const LibraryPage(
              initialCategory: LibraryCategory.playlists,
              drivePlaylistsOnly: true,
            ),
          ),
          itemBuilder: (playlist, width) => HomeArtworkCard(
            key: ValueKey(playlist.id),
            title: playlist.name,
            artworkPath: playlist.artworkPath,
            width: width,
            onTap: () => open(
              PlaylistDetailPage(
                playlistId: playlist.id,
                driveTracksOnly: true,
              ),
            ),
          ),
        ),
        _DriveShelf(
          title: 'Artists',
          state: artists,
          onRetry: () => ref.invalidate(allArtistsProvider),
          onSeeAll: () =>
              open(const LibraryPage(initialCategory: LibraryCategory.artists)),
          itemBuilder: (artist, width) => HomeArtworkCard(
            key: ValueKey(artist.id),
            title: artist.name,
            artworkPath: artist.artworkPath,
            circularArtwork: true,
            width: width,
            onTap: () => open(ArtistDetailPage(artistId: artist.id)),
          ),
        ),
        if (!showSetup &&
            favorites.value?.any(HomeSource.drive.includes) == false &&
            recentTracks.value?.any(HomeSource.drive.includes) == false &&
            albums.value?.isEmpty == true &&
            artists.value?.isEmpty == true &&
            playlists.value?.isEmpty == true)
          const SliverToBoxAdapter(child: _DriveStatus()),
      ],
    );
  }
}

class _DriveStatus extends ConsumerWidget {
  const _DriveStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final sync = ref.watch(syncProgressProvider).value;
    final source = user.value != null
        ? ref.watch(savedMusicSourceProvider)
        : null;
    if (sync?.isBusy == true || sync?.isResumable == true) {
      return HomeStatus(
        message: sync!.phase.displayMessage,
        action: 'View Sync',
        onPressed: () => showSyncProgressSheet(context),
        loading: sync.isBusy,
      );
    }
    if (user.hasError) {
      return HomeStatus(
        message: 'Could not load Drive connection',
        action: 'Retry',
        onPressed: () => ref.invalidate(currentUserProvider),
      );
    }
    if (user.isLoading || (source?.isLoading == true && !source!.hasValue)) {
      return const HomeStatus(message: 'Checking Google Drive…', loading: true);
    }
    if (source?.hasError == true) {
      return HomeStatus(
        message: 'Could not load the music folder',
        action: 'Retry',
        onPressed: () => ref.invalidate(savedMusicSourceProvider),
      );
    }
    if (user.value == null) {
      return HomeStatus(
        message: 'Google Drive is disconnected',
        action: 'Connect Google Drive',
        onPressed: () => Navigator.of(context).push(
          CupertinoPageRoute<void>(builder: (_) => const DriveConnectPage()),
        ),
      );
    }
    if (source?.value?.rootFolderId?.isNotEmpty != true) {
      return HomeStatus(
        message: 'Select a Drive folder for your music library.',
        action: 'Select Music Folder',
        onPressed: () => Navigator.of(context).push(
          CupertinoPageRoute<void>(
            builder: (_) => const DriveFolderPickerPage(),
          ),
        ),
      );
    }
    final tracks = ref.watch(allTracksProvider('recent'));
    if (tracks.value?.any(HomeSource.drive.includes) == false) {
      return const HomeStatus(message: 'No Music Indexed Yet');
    }
    return const SizedBox.shrink();
  }
}

class _DriveSongs extends ConsumerWidget {
  const _DriveSongs({required this.title, required this.provider});

  final String title;
  final StreamProvider<List<Track>> provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(provider);
    final queue = tracks.value?.where(HomeSource.drive.includes).toList() ?? [];
    return _DriveShelf(
      title: title,
      state: tracks,
      items: queue,
      onRetry: () => ref.invalidate(provider),
      onSeeAll: () => Navigator.of(context).push(
        CupertinoPageRoute<void>(
          builder: (_) =>
              HomeTrackListPage.drive(title: title, driveTracks: provider),
        ),
      ),
      itemBuilder: (track, width) {
        return HomeArtworkCard.fromTrack(
          key: ValueKey(track.id),
          track: track,
          width: width,
          onTap: () => playHomeTrack(ref, queue, queue.indexOf(track)),
        );
      },
    );
  }
}

class _DriveShelf<T> extends StatelessWidget {
  const _DriveShelf({
    required this.title,
    required this.state,
    this.items,
    required this.onRetry,
    required this.onSeeAll,
    required this.itemBuilder,
  });

  final String title;
  final AsyncValue<List<T>> state;
  final List<T>? items;
  final VoidCallback onRetry;
  final VoidCallback onSeeAll;
  final Widget Function(T item, double width) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final visible = items ?? state.value ?? [];
    return SliverMainAxisGroup(
      slivers: [
        if (visible.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: HomeSectionHeader(title: title, onSeeAll: onSeeAll),
          ),
          SliverToBoxAdapter(
            child: HomeArtworkShelf(
              itemCount: visible.length,
              itemBuilder: (_, index, width) =>
                  itemBuilder(visible[index], width),
            ),
          ),
        ],
        if (state.hasError)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: 'Could not load ${title.toLowerCase()}',
              action: 'Retry',
              onPressed: onRetry,
            ),
          ),
      ],
    );
  }
}
