import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../youtube_music/domain/youtube_music_account.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../domain/entities/music_entities.dart';
import '../providers/home_feed_provider.dart';
import '../providers/library_feed_provider.dart';
import '../widgets/drive_library_status.dart';
import '../widgets/home_sections.dart';
import '../widgets/home_surfaces.dart';
import '../widgets/library_surfaces.dart';
import '../widgets/library_list_controls.dart';
import 'library_collection_page.dart';

String _libraryCategoryLocation(
  String category,
  HomeSource source, {
  LibraryAlbumView view = LibraryAlbumView.collection,
}) => Uri(
  path: '/library/$category',
  queryParameters: {
    'source': source.name,
    if (view != LibraryAlbumView.collection) 'view': view.name,
  },
).toString();

class LibraryLandingPage extends ConsumerStatefulWidget {
  const LibraryLandingPage({super.key});

  @override
  ConsumerState<LibraryLandingPage> createState() => _LibraryLandingPageState();
}

class _LibraryLandingPageState extends ConsumerState<LibraryLandingPage> {
  static const _shelfLimit = 8;
  final _scroll = ScrollController();
  HomeSource _source = HomeSource.all;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(HomeSource source) {
    if (source == _source) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _source = source);
  }

  @override
  Widget build(BuildContext context) {
    final includeDrive = _source != HomeSource.youtube;
    final includeYouTube = _source != HomeSource.drive;
    final driveAlbums = includeDrive ? ref.watch(allAlbumsProvider) : null;
    final driveTracks = includeDrive
        ? ref.watch(allTracksProvider(null))
        : null;
    final account = includeYouTube
        ? ref.watch(activeYouTubeMusicAccountProvider)
        : null;
    final remote = account == null
        ? null
        : ref.watch(
            libraryAccountFeedProvider((account, YouTubeMusicCategory.albums)),
          );
    final savedPage = remote?.asData?.value;
    final local = includeYouTube
        ? ref
              .watch(
                savedYouTubeCollectionsProvider(YouTubeMusicCategory.albums),
              )
              .value
        : null;
    final saved = [
      for (final collection in mergeSavedYouTubeCollections(
        local ?? [],
        savedPage?.collections ?? [],
      ))
        LibraryAlbum.youtube(collection),
    ];
    final titles = driveAlbums?.value ?? [];
    final dates = driveAlbumAdditionDates(driveTracks?.value ?? []);
    final recent = sortLibraryCollection(
      [
        for (final album in titles)
          if (dates.containsKey(album.id)) LibraryAlbum.drive(album),
      ],
      query: '',
      sort: LibrarySort.recentlyAdded,
      title: (album) => album.title,
      artist: (album) => album.artist,
      identity: (album) => album.identity,
      searchFields: (album) => [album.title, album.artist],
      compareField: (a, b) => compareNewestFirst(dates[a.id], dates[b.id]),
    );

    return LibraryScaffold(
      controller: _scroll,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              libraryGutter,
              17,
              libraryGutter,
              14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(child: LibraryTitle('Library')),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size.square(48),
                      onPressed: () => context.go('/search'),
                      child: Semantics(
                        label: 'Search Music',
                        excludeSemantics: true,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: librarySurface(
                            context,
                            radius: AppRadii.circular,
                          ),
                          child: Icon(
                            CupertinoIcons.search,
                            size: 23,
                            color: CupertinoColors.label.resolveFrom(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LibrarySourceChips(source: _source, onSelect: _select),
                const SizedBox(height: 15),
                _CategoryPanel(
                  onTap: (category) =>
                      context.push(_libraryCategoryLocation(category, _source)),
                ),
              ],
            ),
          ),
        ),
        if (recent.isNotEmpty)
          _AlbumShelf(
            key: ValueKey(('recent', _source)),
            title: 'Recently Added',
            albums: recent.take(_shelfLimit).toList(),
            onSeeAll: recent.length > _shelfLimit
                ? () => context.push(
                    _libraryCategoryLocation(
                      'albums',
                      _source,
                      view: LibraryAlbumView.recent,
                    ),
                  )
                : null,
          ),
        if (saved.isNotEmpty)
          _AlbumShelf(
            key: ValueKey(('saved', account)),
            title: local?.isNotEmpty == true
                ? 'Saved Albums'
                : 'Saved on YouTube Music',
            albums: saved.take(_shelfLimit).toList(),
            account: account,
            onSeeAll: saved.length > _shelfLimit || savedPage?.nextPage != null
                ? () => context.push(
                    _libraryCategoryLocation(
                      'albums',
                      HomeSource.youtube,
                      view: LibraryAlbumView.saved,
                    ),
                  )
                : null,
          ),
        if (includeDrive)
          SliverToBoxAdapter(
            child: _DriveLandingStatus(
              albums: driveAlbums!,
              tracks: driveTracks!,
            ),
          ),
        if (includeYouTube)
          SliverToBoxAdapter(
            child: LibraryAccountStatus(
              account: account,
              category: YouTubeMusicCategory.albums,
              feed: remote,
              landing: saved.isNotEmpty,
            ),
          ),
      ],
    );
  }
}

class _CategoryPanel extends StatelessWidget {
  const _CategoryPanel({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final separator = libraryBorderColor(context);
    final label = CupertinoColors.label.resolveFrom(context);
    const categories = [
      ('Songs', 'songs', CupertinoIcons.music_note_2),
      ('Albums', 'albums', CupertinoIcons.smallcircle_fill_circle),
      ('Artists', 'artists', CupertinoIcons.person),
      ('Playlists', 'playlists', CupertinoIcons.music_note_list),
      ('Favorites', 'favorites', CupertinoIcons.heart),
      ('Downloads', 'downloads', CupertinoIcons.cloud_download),
    ];
    return DecoratedBox(
      decoration: librarySurface(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, (title, path, icon)) in categories.indexed) ...[
              if (index != 0)
                SizedBox(height: 0.75, child: ColoredBox(color: separator)),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 10,
                ),
                minimumSize: const Size.square(48),
                onPressed: () => onTap(path),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        icon,
                        size: 23,
                        color: homeActionColor(context),
                      ),
                    ),
                    Container(
                      width: 0.75,
                      height: 23,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      color: separator,
                    ),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(fontSize: 17, color: label),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(CupertinoIcons.chevron_right, size: 15, color: label),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AlbumShelf extends ConsumerWidget {
  const _AlbumShelf({
    super.key,
    required this.title,
    required this.albums,
    this.onSeeAll,
    this.account,
  });

  final String title;
  final List<LibraryAlbum> albums;
  final VoidCallback? onSeeAll;
  final YouTubeMusicAccount? account;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SliverToBoxAdapter(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionHeader(
          title: title,
          onSeeAll: onSeeAll,
          minimumActionSize: const Size.square(48),
        ),
        const SizedBox(height: AppSpacing.xs),
        LayoutBuilder(
          builder: (context, constraints) {
            final width =
                ((constraints.maxWidth - 2 * libraryGutter - libraryGridGap) /
                        2)
                    .clamp(128.0, 230.0);
            return SizedBox(
              height: width + LibraryAlbumCard.labelsHeight(context),
              child: ListView.separated(
                primary: false,
                padding: const EdgeInsets.symmetric(horizontal: libraryGutter),
                scrollDirection: Axis.horizontal,
                itemCount: albums.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: libraryGridGap),
                itemBuilder: (context, index) {
                  final album = albums[index];
                  return Align(
                    key: ValueKey(album.identity),
                    alignment: AlignmentDirectional.topStart,
                    child: LibraryAlbumCard(
                      album: album,
                      width: width,
                      onTap: () => openLibraryAlbum(
                        context,
                        ref,
                        album,
                        account: account,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    ),
  );
}

class _DriveLandingStatus extends ConsumerWidget {
  const _DriveLandingStatus({required this.albums, required this.tracks});

  final AsyncValue<List<Album>> albums;
  final AsyncValue<List<Track>> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failed = albums.hasError || tracks.hasError;
    final loaded = albums.hasValue && tracks.hasValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failed)
          HomeStatus(
            message: 'Could not load Google Drive music.',
            minimumActionSize: const Size.square(48),
            action: 'Retry',
            onPressed: () {
              if (albums.hasError) ref.invalidate(allAlbumsProvider);
              if (tracks.hasError) ref.invalidate(allTracksProvider(null));
            },
          )
        else if (!loaded)
          const LibraryLoading(source: HomeSource.drive),
        DriveLibraryStatus(
          minimumActionSize: const Size.square(48),
          showSetup: loaded && !failed,
          hasItems: tracks.value?.any(HomeSource.drive.includes),
        ),
      ],
    );
  }
}
