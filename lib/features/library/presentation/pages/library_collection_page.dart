import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../cache/presentation/collection_downloads.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../metadata/domain/services/metadata_normalization_service.dart';
import '../../../youtube_music/domain/youtube_music_account.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import '../../domain/entities/music_entities.dart';
import '../providers/home_feed_provider.dart';
import '../providers/library_feed_provider.dart';
import '../widgets/album_artwork.dart';
import '../widgets/downloaded_collection_shelf.dart';
import '../widgets/drive_library_status.dart';
import '../widgets/home_sections.dart';
import '../widgets/home_surfaces.dart';
import '../widgets/library_list_controls.dart';
import '../widgets/library_surfaces.dart';
import '../widgets/track_overflow_sheet.dart';
import '../widgets/track_selection.dart';
import '../../../cache/presentation/track_title.dart';

enum LibraryAlbumView { collection, recent, saved }

enum _LibrarySongView { collection, downloads, favorites }

class LibraryCollectionPage extends ConsumerStatefulWidget {
  const LibraryCollectionPage.songs({super.key, required this.initialSource})
    : category = YouTubeMusicCategory.songs,
      albumView = LibraryAlbumView.collection,
      _songView = _LibrarySongView.collection;

  const LibraryCollectionPage.downloads({
    super.key,
    required this.initialSource,
  }) : category = YouTubeMusicCategory.songs,
       albumView = LibraryAlbumView.collection,
       _songView = _LibrarySongView.downloads;

  const LibraryCollectionPage.favorites({
    super.key,
    required this.initialSource,
  }) : category = YouTubeMusicCategory.songs,
       albumView = LibraryAlbumView.collection,
       _songView = _LibrarySongView.favorites;

  const LibraryCollectionPage.albums({
    super.key,
    required this.initialSource,
    required this.albumView,
  }) : category = YouTubeMusicCategory.albums,
       _songView = _LibrarySongView.collection;

  final HomeSource initialSource;
  final YouTubeMusicCategory category;
  final LibraryAlbumView albumView;
  final _LibrarySongView _songView;

  @override
  ConsumerState<LibraryCollectionPage> createState() =>
      _LibraryCollectionPageState();
}

class _LibraryCollectionPageState extends ConsumerState<LibraryCollectionPage> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  late HomeSource _source = widget.initialSource;
  late LibrarySort _sort = switch (widget.albumView) {
    LibraryAlbumView.recent => LibrarySort.recentlyAdded,
    LibraryAlbumView.saved => LibrarySort.libraryOrder,
    LibraryAlbumView.collection => LibrarySort.nameAscending,
  };
  String _query = '';
  int _playRequest = 0;

  bool get _songs => widget.category == YouTubeMusicCategory.songs;
  bool get _favorites => widget._songView == _LibrarySongView.favorites;
  bool get _downloads => widget._songView == _LibrarySongView.downloads;
  bool get _localSongs => widget._songView != _LibrarySongView.collection;
  bool get _recent => widget.albumView == LibraryAlbumView.recent;

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _selectSource(HomeSource source) {
    if (_source == source) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _source = source);
  }

  void _setQuery(String query) {
    if (query == _query) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _query = query);
  }

  void _clearSearch() {
    _search.clear();
    _setQuery('');
  }

  List<LibrarySort> get _sortOptions => [
    if (_recent && _source != HomeSource.youtube) LibrarySort.recentlyAdded,
    LibrarySort.nameAscending,
    LibrarySort.nameDescending,
    LibrarySort.libraryOrder,
    LibrarySort.artist,
    if (_songs) LibrarySort.album,
    if (_songs && _source != HomeSource.youtube) LibrarySort.recentlyAdded,
    if (!_songs && _source != HomeSource.youtube) LibrarySort.releaseYear,
  ];

  List<Track> _sortedTracks(
    Iterable<Track> localTracks,
    List<Track> remoteTracks,
    LibrarySort sort,
  ) {
    final unique = <String, Track>{};
    for (final track in [...localTracks, ...remoteTracks]) {
      unique.putIfAbsent(libraryTrackIdentity(track), () => track);
    }
    return sortLibraryCollection(
      unique.values.toList(),
      query: _query,
      sort: sort,
      title: (track) => track.title,
      artist: (track) => track.artistName,
      identity: libraryTrackIdentity,
      searchFields: (track) => [track.title, track.artistName, track.albumName],
      compareField: switch (sort) {
        LibrarySort.artist => (a, b) => compareLibraryNames(
          a.artistName,
          b.artistName,
        ),
        LibrarySort.album => (a, b) => compareLibraryNames(
          a.albumName,
          b.albumName,
        ),
        LibrarySort.recentlyAdded => (a, b) => compareNewestFirst(
          a.addedAt,
          b.addedAt,
        ),
        _ => null,
      },
    );
  }

  List<LibraryAlbum> _sortedAlbums(
    List<Album> driveAlbums,
    List<YouTubeMusicCollection> remoteAlbums,
    Map<String, DateTime> dates,
    LibrarySort sort,
  ) {
    final unique = <String, LibraryAlbum>{};
    for (final album in driveAlbums) {
      if (_recent && !dates.containsKey(album.id)) continue;
      final item = LibraryAlbum.drive(album);
      unique.putIfAbsent(item.identity, () => item);
    }
    for (final collection in remoteAlbums) {
      final item = LibraryAlbum.youtube(collection);
      unique.putIfAbsent(item.identity, () => item);
    }
    return sortLibraryCollection(
      unique.values.toList(),
      query: _query,
      sort: sort,
      title: (album) => album.title,
      artist: (album) => album.artist,
      identity: (album) => album.identity,
      searchFields: (album) => [album.title, album.artist],
      compareField: switch (sort) {
        LibrarySort.artist => (a, b) => compareLibraryNames(a.artist, b.artist),
        LibrarySort.releaseYear => (a, b) => compareNewestFirst<num>(
          a.drive?.year,
          b.drive?.year,
        ),
        LibrarySort.recentlyAdded => (a, b) => compareNewestFirst(
          dates[a.id],
          dates[b.id],
        ),
        _ => null,
      },
    );
  }

  Future<void> _play(
    List<Track> visible,
    YouTubeMusicAccount? account, {
    int index = 0,
    bool shuffle = false,
    bool collection = true,
  }) async {
    FocusScope.of(context).unfocus();
    final tracks = List<Track>.unmodifiable(visible);
    final remote = tracks.where(HomeSource.youtube.includes).toList();
    final request = ++_playRequest;
    try {
      if (!_localSongs && remote.isNotEmpty) {
        await ref.read(youtubeMusicRepositoryProvider).saveTracks(remote);
      }
      if (!mounted || request != _playRequest) return;
      if (!_localSongs &&
          remote.isNotEmpty &&
          !identical(account, ref.read(activeYouTubeMusicAccountProvider))) {
        return;
      }
      final playback = ref.read(playbackRepositoryProvider);
      if (!collection && ref.read(jamControllerProvider)?.joined == true) {
        await playback.playTrack(tracks[index]);
      } else {
        await playback.playCollection(
          tracks,
          startIndex: index,
          shuffle: shuffle,
        );
      }
    } catch (error) {
      if (mounted && request == _playRequest) _showPlaybackError(error);
    }
  }

  Future<void> _showActions(
    Track track, {
    required YouTubeMusicAccount? account,
    required VoidCallback onPlay,
  }) async {
    FocusScope.of(context).unfocus();
    try {
      if (!_localSongs && track.youtubeVideoId != null) {
        await ref.read(youtubeMusicRepositoryProvider).saveTracks([track]);
        if (!mounted ||
            !identical(account, ref.read(activeYouTubeMusicAccountProvider))) {
          return;
        }
      }
      if (!mounted) return;
      await showTrackActionSheet(
        context: context,
        track: track,
        ref: ref,
        onPlay: onPlay,
        trackContext: _favorites
            ? TrackActionContext.favorites
            : TrackActionContext.library,
      );
    } catch (error) {
      if (mounted) _showPlaybackError(error);
    }
  }

  void _showPlaybackError(Object error) {
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Could not play music'),
        content: Text(youtubeMusicErrorMessage(error)),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final includeDrive = _source != HomeSource.youtube;
    final includeYouTube =
        _source != HomeSource.drive && !_recent && !_localSongs;
    final localTracksProvider = _favorites
        ? favoriteTracksProvider
        : allTracksProvider(null);
    final trackFeed = _localSongs || includeDrive && (_songs || _recent)
        ? ref.watch(localTracksProvider)
        : null;
    final driveAlbums = includeDrive && !_songs
        ? ref.watch(allAlbumsProvider)
        : null;
    final account = includeYouTube
        ? ref.watch(activeYouTubeMusicAccountProvider)
        : null;
    final feed = account == null
        ? null
        : ref.watch(libraryAccountFeedProvider((account, widget.category)));
    final page = feed?.asData?.value;
    final savedAlbums = includeYouTube && !_songs
        ? ref
              .watch(
                savedYouTubeCollectionsProvider(YouTubeMusicCategory.albums),
              )
              .value
        : null;
    final sortOptions = _sortOptions;
    final sort = sortOptions.contains(_sort)
        ? _sort
        : LibrarySort.nameAscending;
    final localTracks = trackFeed?.value ?? const <Track>[];
    final downloadedCollections = _downloads
        ? ref.watch(downloadedCollectionsProvider)
        : null;
    final downloadedTracks = _downloads
        ? localTracks.where((track) => track.isPinnedOffline && track.isCached)
        : const Iterable<Track>.empty();
    final scopedDownloadIds = <String>{
      for (final track in downloadedTracks)
        if (_source.includes(track)) track.id,
    };
    final groups = sortLibraryCollection<DownloadedCollection>(
      [
        for (final item
            in downloadedCollections?.value ?? const <DownloadedCollection>[])
          if (item.trackIds.any(scopedDownloadIds.contains)) item,
      ],
      query: _query,
      sort: sort,
      title: (item) => item.collection.title,
      artist: (item) => item.collection.album?.artist,
      identity: (item) => item.collection.id,
      searchFields: (item) => [
        item.collection.title,
        item.collection.album?.artist,
      ],
      compareField: sort == LibrarySort.artist
          ? (a, b) => compareLibraryNames(
              a.collection.album?.artist,
              b.collection.album?.artist,
            )
          : null,
    );
    final tracks = _songs
        ? _sortedTracks(
            localTracks.where(
              (track) => switch (widget._songView) {
                _LibrarySongView.collection => HomeSource.drive.includes(track),
                _LibrarySongView.downloads => scopedDownloadIds.contains(
                  track.id,
                ),
                _LibrarySongView.favorites => _source.includes(track),
              },
            ),
            page?.tracks ?? [],
            sort,
          )
        : const <Track>[];
    final albums = _songs
        ? const <LibraryAlbum>[]
        : _sortedAlbums(
            driveAlbums?.value ?? [],
            mergeSavedYouTubeCollections(
              savedAlbums ?? [],
              page?.collections ?? [],
            ),
            _recent
                ? driveAlbumAdditionDates(trackFeed?.value ?? [])
                : const {},
            sort,
          );
    final driveLoading = [
      trackFeed,
      driveAlbums,
      downloadedCollections,
    ].nonNulls.any((state) => state.isLoading && !state.hasValue);
    final driveError =
        trackFeed?.hasError == true ||
        driveAlbums?.hasError == true ||
        downloadedCollections?.hasError == true;
    final remoteLoading = account != null
        ? feed?.isLoading == true
        : includeYouTube && ref.watch(youtubeMusicAccountProvider).isLoading;
    final hasQuery = MetadataNormalizationService.searchKey(_query).isNotEmpty;
    final noMatches =
        hasQuery &&
        tracks.isEmpty &&
        albums.isEmpty &&
        groups.isEmpty &&
        !driveLoading &&
        !remoteLoading;
    final title = switch (widget._songView) {
      _LibrarySongView.downloads =>
        trackFeed?.hasValue == true
            ? 'Downloads (${downloadedTracks.length})'
            : 'Downloads',
      _LibrarySongView.favorites => 'Favorites',
      _LibrarySongView.collection =>
        _recent ? 'Recently Added' : widget.category.label,
    };
    final sortButton = LibrarySortButton(
      sort: sort,
      options: sortOptions,
      onChanged: (value) => setState(() => _sort = value),
    );

    return LibraryScaffold(
      controller: _scroll,
      songSelectionId: (_source, widget.category, account, _query),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              libraryGutter,
              2,
              libraryGutter,
              _songs ? 12 : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CupertinoButton(
                    minimumSize: const Size.square(48),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      FocusScope.of(context).unfocus();
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/library');
                      }
                    },
                    child: Semantics(
                      label: 'Back to Library',
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.chevron_back,
                            size: 19,
                            color: homeActionColor(context),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Library',
                            style: TextStyle(color: homeActionColor(context)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                LibraryTitle(title),
                const SizedBox(height: 3),
                LibrarySourceChips(source: _source, onSelect: _selectSource),
                const SizedBox(height: 3),
                CupertinoTextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onChanged: _setQuery,
                  placeholder: _downloads
                      ? 'Search downloads'
                      : 'Search ${widget.category.label.toLowerCase()}',
                  placeholderStyle: TextStyle(
                    color: homeSecondaryColor(context),
                    fontSize: 16,
                  ),
                  style: TextStyle(
                    color: CupertinoColors.label.resolveFrom(context),
                    fontSize: 16,
                  ),
                  decoration: librarySurface(context, radius: AppRadii.small),
                  padding: const EdgeInsets.symmetric(
                    vertical: 14.5,
                    horizontal: 5,
                  ),
                  prefix: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 13,
                      end: 4,
                    ),
                    child: Icon(
                      CupertinoIcons.search,
                      size: 20,
                      color: homeSecondaryColor(context),
                    ),
                  ),
                  suffixMode: OverlayVisibilityMode.always,
                  suffix: _query.isEmpty
                      ? null
                      : CupertinoButton(
                          minimumSize: const Size.square(48),
                          padding: EdgeInsets.zero,
                          onPressed: _clearSearch,
                          child: Semantics(
                            label: 'Clear search',
                            excludeSemantics: true,
                            child: Icon(
                              CupertinoIcons.xmark_circle_fill,
                              size: 18,
                              color: homeSecondaryColor(context),
                            ),
                          ),
                        ),
                ),
                if (_songs) const SizedBox(height: 11),
                if (_songs)
                  _SongControls(
                    sortButton: sortButton,
                    onPlay: tracks.isEmpty
                        ? null
                        : () => _play(tracks, account),
                    onShuffle: tracks.isEmpty
                        ? null
                        : () => _play(tracks, account, shuffle: true),
                  )
                else
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: sortButton,
                  ),
              ],
            ),
          ),
        ),
        if (groups.any((item) => item.collection.album != null))
          DownloadedCollectionShelf(
            title: 'Albums',
            collections: groups
                .where((item) => item.collection.album != null)
                .toList(),
            source: _source,
          ),
        if (groups.any((item) => item.collection.album == null))
          DownloadedCollectionShelf(
            title: 'Playlists',
            collections: groups
                .where((item) => item.collection.album == null)
                .toList(),
            source: _source,
          ),
        if (groups.isNotEmpty && tracks.isNotEmpty)
          const SliverToBoxAdapter(child: HomeSectionHeader(title: 'Songs')),
        if (_songs)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: libraryGutter),
            sliver: SliverList.builder(
              itemCount: tracks.length,
              itemBuilder: (context, index) {
                final track = tracks[index];
                void play() =>
                    _play(tracks, account, index: index, collection: false);
                return _LibrarySongRow(
                  key: ValueKey(libraryTrackIdentity(track)),
                  track: track,
                  onTap: play,
                  onMore: () =>
                      _showActions(track, account: account, onPlay: play),
                  showDivider: index < tracks.length - 1,
                );
              },
            ),
          )
        else
          _LibraryAlbumGrid(albums: albums, account: account),
        if (noMatches)
          SliverToBoxAdapter(
            child: HomeStatus(
              message:
                  'No matching ${_downloads ? 'downloads' : widget.category.label.toLowerCase()} in '
                  '${driveError || feed?.hasError == true || page?.nextPage != null ? 'loaded music' : _source.label}.',
              minimumActionSize: const Size.square(48),
              action: 'Clear search',
              onPressed: _clearSearch,
            ),
          ),
        if (driveLoading)
          SliverToBoxAdapter(
            child: LibraryLoading(
              source: _localSongs ? _source : HomeSource.drive,
            ),
          ),
        if (_localSongs &&
            !hasQuery &&
            tracks.isEmpty &&
            groups.isEmpty &&
            !driveLoading &&
            !driveError)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: _downloads
                  ? 'No offline downloads.'
                  : 'No favorite songs.',
            ),
          ),
        if (driveError)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: _localSongs
                  ? 'Could not load ${title.toLowerCase()}.'
                  : 'Could not load Google Drive music.',
              minimumActionSize: const Size.square(48),
              action: 'Retry',
              onPressed: () {
                if (trackFeed?.hasError == true) {
                  ref.invalidate(localTracksProvider);
                }
                if (driveAlbums?.hasError == true) {
                  ref.invalidate(allAlbumsProvider);
                }
                if (downloadedCollections?.hasError == true) {
                  ref.invalidate(downloadedCollectionsProvider);
                }
              },
            ),
          ),
        if (includeDrive && !_localSongs)
          SliverToBoxAdapter(
            child: DriveLibraryStatus(
              minimumActionSize: const Size.square(48),
              showSetup: !driveLoading && !driveError,
              hasItems: driveAlbums?.value?.isNotEmpty == true
                  ? true
                  : trackFeed?.value?.any(HomeSource.drive.includes),
            ),
          ),
        if (!_recent &&
            !hasQuery &&
            driveAlbums?.value?.isEmpty == true &&
            _source == HomeSource.drive &&
            !driveError)
          const SliverToBoxAdapter(
            child: HomeStatus(message: 'No albums found in Google Drive.'),
          ),
        if (_recent &&
            albums.isEmpty &&
            !hasQuery &&
            !driveLoading &&
            !driveError)
          SliverToBoxAdapter(
            child: HomeStatus(
              message: _source == HomeSource.youtube
                  ? 'YouTube Music does not provide album save dates.'
                  : 'No recently added albums.',
            ),
          ),
        if (includeYouTube) ...[
          if (page?.nextPage != null &&
              (hasQuery || sort != LibrarySort.libraryOrder))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  libraryGutter,
                  10,
                  libraryGutter,
                  0,
                ),
                child: Text(
                  hasQuery
                      ? 'Searching loaded YouTube Music results.'
                      : 'Sorting loaded YouTube Music results.',
                  style: TextStyle(
                    fontSize: 13,
                    color: homeSecondaryColor(context),
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: LibraryAccountStatus(
              account: account,
              category: widget.category,
              feed: feed,
              hasSavedCollections: savedAlbums?.isNotEmpty == true,
            ),
          ),
        ],
      ],
    );
  }
}

class _SongControls extends StatelessWidget {
  const _SongControls({required this.sortButton, this.onPlay, this.onShuffle});

  final Widget sortButton;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        const gap = 10.0;
        // Reserve room for the longest sort label on compact layouts.
        final wrap = constraints.maxWidth < scaler.scale(15) * 16 + 86;
        final play = _CollectionAction(
          icon: CupertinoIcons.play_fill,
          label: 'Play',
          onTap: onPlay,
          expand: !wrap,
        );
        final shuffle = _CollectionAction(
          icon: CupertinoIcons.shuffle,
          label: 'Shuffle',
          onTap: onShuffle,
          expand: !wrap,
        );
        if (wrap) {
          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: gap,
            runSpacing: 4,
            children: [play, shuffle, sortButton],
          );
        }
        return Row(
          spacing: gap,
          children: [
            Expanded(child: play),
            Expanded(child: shuffle),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.34,
              ),
              child: sortButton,
            ),
          ],
        );
      },
    );
  }
}

class _CollectionAction extends StatelessWidget {
  const _CollectionAction({
    required this.icon,
    required this.label,
    required this.expand,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool expand;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = homeActionColor(context);
    final foreground = onTap == null
        ? homeSecondaryColor(context)
        : CupertinoColors.label.resolveFrom(context);
    return CupertinoButton(
      minimumSize: const Size.square(48),
      padding: const EdgeInsets.symmetric(vertical: 4),
      onPressed: onTap,
      child: Container(
        width: expand ? double.infinity : null,
        decoration: librarySurface(
          context,
          radius: AppRadii.small,
          color: accent.withValues(alpha: 0.12),
          border: accent.withValues(alpha: 0.24),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: onTap == null ? foreground : accent),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 15, color: foreground),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LibrarySongRow extends ConsumerWidget {
  const _LibrarySongRow({
    super.key,
    required this.track,
    required this.onTap,
    required this.onMore,
    required this.showDivider,
  });

  final Track track;
  final VoidCallback onTap;
  final VoidCallback onMore;
  final bool showDivider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = TrackSelectionScope.rowOf(context, track);
    final selecting = selection?.active == true;
    final identity = libraryTrackIdentity(track);
    final playing = ref.watch(
      playerStateProvider.select((state) {
        final current = state.value?.currentTrack;
        if (current == null || libraryTrackIdentity(current) != identity) {
          return null;
        }
        return state.value!.isPlaying;
      }),
    );
    final active = playing != null;
    final accent = homeActionColor(context);
    final textColor = active
        ? accent
        : CupertinoColors.label.resolveFrom(context);
    final secondary = homeSecondaryColor(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onLongPress: selection?.toggle ?? onMore,
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  minimumSize: const Size.square(48),
                  onPressed: selection?.tapOr(onTap) ?? onTap,
                  child: Semantics(
                    selected: selecting ? selection!.selected : null,
                    value: active ? (playing ? 'Playing' : 'Paused') : null,
                    child: Row(
                      children: [
                        ExcludeSemantics(
                          child: AlbumArtwork(
                            artworkPath: track.artworkPath,
                            artworkUrl: track.artworkUrl,
                            title: track.title,
                            artist: track.artistName,
                            size: 60,
                            borderRadius: AppRadii.small - 2,
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (active) ...[
                                    ExcludeSemantics(
                                      child: Icon(
                                        CupertinoIcons.chart_bar_alt_fill,
                                        size: 15,
                                        color: accent,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                  ],
                                  Flexible(
                                    child: TrackTitle(
                                      track: track,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              _SongByline(track: track),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (selecting)
              SizedBox(width: 48, child: selection!.indicator)
            else
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size.square(48),
                onPressed: onMore,
                child: Semantics(
                  label: 'More actions for ${track.title}',
                  excludeSemantics: true,
                  child: Icon(
                    CupertinoIcons.ellipsis,
                    size: 20,
                    color: secondary,
                  ),
                ),
              ),
          ],
        ),
        if (showDivider)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 75),
            child: SizedBox(
              width: double.infinity,
              height: 0.5,
              child: ColoredBox(color: libraryBorderColor(context)),
            ),
          ),
      ],
    );
  }
}

class _SongByline extends StatelessWidget {
  const _SongByline({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final artist = track.artistName ?? 'Unknown Artist';
    final source = libraryTrackSource(track).label;
    final label = '$artist · $source';
    final style = DefaultTextStyle.of(context).style
        .copyWith(fontSize: 13, color: homeSecondaryColor(context));
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = TextPainter.computeWidth(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 1,
        );
        if (width <= constraints.maxWidth) return Text(label, style: style);

        return Semantics(
          label: label,
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                artist,
                style: style,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                source,
                style: style,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LibraryAlbumGrid extends ConsumerWidget {
  const _LibraryAlbumGrid({required this.albums, required this.account});

  final List<LibraryAlbum> albums;
  final YouTubeMusicAccount? account;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: libraryGutter),
    sliver: SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final minimum = scale > 1.35 ? 160 * scale / 1.35 : 160.0;
        final columns = math.max(
          width >= 302 && scale <= 1.35 ? 2 : 1,
          ((width + libraryGridGap) / (minimum + libraryGridGap)).floor(),
        );
        final tile = (width - (columns - 1) * libraryGridGap) / columns;
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: libraryGridGap,
            mainAxisSpacing: AppSpacing.xs,
            mainAxisExtent: tile + LibraryAlbumCard.labelsHeight(context),
          ),
          itemCount: albums.length,
          itemBuilder: (context, index) {
            final album = albums[index];
            return LibraryAlbumCard(
              key: ValueKey(album.identity),
              album: album,
              width: tile,
              onTap: () =>
                  openLibraryAlbum(context, ref, album, account: account),
            );
          },
        );
      },
    ),
  );
}
