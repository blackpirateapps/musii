import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../playback/presentation/widgets/mini_player.dart';
import '../../../recently_played/domain/recent_playback.dart';
import '../../domain/entities/music_entities.dart';
import '../providers/home_feed_provider.dart';
import '../widgets/home_sections.dart';
import '../widgets/song_row.dart';
import '../widgets/track_overflow_sheet.dart';
import '../widgets/track_selection.dart';

class HomeTrackListPage extends ConsumerWidget {
  const HomeTrackListPage.history({super.key, required this.source})
    : title = 'Recently Played',
      libraryTracks = null;

  const HomeTrackListPage.library({
    super.key,
    required this.title,
    required this.libraryTracks,
    required this.source,
  });

  final String title;
  final HomeSource source;
  final StreamProvider<List<Track>>? libraryTracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = libraryTracks;
    final hasTrack = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack != null),
    );
    final AsyncValue<Object?> state;
    final List<Track>? tracks;
    if (provider == null) {
      state = ref.watch(playbackHistoryProvider);
      final history = ref.watch(homeHistoryProvider(source));
      tracks = history == null ? null : historyTracks(history);
    } else {
      final library = ref.watch(provider);
      state = library;
      tracks = library.value?.where(source.includes).toList();
    }
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(title),
        previousPageTitle: 'Home',
      ),
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            if (state.isLoading && !state.hasValue)
              const SliverToBoxAdapter(
                child: HomeStatus(message: 'Loading songs…', loading: true),
              ),
            if (state.hasError)
              SliverToBoxAdapter(
                child: HomeStatus(
                  message: 'Could not load songs',
                  action: 'Retry',
                  onPressed: () {
                    if (provider == null) {
                      ref.invalidate(playbackHistoryProvider);
                    } else {
                      ref.invalidate(provider);
                    }
                  },
                ),
              ),
            if (tracks case final items?)
              if (items.isEmpty)
                SliverToBoxAdapter(
                  child: HomeStatus(
                    message: provider == null
                        ? 'No listening history yet'
                        : 'No songs',
                  ),
                )
              else
                HomeTrackSliver(
                  tracks: items,
                  showSource: source == HomeSource.all,
                ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: MiniPlayer.bottomClearance(context, hasTrack: hasTrack),
              ),
            ),
          ],
        ).withTrackSelection(),
      ),
    );
  }
}

List<Track> historyTracks(List<RecentPlayback> entries) =>
    entries.map((entry) => entry.track).toList();

void playHomeTrack(WidgetRef ref, List<Track> queue, int index) {
  // Home's history and Drive shelves already contain persisted tracks.
  ref
      .read(playbackRepositoryProvider)
      .playTrack(queue[index], queue: queue, queueIndex: index);
}

class HomeTrackSliver extends ConsumerWidget {
  const HomeTrackSliver({
    super.key,
    required this.tracks,
    this.showSource = false,
    this.previewLimit,
  });

  final List<Track> tracks;
  final bool showSource;
  final int? previewLimit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentId = ref.watch(
      playerStateProvider.select((state) => state.value?.currentTrack?.id),
    );
    return SliverList.builder(
      itemCount: tracks.length.clamp(0, previewLimit ?? tracks.length),
      itemBuilder: (context, index) {
        final track = tracks[index];
        return SongRow(
          key: ValueKey(track.id),
          track: track,
          compact: true,
          subtitle: showSource ? HomeSource.labelFor(track) : null,
          isPlaying: track.id == currentId,
          onTap: () => playHomeTrack(ref, tracks, index),
          onMore: () =>
              showTrackActionSheet(context: context, track: track, ref: ref),
        );
      },
    );
  }
}
