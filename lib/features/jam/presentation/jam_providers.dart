import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/storage/secure_credential_store.dart';
import '../../musii_profile/presentation/musii_profile_providers.dart';
import '../data/jam_controller.dart';
import '../data/jam_transport.dart';
import '../domain/jam_protocol.dart';

final jamControllerProvider = Provider<JamController?>((ref) {
  final url = jamBaseUrl;
  if (url == null) return null;
  final controller = JamController(
    transport: JamTransport(url),
    account: ref.watch(musiiAccountProvider),
    storage: ref.watch(secureCredentialStoreProvider),
    audio: ref.watch(musiiAudioHandlerProvider),
    catalog: ref.watch(youtubeMusicRepositoryProvider),
  );
  final connectivity = ref
      .read(connectivityServiceProvider)
      .onConnectivityChanged
      .listen(
        (_) => controller.onNetworkOrVisibilityChange(),
        onError: (Object _) {},
      );
  ref.onDispose(() {
    unawaited(connectivity.cancel());
    controller.dispose();
  });
  return controller;
});

final jamChatPreviewEnabledProvider = StreamProvider.autoDispose<bool>((ref) {
  return ref.watch(settingsRepositoryProvider).watchJamChatPreviewEnabled();
});

typedef _JamControls = ({
  bool joined,
  bool transport,
  bool suspended,
  bool playbackModes,
  bool localRetry,
});

final jamControlsProvider = StreamProvider<_JamControls>((ref) {
  final controller = ref.watch(jamControllerProvider);
  if (controller == null) return const Stream.empty();
  final updates = StreamController<_JamControls>();
  void refresh() => updates.add((
    joined: controller.joined,
    transport: controller.controlsPlayback,
    suspended: controller.locallySuspended,
    playbackModes: controller.canChangePlaybackModes,
    localRetry: controller.canRetryLocalPlayback,
  ));
  controller.addListener(refresh);
  refresh();
  ref.onDispose(() {
    controller.removeListener(refresh);
    unawaited(updates.close());
  });
  return updates.stream.distinct();
});

typedef _PlaybackFeedback = ({
  JamPlaybackFeedback? catalog,
  JamPlaybackFeedback? transport,
  bool nextPending,
  bool playPending,
  bool canPlay,
  bool canAdvance,
  List<String>? skippedCollectionSongs,
});

final jamPlaybackFeedbackProvider = StreamProvider<_PlaybackFeedback>((ref) {
  final controller = ref.watch(jamControllerProvider);
  if (controller == null) return const Stream.empty();
  final updates = StreamController<_PlaybackFeedback>();
  void refresh() => updates.add((
    catalog: controller.catalogFeedback,
    transport: controller.transportFeedback,
    nextPending: controller.playbackPending(JamAction.next),
    playPending: controller.playbackPending(JamAction.play),
    canPlay: controller.snapshot?.canPlay == true,
    canAdvance: controller.snapshot?.canAdvance == true,
    skippedCollectionSongs: controller.skippedCollectionSongs,
  ));
  controller.addListener(refresh);
  refresh();
  ref.onDispose(() {
    controller.removeListener(refresh);
    unawaited(updates.close());
  });
  return updates.stream.distinct();
});
