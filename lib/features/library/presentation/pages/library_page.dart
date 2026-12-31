import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../playlist_import/presentation/playlist_import_page.dart';
import '../../../playlists/domain/entities/playlist.dart';
import '../../../playlists/presentation/new_playlist_form.dart';
import '../../../playlists/presentation/pages/playlist_detail_page.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_account_feed_page.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import '../../domain/entities/music_entities.dart';
import '../providers/home_feed_provider.dart';
import '../providers/library_feed_provider.dart';
import '../widgets/album_card.dart';
import '../widgets/artist_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/library_list_controls.dart';
import '../widgets/library_surfaces.dart';
import '../widgets/section_header.dart';
import '../widgets/playlist_card.dart';
import '../widgets/song_row.dart';
import '../widgets/track_overflow_sheet.dart';
import 'album_detail_page.dart';
import 'artist_detail_page.dart';
import '../widgets/track_selection.dart';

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
    this.scopedSource,
  });

  final LibraryCategory? initialCategory;
  final bool drivePlaylistsOnly;
  final HomeSource? scopedSource;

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

  static const _localNoMatches = SliverToBoxAdapter(
    child: EmptyState(
      icon: CupertinoIcons.search,
      title: 'No matching items',
      subtitle: 'Try a different filter.',
    ),
  );

  Widget _localStatus(Widget child) => widget.scopedSource == null
      ? SliverFillRemaining(child: child)
      : SliverToBoxAdapter(child: child);

  Future<void> _showAddPlaylist() async {
    final action = await showAddPlaylistSheet(context);
    if (!mounted || action == null) return;
    switch (action) {
      case PlaylistAddAction.create:
        await showNewPlaylistForm(context);
      case PlaylistAddAction.import:
        final id = await showPlaylistImport(context);
        if (mounted && id != null) {
          await context.push('/library/playlist/$id');
        }
    }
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
    final scope = widget.scopedSource;
    final showLocal = scope != HomeSource.youtube;
    final showRemote = scope == HomeSource.all || scope == HomeSource.youtube;
    final playlists = category == LibraryCategory.playlists;
    final remoteCategory = playlists
        ? YouTubeMusicCategory.playlists
        : YouTubeMusicCategory.artists;
    final albumsAsync = category == LibraryCategory.albums
        ? ref.watch(allAlbumsProvider)
        : const AsyncData<List<Album>>([]);
    final artistsAsync = showLocal && category == LibraryCategory.artists
        ? ref.watch(allArtistsProvider)
        : const AsyncData<List<Artist>>([]);
    final songsAsync = category == LibraryCategory.songs
        ? ref.watch(
            allTracksProvider(
              sort == LibrarySort.recentlyAdded ? 'recent' : null,
            ),
          )
        : const AsyncData<List<Track>>([]);
    final playlistsAsync = playlists
        ? ref.watch(
            widget.drivePlaylistsOnly
                ? drivePlaylistsProvider
                : playlistsProvider,
          )
        : const AsyncData<List<Playlist>>([]);
    final currentTrackId = category == LibraryCategory.songs
        ? ref.watch(
            playerStateProvider.select((s) => s.value?.currentTrack?.id),
          )
        : null;
    final account = showRemote
        ? ref.watch(activeYouTubeMusicAccountProvider)
        : null;
    final remote = account == null
        ? null
        : ref.watch(libraryAccountFeedProvider((account, remoteCategory)));
    final saved = showRemote
        ? ref.watch(savedYouTubeCollectionsProvider(remoteCategory)).value ??
              const []
        : const <SavedYouTubeMusicCollection>[];
    final collections = mergeSavedYouTubeCollections(
      saved,
      remote?.asData?.value.collections ?? [],
    );
    final linkedIds = {
      for (final playlist in playlistsAsync.value ?? const <Playlist>[])
        if (playlist.youtubePlaylistId case final id?) 'VL$id',
    };
    final remoteCollections = filterAndSortLibraryItems(
      collections.where((item) => !linkedIds.contains(item.browseId)).toList(),
      filter: _filter,
      sort: switch (sort) {
        LibrarySort.nameAscending || LibrarySort.nameDescending => sort,
        _ => LibrarySort.libraryOrder,
      },
      name: (item) => item.title,
      searchFields: (item) => [item.title, item.subtitle],
    );

    return CupertinoPageScaffold(
      navigationBar: widget.initialCategory == null
          ? null
          : CupertinoNavigationBar(
              previousPageTitle: scope == null ? 'Home' : 'Library',
            ),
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
                        Expanded(
                          child: Text(
                            playlists ? 'Playlists' : 'Library',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.0,
                              color: isDark
                                  ? CupertinoColors.white
                                  : CupertinoColors.black,
                            ),
                          ),
                        ),
                        if (playlists)
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: _showAddPlaylist,
                            child: const Icon(
                              CupertinoIcons.add,
                              size: 24,
                              semanticLabel: 'Add Playlist',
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
                          for (final tab
                              in scope == null
                                  ? LibraryCategory.values
                                  : [category])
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
                      extraSortOptions: showLocal
                          ? category.sortOptions
                          : const [],
                      onSortChanged: (value) =>
                          setState(() => _sortByCategory[category] = value),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (scope == HomeSource.all)
            SliverToBoxAdapter(
              child: SectionHeader(
                title: playlists ? 'Musii Playlists' : HomeSource.drive.label,
              ),
            ),
          switch (_selectedCategory) {
            LibraryCategory.artists when !showLocal =>
              const SliverToBoxAdapter(),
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
              loading: () => _localStatus(
                const Center(child: CupertinoActivityIndicator()),
              ),
              error: (e, _) => _localStatus(
                EmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: 'Error loading artists',
                  subtitle: e.toString(),
                ),
              ),
              data: (allArtists) {
                if (allArtists.isEmpty) {
                  return _localStatus(
                    const EmptyState(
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
                if (artists.isEmpty) {
                  return scope == null ? _noMatches : _localNoMatches;
                }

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
              loading: () => _localStatus(
                const Center(child: CupertinoActivityIndicator()),
              ),
              error: (e, _) => _localStatus(
                EmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: 'Error loading playlists',
                  subtitle: e.toString(),
                ),
              ),
              data: (allPlaylists) {
                if (!showLocal) {
                  allPlaylists = allPlaylists
                      .where((item) => item.youtubePlaylistId != null)
                      .toList();
                  if (allPlaylists.isEmpty) return const SliverToBoxAdapter();
                }
                if (allPlaylists.isEmpty) {
                  final driveScope = scope == HomeSource.drive;
                  return _localStatus(
                    EmptyState(
                      icon: CupertinoIcons.music_note_list,
                      title: driveScope
                          ? 'No Google Drive Playlists'
                          : 'No Playlists Yet',
                      subtitle: driveScope ? null : 'Create a playlist to organize your favorite songs.',
                      actionLabel: 'Add Playlist',
                      onAction: _showAddPlaylist,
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
                if (playlists.isEmpty) {
                  return scope == null ? _noMatches : _localNoMatches;
                }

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

          if (showRemote) ...[
            if (scope == HomeSource.all)
              const SliverToBoxAdapter(
                child: SectionHeader(title: 'YouTube Music'),
              ),
            if (remoteCollections.isNotEmpty)
              YouTubeMusicCollectionSliver(
                collections: remoteCollections,
                account: account,
              ),
            if (collections.any((item) => !linkedIds.contains(item.browseId)) &&
                remoteCollections.isEmpty)
              _localNoMatches,
            SliverToBoxAdapter(
              child: LibraryAccountStatus(
                account: account,
                category: remoteCategory,
                feed: remote,
                hasSavedCollections: saved.isNotEmpty,
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: SizedBox(height: scope == null ? 100 : AppSpacing.md),
          ),
        ],
      ).withTrackSelection(scopeId: (category, scope, account, _filter)),
    );
  }
}
