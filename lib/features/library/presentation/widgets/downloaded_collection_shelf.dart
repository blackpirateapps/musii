import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../cache/presentation/collection_downloads.dart';
import '../../domain/entities/music_entities.dart';
import '../providers/home_feed_provider.dart';
import 'album_detail_view.dart';
import 'empty_state.dart';
import 'home_artwork_card.dart';
import 'home_sections.dart';
import 'song_row.dart';
import 'track_overflow_sheet.dart';
import 'track_selection.dart';

class DownloadedCollectionShelf extends StatelessWidget {
  const DownloadedCollectionShelf({
    super.key,
    required this.title,
    required this.collections,
    required this.source,
  });

  final String title;
  final List<DownloadedCollection> collections;
  final HomeSource source;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Column(
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: HomeSectionHeader(title: title),
          ),
          HomeArtworkShelf(
            itemCount: collections.length,
            itemBuilder: (context, index, width) {
              final item = collections[index];
              final collection = item.collection;
              return HomeArtworkCard(
                key: ValueKey(collection.id),
                title: collection.title,
                subtitle: collection.album?.artist,
                artworkPath: collection.artworkPath,
                artworkUrl: collection.artworkUrl,
                width: width,
                onTap: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => _DownloadedCollectionPage(
                      id: collection.id,
                      source: source,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DownloadedCollectionPage extends ConsumerWidget {
  const _DownloadedCollectionPage({required this.id, required this.source});

  final String id;
  final HomeSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(downloadedCollectionsProvider);
    final library = ref.watch(allTracksProvider(null));
    final record = records.value
        ?.where((item) => item.collection.id == id)
        .firstOrNull;
    final offline = {
      for (final track in library.value ?? const <Track>[])
        if (track.isCached && track.isPinnedOffline && source.includes(track))
          track.id: track,
    };
    final tracks = [
      for (final id in record?.trackIds ?? const <String>[]) ?offline[id],
    ];
    if (record?.collection.album case final album? when tracks.isNotEmpty) {
      return AlbumDetailView(album: album, tracks: tracks);
    }

    final title = record?.collection.title ?? 'Downloads';
    final loading = records.isLoading || library.isLoading;
    final playback = ref.read(playbackRepositoryProvider);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(title)),
      child: SafeArea(
        child: loading && tracks.isEmpty
            ? const Center(child: CupertinoActivityIndicator())
            : tracks.isEmpty
            ? const EmptyState(
                icon: CupertinoIcons.arrow_down_circle,
                title: 'No downloaded songs',
              )
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: CupertinoButton(
                      onPressed: () => playback.playCollection(
                        tracks,
                        startIndex: 0,
                        shuffle: false,
                      ),
                      child: const Text('Play'),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return SongRow(
                        track: track,
                        compact: true,
                        trackNumber: index + 1,
                        onTap: () => playback.playTrack(
                          track,
                          queue: tracks,
                          queueIndex: index,
                        ),
                        onMore: () => showTrackActionSheet(
                          context: context,
                          track: track,
                          ref: ref,
                          trackContext: TrackActionContext.playlist,
                        ),
                      );
                    },
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 120)),
                ],
              ).withTrackSelection(scopeId: id),
      ),
    );
  }
}
