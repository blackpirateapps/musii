import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../jam/presentation/jam_providers.dart';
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

final homeSourceProvider = NotifierProvider<HomeSourceNotifier, HomeSource>(
  HomeSourceNotifier.new,
);

class HomeSourceNotifier extends Notifier<HomeSource> {
  bool _restoring = true;
  Future<void> _pendingWrite = Future.value();

  @override
  HomeSource build() {
    unawaited(_restore());
    return HomeSource.all;
  }

  Future<void> _restore() async {
    try {
      final name = await ref.read(settingsRepositoryProvider).getHomeSource();
      if (!ref.mounted || !_restoring) return;
      for (final source in HomeSource.values) {
        if (source.name == name) state = source;
      }
    } catch (_) {
      // The default remains usable while storage is unavailable.
    } finally {
      _restoring = false;
    }
  }

  void select(HomeSource source) {
    final changed = source != state;
    if (!changed && !_restoring) return;
    _restoring = false;
    if (changed) state = source;
    final settings = ref.read(settingsRepositoryProvider);
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        await settings.setHomeSource(source.name);
      } catch (_) {
        // The selection still applies to this app session.
      }
    });
  }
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
      if (ref.watch(jamControlsProvider).value?.joined == true) return null;
      final history = ref.watch(homeHistoryProvider(source)) ?? [];
      for (final entry in history) {
        if (canPlay(entry.track)) return entry;
      }
      return null;
    });
