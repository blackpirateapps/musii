import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/error/failures.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../playlists/domain/entities/playlist.dart';
import '../../../playlists/presentation/pages/playlist_detail_page.dart';
import '../../domain/entities/music_entities.dart';
import '../widgets/artist_collection_grid.dart';
import '../widgets/artist_detail_view.dart';
import '../widgets/empty_state.dart';
import '../widgets/home_sections.dart';
import '../widgets/playlist_card.dart';
import '../widgets/track_overflow_sheet.dart';
import 'album_detail_page.dart';

final artistPlaylistsProvider = StreamProvider.autoDispose
    .family<List<Playlist>, String>((ref, artistId) {
      return ref
          .watch(playlistRepositoryProvider)
          .watchPlaylists(artistId: artistId);
    });

class ArtistDetailPage extends ConsumerWidget {
  const ArtistDetailPage({super.key, required this.artistId});

  final String artistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(artistDetailProvider(artistId))
      .when(
        loading: () => const _ArtistStatusPage(
          child: Center(child: CupertinoActivityIndicator(radius: 14)),
        ),
        error: (error, _) => _ArtistStatusPage(
          child: EmptyState(
            icon: CupertinoIcons.exclamationmark_triangle,
            title: 'Error loading artist',
            subtitle: error.toString(),
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(artistDetailProvider(artistId)),
          ),
        ),
        data: (data) => data == null
            ? const _ArtistStatusPage(
                child: EmptyState(
                  icon: CupertinoIcons.person,
                  title: 'Artist Not Found',
                ),
              )
            : _LocalArtistDetail(key: ValueKey(artistId), data: data),
      );
}

class _ArtistStatusPage extends StatelessWidget {
  const _ArtistStatusPage({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    navigationBar: const CupertinoNavigationBar(previousPageTitle: 'Artists'),
    child: SafeArea(child: child),
  );
}

class _LocalArtistDetail extends ConsumerStatefulWidget {
  const _LocalArtistDetail({super.key, required this.data});

  final ArtistWithAlbums data;

  @override
  ConsumerState<_LocalArtistDetail> createState() => _LocalArtistDetailState();
}

class _LocalArtistDetailState extends ConsumerState<_LocalArtistDetail> {
  @override
  void initState() {
    super.initState();
    final artist = widget.data.artist;
    if (artist.artworkPath?.contains('artist_') ?? false) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(artistArtworkDownloaderProvider).downloadArtistArtwork(artist),
      );
    });
  }

  Future<void> _play(
    BuildContext origin,
    List<Track> tracks,
    int index, {
    bool shuffle = false,
    bool collection = false,
  }) async {
    try {
      final playback = ref.read(playbackRepositoryProvider);
      if (shuffle ||
          (collection && ref.read(jamControllerProvider)?.joined == true)) {
        await playback.playCollection(
          tracks,
          startIndex: index,
          shuffle: shuffle,
        );
      } else {
        await playback.playTrack(
          tracks[index],
          queue: tracks,
          queueIndex: index,
        );
      }
    } catch (error) {
      if (origin.mounted) {
        await showArtistError(
          origin,
          error is AppFailure
              ? error.message
              : 'Could not play songs by this artist.',
        );
      }
    }
  }

  ArtistTrackSliver _songs(
    BuildContext origin,
    List<Track> tracks, {
    int? limit,
  }) => ArtistTrackSliver(
    tracks: tracks,
    limit: limit,
    onPlay: (index) => _play(origin, tracks, index),
    onMore: (context, index) => showTrackActionSheet(
      context: context,
      track: tracks[index],
      ref: ref,
      onPlay: () => _play(origin, tracks, index),
    ),
  );

  void _showAllSongs(String name, List<Track> tracks) =>
      Navigator.of(context).push(
        CupertinoPageRoute<void>(
          builder: (context) =>
              ArtistSongsPage(name: name, songs: _songs(context, tracks)),
        ),
      );

  List<Widget> _albums(
    String title,
    List<Album> albums, {
    bool showArtist = false,
  }) => [
    SliverToBoxAdapter(child: HomeSectionHeader(title: title)),
    ArtistCollectionGrid(
      itemCount: albums.length,
      itemBuilder: (context, index) {
        final album = albums[index];
        return ArtistCollectionCard(
          title: album.title,
          subtitle: showArtist ? album.artistName : null,
          artworkPath: album.artworkPath,
          onTap: () => Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) => AlbumDetailPage(albumId: album.id),
            ),
          ),
        );
      },
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final artist = data.artist;
    final tracks = data.topTracks;
    final albums = data.albums;
    final songCount = tracks.length;
    final albumCount = albums.length;
    return ArtistDetailView(
      name: artist.name,
      artworkPath: artist.artworkPath,
      summary:
          "$songCount ${songCount == 1 ? 'song' : 'songs'} · "
          "$albumCount ${albumCount == 1 ? 'album' : 'albums'}",
      onPlay: tracks.isEmpty
          ? null
          : () => _play(context, tracks, 0, collection: true),
      onShuffle: tracks.isEmpty
          ? null
          : () => _play(context, tracks, 0, shuffle: true),
      slivers: [
        if (tracks.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: HomeSectionHeader(
              title: 'Top Songs',
              minimumActionSize: const Size.square(44),
              onSeeAll: tracks.length > artistSongPreviewCount
                  ? () => _showAllSongs(artist.name, tracks)
                  : null,
            ),
          ),
          _songs(context, tracks, limit: artistSongPreviewCount),
        ],
        if (albums.isNotEmpty) ..._albums('Albums', albums),
        if (data.appearances.isNotEmpty)
          ..._albums('Appears On', data.appearances, showArtist: true),
        if (tracks.isNotEmpty) _ArtistPlaylists(artistId: artist.id),
      ],
    );
  }
}

class _ArtistPlaylists extends ConsumerWidget {
  const _ArtistPlaylists({required this.artistId});
  final String artistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(artistPlaylistsProvider(artistId))
      .when(
        loading: () => const SliverToBoxAdapter(),
        error: (_, _) => SliverToBoxAdapter(
          child: HomeStatus(
            message: 'Could not load playlists',
            action: 'Retry',
            onPressed: () => ref.invalidate(artistPlaylistsProvider(artistId)),
          ),
        ),
        data: (playlists) => SliverMainAxisGroup(
          slivers: [
            if (playlists.isNotEmpty) ...[
              const SliverToBoxAdapter(
                child: HomeSectionHeader(title: 'Playlists'),
              ),
              ArtistCollectionGrid(
                itemCount: playlists.length,
                itemBuilder: (context, index) {
                  final playlist = playlists[index];
                  return PlaylistCard(
                    playlist: playlist,
                    artworkAspectRatio: artistCollectionAspectRatio,
                    onTap: () => Navigator.of(context).push(
                      CupertinoPageRoute<void>(
                        builder: (_) =>
                            PlaylistDetailPage(playlistId: playlist.id),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      );
}
