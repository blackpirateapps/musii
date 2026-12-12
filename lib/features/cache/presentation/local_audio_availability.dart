import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';

enum LocalAudioAvailability { cached, downloaded }

final localAudioAvailabilityProvider =
    StreamProvider.autoDispose<Map<String, LocalAudioAvailability>>((ref) {
      final db = ref.watch(appDatabaseProvider);
      final tracks = db.tracks;
      final query = db.selectOnly(tracks)
        ..addColumns([tracks.id, tracks.isPinnedOffline])
        ..where(tracks.isCached.equals(true));
      return query.watch().map(
        (rows) => {
          for (final row in rows)
            row.read(tracks.id)!: row.read(tracks.isPinnedOffline) == true
                ? LocalAudioAvailability.downloaded
                : LocalAudioAvailability.cached,
        },
      );
    }, retry: (_, _) => null);
