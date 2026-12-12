import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../library/domain/entities/music_entities.dart';
import 'collection_downloads.dart';

class CollectionDownloadButton extends ConsumerWidget {
  const CollectionDownloadButton({
    super.key,
    required this.collection,
    required this.loadTracks,
    required this.visibleTracks,
    this.compact = false,
  });

  final DownloadCollection collection;
  final Future<List<Track>> Function() loadTracks;
  final List<Track> visibleTracks;
  final bool compact;

  Future<void> _download(BuildContext context, WidgetRef ref) async {
    String? message;
    try {
      final result = await ref
          .read(collectionDownloadsProvider.notifier)
          .download(collection, loadTracks);
      if (result != null && result.failed > 0) {
        final noun = result.total == 1 ? 'song' : 'songs';
        message =
            'Could not download ${result.failed} of ${result.total} '
            '$noun. Tap Download to retry.';
      }
    } catch (error) {
      message = error is AppFailure
          ? error.message
          : 'Could not download this collection. Try again.';
    }
    if (message == null || !context.mounted) return;
    await showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Download Incomplete'),
        content: Text(message!),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = collection.id;
    final progress = ref.watch(
      collectionDownloadsProvider.select((downloads) => downloads[id]),
    );
    final downloaded = ref.watch(isCollectionDownloadedProvider(id));
    final done =
        downloaded &&
        ref.watch(
          downloadedCollectionsProvider.select((records) {
            final members = records.value
                ?.where((record) => record.collection.id == id)
                .firstOrNull
                ?.trackIds
                .toSet();
            return visibleTracks.every(
              (track) => members?.contains(track.id) == true,
            );
          }),
        );
    final enabled = progress == null && !done;
    final label = switch (progress) {
      (attempted: final attempted, total: final int total) =>
        'Downloading $attempted of $total',
      _ when progress != null => 'Preparing Download',
      _ when done => 'Downloaded',
      _ => 'Download',
    };
    final icon = progress != null
        ? const CupertinoActivityIndicator()
        : Icon(
            done
                ? CupertinoIcons.check_mark_circled_solid
                : CupertinoIcons.arrow_down_circle,
            color: done
                ? CupertinoColors.activeGreen.resolveFrom(context)
                : null,
            size: 22,
          );
    final kind = collection.album == null ? 'playlist' : 'album';
    return CupertinoButton(
      padding: compact ? EdgeInsets.zero : null,
      minimumSize: const Size.square(44),
      onPressed: enabled ? () => _download(context, ref) : null,
      child: Semantics(
        label: enabled ? 'Download $kind' : label,
        excludeSemantics: true,
        child: compact
            ? icon
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const SizedBox(width: 6),
                  Flexible(child: Text(label)),
                ],
              ),
      ),
    );
  }
}
