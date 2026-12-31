import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/error/failures.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../library/domain/entities/music_entities.dart';
import '../../../library/presentation/widgets/track_selection.dart';

class CollectionQueueButton extends ConsumerStatefulWidget {
  const CollectionQueueButton({
    super.key,
    required this.tracks,
    this.loadTracks,
  });

  final List<Track> tracks;
  final Future<List<Track>> Function()? loadTracks;

  @override
  ConsumerState<CollectionQueueButton> createState() =>
      _CollectionQueueButtonState();
}

class _CollectionQueueButtonState extends ConsumerState<CollectionQueueButton> {
  bool _adding = false;
  bool _added = false;
  Timer? _confirmation;

  Future<void> _add() async {
    final jam = ref.read(jamControllerProvider);
    final member = jam?.memberId;
    final playback = ref.read(playbackRepositoryProvider);
    _confirmation?.cancel();
    setState(() {
      _adding = true;
      _added = false;
    });
    try {
      final tracks = await widget.loadTracks?.call() ?? widget.tracks;
      if (!mounted) return;
      final youtube = tracks
          .where((track) => track.youtubeVideoId != null)
          .toList();
      if (youtube.isNotEmpty) {
        await ref
            .read(youtubeMusicRepositoryProvider)
            .saveTracks(youtube, preserveExisting: true);
      }
      if (!mounted) return;
      if (jam?.memberId != member) {
        throw const PlaybackFailure('Your Jam membership changed. Try again.');
      }
      await playback.addTracksToQueue(tracks);
      if (mounted && member == null && tracks.isNotEmpty) {
        setState(() => _added = true);
        unawaited(HapticFeedback.selectionClick());
        _confirmation = Timer(const Duration(seconds: 2), () {
          setState(() => _added = false);
        });
      }
    } catch (error) {
      if (!mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: const Text('Could Not Add to Queue'),
          content: Text(error is AppFailure ? error.message : 'Try again.'),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  void dispose() {
    _confirmation?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (TrackSelectionScope.isActiveOf(context)) return const SizedBox.shrink();
    return CupertinoButton(
      onPressed: _adding || (widget.tracks.isEmpty && widget.loadTracks == null)
          ? null
          : _add,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_adding)
            const CupertinoActivityIndicator()
          else
            Icon(
              _added
                  ? CupertinoIcons.check_mark
                  : CupertinoIcons.text_badge_plus,
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Semantics(
              liveRegion: true,
              child: Text(_added ? 'Added to Queue' : 'Add to Queue'),
            ),
          ),
        ],
      ),
    );
  }
}
