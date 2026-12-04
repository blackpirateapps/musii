import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../app/bootstrap/providers.dart';
import '../../../core/storage/secure_credential_store.dart';
import '../data/listenbrainz_api.dart';
import '../data/listenbrainz_playback_coordinator.dart';
import '../data/listenbrainz_repository.dart';

final listenBrainzApiProvider = Provider<ListenBrainzApi>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return ListenBrainzApi(client);
});

final listenBrainzRepositoryProvider = Provider<ListenBrainzRepository>((ref) {
  final repository = ListenBrainzRepository(
    database: ref.watch(appDatabaseProvider),
    credentials: ref.watch(secureCredentialStoreProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    api: ref.watch(listenBrainzApiProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final listenBrainzAccountProvider = StreamProvider<ListenBrainzAccount?>((ref) {
  return ref.watch(listenBrainzRepositoryProvider).watchAccount();
}, retry: (_, _) => null);

final listenBrainzPlaybackCoordinatorProvider =
    Provider<ListenBrainzPlaybackCoordinator>((ref) {
      return ListenBrainzPlaybackCoordinator(
        ref.watch(listenBrainzRepositoryProvider),
      );
    });

final listenBrainzStatsProvider = FutureProvider.autoDispose
    .family<ListenBrainzStats?, ListenBrainzQuery>((ref, query) {
      return ref.watch(listenBrainzApiProvider).getStats(query);
    }, retry: (_, _) => null);
