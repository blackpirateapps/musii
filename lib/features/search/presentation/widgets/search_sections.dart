import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../library/presentation/pages/album_detail_page.dart';
import '../../../library/presentation/pages/artist_detail_page.dart';
import '../../../library/presentation/widgets/album_artwork.dart';
import '../../../library/presentation/widgets/section_header.dart';
import '../../../library/presentation/widgets/song_row.dart';
import '../../../library/presentation/widgets/track_overflow_sheet.dart';
import '../../../playlists/presentation/pages/playlist_detail_page.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import '../../../youtube_music/presentation/youtube_music_search_provider.dart';
import '../../../youtube_music/presentation/youtube_music_search_sliver.dart';
import '../../data/repositories/search_repository_impl.dart';
import '../../domain/search_relevance.dart';
import '../../../library/presentation/widgets/track_selection.dart';

class SearchSection {
  const SearchSection({
    required this.category,
    required this.count,
    required this.titleAt,
    required this.rows,
    required this.fullResults,
  });

  final YouTubeMusicCategory category;
  final int count;
  final String Function(int) titleAt;
  final Widget Function(List<int>? visibleIndices) rows;
  final Widget Function() fullResults;

  static SearchSection drive(
    YouTubeMusicCategory category,
    SearchResults results,
  ) {
    return switch (category) {
      YouTubeMusicCategory.songs => _driveSection(
        category,
        results.tracks,
        (track) => track.title,
        (indices) => _DriveSongSliver(tracks: results.tracks, indices: indices),
      ),
      YouTubeMusicCategory.albums => _driveSection(
        category,
        results.albums,
        (album) => album.title,
        (indices) => _collectionRows(
          results.albums,
          indices,
          (album) => _DriveCollectionRow(
            title: album.title,
            subtitle: album.artistName,
            artworkPath: album.artworkPath,
            detail: AlbumDetailPage(albumId: album.id),
          ),
        ),
      ),
      YouTubeMusicCategory.artists => _driveSection(
        category,
        results.artists,
        (artist) => artist.name,
        (indices) => _collectionRows(
          results.artists,
          indices,
          (artist) => _DriveCollectionRow(
            title: artist.name,
            artworkPath: artist.artworkPath,
            circularArtwork: true,
            detail: ArtistDetailPage(artistId: artist.id),
          ),
        ),
      ),
      YouTubeMusicCategory.playlists => _driveSection(
        category,
        results.playlists,
        (playlist) => playlist.name,
        (indices) => _collectionRows(
          results.playlists,
          indices,
          (playlist) => _DriveCollectionRow(
            title: playlist.name,
            artworkPath: playlist.artworkPath,
            detail: PlaylistDetailPage(playlistId: playlist.id),
          ),
        ),
      ),
    };
  }

  factory SearchSection.downloaded(String query, List<Track> tracks) {
    final relevance = SearchRelevance(query);
    final matches =
        [
          for (final track in tracks)
            if (track.isPinnedOffline && track.isCached)
              (
                track: track,
                score: [
                  relevance.score(track.title),
                  relevance.score(track.artistName) ~/ 3,
                  relevance.score(track.albumName) ~/ 3,
                  relevance.score(track.genre) ~/ 3,
                ].reduce((a, b) => a > b ? a : b),
              ),
        ]..sort((a, b) {
          final byScore = b.score.compareTo(a.score);
          return byScore != 0
              ? byScore
              : a.track.normalizedTitle.compareTo(b.track.normalizedTitle);
        });
    final songs = [
      for (final match in matches)
        if (match.score > 0) match.track,
    ];
    return SearchSection.drive(
      YouTubeMusicCategory.songs,
      SearchResults(tracks: songs),
    );
  }

  static SearchSection _driveSection<T>(
    YouTubeMusicCategory category,
    List<T> items,
    String Function(T) title,
    Widget Function(List<int>?) rows,
  ) => SearchSection(
    category: category,
    count: items.length,
    titleAt: (index) => title(items[index]),
    rows: rows,
    fullResults: () => rows(null),
  );

  factory SearchSection.youtube(
    YouTubeMusicSearch search,
    YouTubeMusicSearchResults results,
  ) {
    final (_, category) = search;
    final songs = category == YouTubeMusicCategory.songs;
    return SearchSection(
      category: category,
      count: songs ? results.tracks.length : results.collections.length,
      titleAt: (index) => songs
          ? results.tracks[index].title
          : results.collections[index].title,
      rows: (indices) => songs
          ? YouTubeMusicTrackSliver(
              tracks: results.tracks,
              visibleIndices: indices,
              compact: true,
            )
          : YouTubeMusicCollectionSliver(
              collections: results.collections,
              visibleIndices: indices,
            ),
      fullResults: () => YouTubeMusicSearchResultsSliver(search: search),
    );
  }

  void open(BuildContext context, String source) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => CupertinoPageScaffold(
          navigationBar: CupertinoNavigationBar(middle: Text(category.label)),
          child: SafeArea(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(child: SearchSourceHeading(source)),
                fullResults(),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.md),
                ),
              ],
            ).withTrackSelection(),
          ),
        ),
      ),
    );
  }
}

class SearchSourceHeading extends StatelessWidget {
  const SearchSourceHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        0,
      ),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: CupertinoColors.secondaryLabel.resolveFrom(context),
          ),
        ),
      ),
    );
  }
}

List<Widget> buildSearchSections(
  BuildContext context, {
  required String source,
  required String query,
  required List<SearchSection> sections,
  required bool showTopResult,
}) {
  final best = showTopResult ? _bestMatch(query, sections) : null;
  return [
    if (best case (final section, final index)) ...[
      const SliverToBoxAdapter(child: SectionHeader(title: 'Top Result')),
      SliverPadding(
        padding: AppSpacing.horizontalMd,
        sliver: DecoratedSliver(
          decoration: BoxDecoration(
            color: CupertinoColors.tertiarySystemFill.resolveFrom(context),
            borderRadius: AppRadii.smallRadius,
          ),
          sliver: section.rows([index]),
        ),
      ),
    ],
    for (final section in sections) ...[
      SliverToBoxAdapter(
        child: SectionHeader(
          title: section.category.label,
          actionLabel: 'View All',
          onSeeAll: () => section.open(context, source),
        ),
      ),
      section.rows(
        [
          for (var index = 0; index < section.count && index < 4; index++)
            if (section.count == 1 || best != (section, index)) index,
        ].take(3).toList(),
      ),
    ],
  ];
}

(SearchSection, int)? _bestMatch(String query, List<SearchSection> sections) {
  final relevance = SearchRelevance(query);
  (SearchSection, int)? best;
  var bestScore = -1;
  for (final section in sections) {
    if (section.category == YouTubeMusicCategory.playlists) continue;
    for (var i = 0; i < section.count; i++) {
      final score = relevance.score(section.titleAt(i));
      if (score <= bestScore) continue;
      best = (section, i);
      bestScore = score;
    }
  }
  return best;
}

Widget _collectionRows<T>(
  List<T> items,
  List<int>? visibleIndices,
  Widget Function(T) row,
) => SliverList.builder(
  itemCount: visibleIndices?.length ?? items.length,
  itemBuilder: (context, index) => row(items[visibleIndices?[index] ?? index]),
);

class _DriveSongSliver extends ConsumerWidget {
  const _DriveSongSliver({required this.tracks, required this.indices});

  final List<Track> tracks;
  final List<int>? indices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentId = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack?.id),
    );
    return SliverList.builder(
      itemCount: indices?.length ?? tracks.length,
      itemBuilder: (context, rowIndex) {
        final index = indices?[rowIndex] ?? rowIndex;
        final track = tracks[index];
        return SongRow(
          track: track,
          isPlaying: currentId == track.id,
          compact: true,
          artworkSize: 46,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xxs,
          ),
          onTap: () => ref
              .read(playbackRepositoryProvider)
              .playTrack(track, queue: tracks, queueIndex: index),
          onMore: () => showTrackActionSheet(
            context: context,
            track: track,
            ref: ref,
            trackContext: TrackActionContext.search,
          ),
        );
      },
    );
  }
}

class _DriveCollectionRow extends StatelessWidget {
  const _DriveCollectionRow({
    required this.title,
    required this.artworkPath,
    required this.detail,
    this.subtitle,
    this.circularArtwork = false,
  });

  final String title;
  final String? artworkPath;
  final String? subtitle;
  final bool circularArtwork;
  final Widget detail;

  @override
  Widget build(BuildContext context) => CupertinoListTile(
    leadingSize: 52,
    leading: AlbumArtwork(
      artworkPath: artworkPath,
      title: title,
      size: 52,
      borderRadius: circularArtwork ? 26 : 8,
    ),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing: const CupertinoListTileChevron(),
    onTap: () =>
        Navigator.of(context)
            .push(CupertinoPageRoute<void>(builder: (_) => detail)),
  );
}
