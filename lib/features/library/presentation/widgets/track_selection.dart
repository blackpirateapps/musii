import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/error/failures.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../domain/entities/music_entities.dart';
import 'track_overflow_sheet.dart';

enum _SelectionAction { playlist, next, queue }

extension TrackSelectionScrollView on CustomScrollView {
  Widget withTrackSelection({Object? scopeId}) =>
      TrackSelectionScope(scopeId: scopeId, child: this);
}

class TrackSelectionScope extends ConsumerStatefulWidget {
  const TrackSelectionScope({super.key, required this.child, this.scopeId});

  final Widget child;
  final Object? scopeId;

  static bool isActiveOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_TrackSelection>()
          ?.keys
          .isNotEmpty ??
      false;

  static TrackRowSelection? rowOf(
    BuildContext context,
    Track track, {
    Object? occurrence,
  }) {
    final scope = context.dependOnInheritedWidgetOfExactType<_TrackSelection>();
    if (scope == null) return null;
    final key = (track.id, occurrence);
    return TrackRowSelection(
      active: scope.keys.isNotEmpty,
      selected: scope.keys.contains(key),
      toggle: () => scope.toggle(key, track),
    );
  }

  @override
  ConsumerState<TrackSelectionScope> createState() =>
      _TrackSelectionScopeState();
}

class TrackRowSelection {
  const TrackRowSelection({
    required this.active,
    required this.selected,
    required this.toggle,
  });

  final bool active;
  final bool selected;
  final VoidCallback toggle;

  VoidCallback? tapOr(VoidCallback? onTap) => active ? toggle : onTap;

  Widget get indicator => ExcludeSemantics(
    child: Icon(
      selected
          ? CupertinoIcons.check_mark_circled_solid
          : CupertinoIcons.circle,
      size: 22,
      color: selected ? CupertinoColors.activeBlue : CupertinoColors.systemGrey,
    ),
  );
}

class _TrackSelectionScopeState extends ConsumerState<TrackSelectionScope> {
  final _selected = <Object, Track>{};
  bool _busy = false;
  bool _choosingPlaylist = false;

  @override
  void didUpdateWidget(TrackSelectionScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scopeId != oldWidget.scopeId) _selected.clear();
  }

  void _toggle(Object key, Track track) {
    if (_busy) return;
    if (_selected.isEmpty) FocusManager.instance.primaryFocus?.unfocus();
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      if (_selected.remove(key) == null) _selected[key] = track;
    });
  }

  void _clear() {
    if (!_busy) setState(_selected.clear);
  }

  Future<void> _submit(_SelectionAction action) async {
    if (_busy || _selected.isEmpty) return;
    final scopeId = widget.scopeId;
    final tracks = _selected.values.toList();
    final jam = ref.read(jamControllerProvider);
    final member = jam?.memberId;
    setState(() => _busy = true);
    try {
      final youtube = tracks
          .where((track) => track.youtubeVideoId != null)
          .toList();
      if (youtube.isNotEmpty) {
        await ref
            .read(youtubeMusicRepositoryProvider)
            .saveTracks(youtube, preserveExisting: true);
      }
      if (!mounted || widget.scopeId != scopeId) return;
      if (action == _SelectionAction.playlist) {
        setState(() => _choosingPlaylist = true);
        if (!await showTracksPlaylistPicker(context, tracks)) return;
      } else {
        if (member != jam?.memberId) {
          throw const PlaybackFailure(
            'Your Jam membership changed. Try again.',
          );
        }
        await ref
            .read(playbackRepositoryProvider)
            .addTracksToQueue(tracks, next: action == _SelectionAction.next);
      }
      if (mounted) setState(_selected.clear);
    } catch (error) {
      if (!mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: Text(switch (action) {
            _SelectionAction.playlist => 'Could Not Add to Playlist',
            _SelectionAction.next => 'Could Not Play Next',
            _SelectionAction.queue => 'Could Not Add to Queue',
          }),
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
      if (mounted) {
        setState(() {
          _busy = false;
          _choosingPlaylist = false;
        });
      }
    }
  }

  Widget _toolbar(BuildContext context) {
    final jam = ref.watch(jamControlsProvider).value;
    final canPlayNext = jam?.joined != true || jam?.transport == true;
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 4);
    return ColoredBox(
      color: CupertinoColors.secondarySystemBackground.resolveFrom(context),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text('${_selected.length} selected'),
                    ),
                  ),
                  if (_busy && !_choosingPlaylist)
                    const CupertinoActivityIndicator(),
                  CupertinoButton(
                    padding: padding,
                    onPressed: _busy ? null : _clear,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
              Wrap(
                children: [
                  CupertinoButton(
                    padding: padding,
                    onPressed: _busy
                        ? null
                        : () => _submit(_SelectionAction.playlist),
                    child: const Text('Add to Playlist'),
                  ),
                  CupertinoButton(
                    padding: padding,
                    onPressed: _busy || !canPlayNext
                        ? null
                        : () => _submit(_SelectionAction.next),
                    child: const Text('Play Next'),
                  ),
                  CupertinoButton(
                    padding: padding,
                    onPressed: _busy
                        ? null
                        : () => _submit(_SelectionAction.queue),
                    child: const Text('Add to Queue'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = _selected.isNotEmpty;
    return PopScope(
      canPop: !active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && active && ModalRoute.isCurrentOf(context) == true) {
          _clear();
        }
      },
      child: Column(
        children: [
          if (active) _toolbar(context),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: active,
              child: _TrackSelection(
                keys: _selected.keys.toSet(),
                toggle: _toggle,
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackSelection extends InheritedWidget {
  const _TrackSelection({
    required this.keys,
    required this.toggle,
    required super.child,
  });

  final Set<Object> keys;
  final void Function(Object, Track) toggle;

  @override
  bool updateShouldNotify(_TrackSelection oldWidget) =>
      keys.length != oldWidget.keys.length || !keys.containsAll(oldWidget.keys);
}
