import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../cache/presentation/collection_download_button.dart';
import '../../../cache/presentation/collection_downloads.dart';
import '../../../favorites/domain/album_favorite.dart';
import '../widgets/album_detail_view.dart';
import '../widgets/empty_state.dart';
import 'artist_detail_page.dart';

class AlbumDetailPage extends ConsumerWidget {
  const AlbumDetailPage({super.key, required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(albumDetailProvider(albumId));
    final data = detail.value;
    if (data == null) {
      return CupertinoPageScaffold(
        navigationBar: const CupertinoNavigationBar(
          previousPageTitle: 'Albums',
        ),
        child: Center(
          child: detail.isLoading
              ? const CupertinoActivityIndicator()
              : detail.hasError
              ? EmptyState(
                  icon: CupertinoIcons.exclamationmark_circle,
                  title: 'Could not load this album',
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(albumDetailProvider(albumId)),
                )
              : const EmptyState(
                  icon: CupertinoIcons.music_albums,
                  title: 'Album not found',
                ),
        ),
      );
    }

    final album = data.album;
    final artistId = album.artistId;
    final release = (
      identity: (source: AlbumSource.drive, id: album.id),
      browseId: album.id,
      title: album.title,
      artist: album.artistName,
      year: album.year,
      artworkPath: album.artworkPath,
      artworkUrl: null,
    );
    return AlbumDetailView(
      album: release,
      tracks: data.tracks,
      downloadAction: data.tracks.isEmpty
          ? null
          : CollectionDownloadButton(
              collection: DownloadCollection.album(release),
              compact: true,
              visibleTracks: data.tracks,
              loadTracks: () async => data.tracks,
            ),
      onArtist: artistId == null
          ? null
          : () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => ArtistDetailPage(artistId: artistId),
              ),
            ),
    );
  }
}
