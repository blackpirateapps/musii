import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../recently_played/domain/recent_playback.dart';
import '../../domain/entities/music_entities.dart';

enum HomeSource {
  all('All Music'),
  drive('Google Drive'),
  youtube('YouTube Music');

  const HomeSource(this.label);
  final String label;

  bool includes(Track track) => switch (this) {
    HomeSource.all => track.driveFileId != null || track.youtubeVideoId != null,
    HomeSource.drive => track.driveFileId != null,
    HomeSource.youtube => track.youtubeVideoId != null,
  };

  static String labelFor(Track track) =>
      track.youtubeVideoId != null ? youtube.label : drive.label;
}

// The repository supplies one row per canonical ID, ordered by played_at
// and the history row ID. Filtering preserves this order for Home and See All.
final homeHistoryProvider = Provider.autoDispose
    .family<List<RecentPlayback>?, HomeSource>(
      (ref, source) => ref
          .watch(playbackHistoryProvider)
          .value
          ?.where((entry) => source.includes(entry.track))
          .toList(),
    );

final continueListeningProvider = Provider.autoDispose
    .family<RecentPlayback?, HomeSource>((ref, source) {
      final active = ref.watch(currentTrackDetailsProvider).track;
      final isLoaded = ref.watch(
        playerStateProvider.select((state) => state.value?.canSeek ?? false),
      );
      final driveConnected = ref.watch(
        currentUserProvider.select((state) => state.value != null),
      );
      bool canPlay(Track track) =>
          source.includes(track) &&
          (track.youtubeVideoId != null || driveConnected || track.isCached);

      if (active != null &&
          source.includes(active) &&
          (isLoaded || canPlay(active))) {
        return (track: active, resumePosition: null);
      }
      final history = ref.watch(homeHistoryProvider(source)) ?? [];
      for (final entry in history) {
        if (canPlay(entry.track)) return entry;
      }
      return null;
    });
