import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../playlists/domain/entities/playlist.dart';
import '../../../playlists/presentation/pages/playlist_detail_page.dart';
import '../../../youtube_music/presentation/youtube_music_account_feed_page.dart';
import '../../domain/entities/music_entities.dart';
import '../widgets/album_card.dart';
import '../widgets/artist_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/library_list_controls.dart';
import '../widgets/playlist_card.dart';
import '../widgets/song_row.dart';
import '../widgets/track_overflow_sheet.dart';
import 'album_detail_page.dart';
import 'artist_detail_page.dart';

enum LibraryCategory {
  albums('Albums', [LibrarySort.artist, LibrarySort.releaseYear]),
  artists('Artists', [LibrarySort.mostSongs]),
  songs('Songs', [
    LibrarySort.artist,
    LibrarySort.album,
    LibrarySort.recentlyAdded,
  ]),
  playlists('Playlists', [LibrarySort.recentlyUpdated, LibrarySort.mostSongs]);

  const LibraryCategory(this.label, this.sortOptions);

  final String label;
  final List<LibrarySort> sortOptions;
}

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({
    super.key,
    this.initialCategory,
    this.drivePlaylistsOnly = false,
  });

  final LibraryCategory? initialCategory;
  final bool drivePlaylistsOnly;

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  late LibraryCategory _selectedCategory =
      widget.initialCategory ?? LibraryCategory.albums;
  final _sortByCategory = <LibraryCategory, LibrarySort>{};
  String _filter = '';

  static const _noMatches = SliverFillRemaining(
    hasScrollBody: false,
    child: EmptyState(
      icon: CupertinoIcons.search,
      title: 'No matching items',
      subtitle: 'Try a different filter.',
    ),
  );

  void _showNewPlaylistDialog() {
    final controller = TextEditingController();
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('New Playlist'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12.0),
          child: CupertinoTextField(
            controller: controller,
            placeholder: 'Playlist Name',
            autofocus: true,
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('Create'),
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                Navigator.pop(ctx);
                await ref.read(playlistRepositoryProvider).createPlaylist(name);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTab(LibraryCategory category, bool isDark) {
    final isSelected = _selectedCategory == category;
    return GestureDetector(
      onTap: () {
        if (_selectedCategory != category) {
          FocusScope.of(context).unfocus();
          setState(() {
            _selectedCategory = category;
            _filter = '';
          });
        }
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(right: 24.0, bottom: 8.0, top: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              category.label,
              style: TextStyle(
                fontSize: 18,
                letterSpacing: -0.2,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected
                    ? (isDark ? CupertinoColors.white : CupertinoColors.black)
                    : (isDark
                          ? CupertinoColors.white.withOpacity(0.5)
                          : CupertinoColors.black.withOpacity(0.5)),
              ),
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              height: 2,
              width: isSelected ? 24 : 0,
              decoration: BoxDecoration(
                color: isSelected
                    ? (isDark ? CupertinoColors.white : CupertinoColors.black)
                    : CupertinoColors.transparent,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final category = _selectedCategory;
    final sort = _sortByCategory[category] ?? LibrarySort.libraryOrder;
    final albumsAsync = ref.watch(allAlbumsProvider);
    final artistsAsync = ref.watch(allArtistsProvider);
    final songsAsync = ref.watch(
      allTracksProvider(sort == LibrarySort.recentlyAdded ? 'recent' : null),
    );
    final playlistsAsync = ref.watch(
      widget.drivePlaylistsOnly ? drivePlaylistsProvider : playlistsProvider,
    );
    final currentTrackId = ref.watch(
      playerStateProvider.select((s) => s.value?.currentTrack?.id),
    );

    return CupertinoPageScaffold(
      navigationBar: widget.initialCategory == null
          ? null
          : const CupertinoNavigationBar(previousPageTitle: 'Home'),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        cacheExtent: 600.0,
        slivers: [
          // Custom Quiet Header & Tabs
          SliverToBoxAdapter(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'Library',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1.0,
                            color: isDark
                                ? CupertinoColors.white
                                : CupertinoColors.black,
                          ),
                        ),
                        if (_selectedCategory == LibraryCategory.playlists &&
                            !widget.drivePlaylistsOnly)
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            minSize: 0,
                            onPressed: _showNewPlaylistDialog,
                            child: Icon(
                              CupertinoIcons.add,
                              size: 24,
                              color: isDark
                                  ? CupertinoColors.white
                                  : CupertinoColors.black,
                            ),
                          ),
                      ],
                    ),
                    if (widget.initialCategory == null)
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) =>
                                const YouTubeMusicAccountFeedPage.library(),
                          ),
                        ),
                        child: const Text('YouTube Music Library'),
                      ),
                    const SizedBox(height: 24),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          for (final tab in LibraryCategory.values)
                            _buildTab(tab, isDark),
                        ],
                      ),
                    ),
                    LibraryListControls(
                      key: ValueKey(category),
                      filterHint: 'Filter ${category.label.toLowerCase()}',
                      onFilterChanged: (filter) =>
                          setState(() => _filter = filter),
                      sort: sort,
                      extraSortOptions: category.sortOptions,
                      onSortChanged: (value) =>
                          setState(() => _sortByCategory[category] = value),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Content based on Selected Category
          switch (_selectedCategory) {
            // 0: Albums Grid
            LibraryCategory.albums => albumsAsync.when(
              loading: () => const SliverFillRemaining(
                child: Center(child: CupertinoActivityIndicator()),
              ),
              error: (e, _) => SliverFillRemaining(
                child: EmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: 'Error loading albums',
                  subtitle: e.toString(),
                ),
              ),
              data: (allAlbums) {
                if (allAlbums.isEmpty) {
                  return const SliverFillRemaining(
                    child: EmptyState(
                      icon: CupertinoIcons.music_albums,
                      title: 'No Albums Found',
                      subtitle: 'Audio albums indexed from Google Drive will appear here.',
                    ),
                  );
                }
                final albums = filterAndSortLibraryItems<Album>(
                  allAlbums,
                  filter: _filter,
                  sort: sort,
                  name: (album) => album.title,
                  searchFields: (album) => [album.title, album.artistName],
                  compare: switch (sort) {
                    LibrarySort.artist => (a, b) => compareLibraryNames(
                      a.artistName,
                      b.artistName,
                    ),
                    LibrarySort.releaseYear => (
                      a,
                      b,
                    ) => (b.year ?? 0).compareTo(a.year ?? 0),
                    _ => null,
                  },
                );
                if (albums.isEmpty) return _noMatches;

                final screenWidth = MediaQuery.of(context).size.width;
                final crossAxisCount = screenWidth > 600 ? 4 : 2;
                final itemWidth =
                    (screenWidth -
                        (AppSpacing.md * 2) -
                        ((crossAxisCount - 1) * AppSpacing.md)) /
                    crossAxisCount;

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: 24.0,
                      childAspectRatio: itemWidth / (itemWidth + 60),
                    ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final album = albums[index];
                      return AlbumCard(
                        album: album,
                        width: itemWidth,
                        onTap: () {
                          Navigator.of(context).push(
                            CupertinoPageRoute(
                              builder: (_) =>
                                  AlbumDetailPage(albumId: album.id),
                            ),
                          );
                        },
                      );
                    }, childCount: albums.length),
                  ),
                );
              },
            ),

            // 1: Artists List
            LibraryCategory.artists => artistsAsync.when(
              loading: () => const SliverFillRemaining(
                child: Center(child: CupertinoActivityIndicator()),
              ),
              error: (e, _) => SliverFillRemaining(
                child: EmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: 'Error loading artists',
                  subtitle: e.toString(),
                ),
              ),
              data: (allArtists) {
                if (allArtists.isEmpty) {
                  return const SliverFillRemaining(
                    child: EmptyState(
                      icon: CupertinoIcons.person_2,
                      title: 'No Artists Found',
                      subtitle:
                          'Artists found in your music tags will appear here.',
                    ),
                  );
                }
                final artists = filterAndSortLibraryItems<Artist>(
                  allArtists,
                  filter: _filter,
                  sort: sort,
                  name: (artist) => artist.name,
                  searchFields: (artist) => [artist.name],
                  compare: sort == LibrarySort.mostSongs
                      ? (a, b) => b.trackCount.compareTo(a.trackCount)
                      : null,
                );
                if (artists.isEmpty) return _noMatches;

                final screenWidth = MediaQuery.of(context).size.width;
                final crossAxisCount = screenWidth > 600 ? 4 : 2;
                final itemWidth =
                    (screenWidth -
                        (AppSpacing.md * 2) -
                        ((crossAxisCount - 1) * AppSpacing.md)) /
                    crossAxisCount;

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: 24.0,
                      childAspectRatio: itemWidth / (itemWidth * (4 / 3) + 50),
                    ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final artist = artists[index];
                      return ArtistCard(
                        artist: artist,
                        onTap: () {
                          Navigator.of(context).push(
                            CupertinoPageRoute(
                              builder: (_) =>
                                  ArtistDetailPage(artistId: artist.id),
                            ),
                          );
                        },
                      );
                    }, childCount: artists.length),
                  ),
                );
              },
            ),

            // 2: Songs List
            LibraryCategory.songs => songsAsync.when(
              loading: () => const SliverFillRemaining(
                child: Center(child: CupertinoActivityIndicator()),
              ),
              error: (e, _) => SliverFillRemaining(
                child: EmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: 'Error loading songs',
                  subtitle: e.toString(),
                ),
              ),
              data: (allSongs) {
                if (allSongs.isEmpty) {
                  return const SliverFillRemaining(
                    child: EmptyState(
                      icon: CupertinoIcons.music_note,
                      title: 'No Songs Found',
                      subtitle:
                          'Tracks synced from Google Drive will appear here.',
                    ),
                  );
                }
                final songs = filterAndSortLibraryItems<Track>(
                  allSongs,
                  filter: _filter,
                  sort: sort,
                  name: (song) => song.title,
                  searchFields: (song) => [
                    song.title,
                    song.artistName,
                    song.albumName,
                    song.genre,
                  ],
                  compare: switch (sort) {
                    LibrarySort.artist => (a, b) => compareLibraryNames(
                      a.artistName,
                      b.artistName,
                    ),
                    LibrarySort.album => (a, b) => compareLibraryNames(
                      a.albumName,
                      b.albumName,
                    ),
                    _ => null,
                  },
                );
                if (songs.isEmpty) return _noMatches;

                return SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final track = songs[index];
                    final isPlaying = currentTrackId == track.id;
                    return SongRow(
                      track: track,
                      isPlaying: isPlaying,
                      onTap: () => ref
                          .read(playbackRepositoryProvider)
                          .playTrack(track, queue: songs, queueIndex: index),
                      onMore: () => showTrackActionSheet(
                        context: context,
                        track: track,
                        ref: ref,
                      ),
                    );
                  }, childCount: songs.length),
                );
              },
            ),

            // 3: Playlists List
            LibraryCategory.playlists => playlistsAsync.when(
              loading: () => const SliverFillRemaining(
                child: Center(child: CupertinoActivityIndicator()),
              ),
              error: (e, _) => SliverFillRemaining(
                child: EmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: 'Error loading playlists',
                  subtitle: e.toString(),
                ),
              ),
              data: (allPlaylists) {
                if (allPlaylists.isEmpty) {
                  return SliverFillRemaining(
                    child: EmptyState(
                      icon: CupertinoIcons.music_note_list,
                      title: 'No Playlists Yet',
                      subtitle:
                          'Create a playlist to organize your favorite songs.',
                      actionLabel: 'Create Playlist',
                      onAction: _showNewPlaylistDialog,
                    ),
                  );
                }
                final playlists = filterAndSortLibraryItems<Playlist>(
                  allPlaylists,
                  filter: _filter,
                  sort: sort,
                  name: (playlist) => playlist.name,
                  searchFields: (playlist) => [
                    playlist.name,
                    playlist.description,
                  ],
                  compare: switch (sort) {
                    LibrarySort.recentlyUpdated => (
                      a,
                      b,
                    ) => b.updatedAt.compareTo(a.updatedAt),
                    LibrarySort.mostSongs => (a, b) => b.trackCount.compareTo(
                      a.trackCount,
                    ),
                    _ => null,
                  },
                );
                if (playlists.isEmpty) return _noMatches;

                final screenWidth = MediaQuery.of(context).size.width;
                final crossAxisCount = screenWidth > 600 ? 4 : 2;
                final itemWidth =
                    (screenWidth -
                        (AppSpacing.md * 2) -
                        ((crossAxisCount - 1) * AppSpacing.md)) /
                    crossAxisCount;

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: 24.0,
                      childAspectRatio: itemWidth / (itemWidth + 60),
                    ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final pl = playlists[index];
                      return PlaylistCard(
                        playlist: pl,
                        onTap: () {
                          Navigator.of(context).push(
                            CupertinoPageRoute(
                              builder: (_) => PlaylistDetailPage(
                                playlistId: pl.id,
                                driveTracksOnly: widget.drivePlaylistsOnly,
                              ),
                            ),
                          );
                        },
                      );
                    }, childCount: playlists.length),
                  ),
                );
              },
            ),
          },

          // Bottom padding for mini-player
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}
