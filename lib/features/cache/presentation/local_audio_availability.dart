import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';

enum LocalAudioAvailability { cached, downloaded }

final localAudioAvailabilityProvider =
    FutureProvider.autoDispose<Map<String, LocalAudioAvailability>>((
      ref,
    ) async {
      final db = ref.watch(appDatabaseProvider);
      final tracks = db.tracks;
      final changes = db
          .tableUpdates(TableUpdateQuery.onTable(tracks))
          .listen((_) => ref.invalidateSelf());
      ref.onDispose(changes.cancel);
      final rows =
          await (db.selectOnly(tracks)
                ..addColumns([tracks.id, tracks.isPinnedOffline])
                ..where(tracks.isCached.equals(true)))
              .get();
      return {
        for (final row in rows)
          row.read(tracks.id)!: row.read(tracks.isPinnedOffline) == true
              ? LocalAudioAvailability.downloaded
              : LocalAudioAvailability.cached,
      };
    }, retry: (_, _) => null);
