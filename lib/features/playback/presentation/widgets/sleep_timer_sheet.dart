import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../jam/data/jam_controller.dart';
import '../../../jam/domain/jam_protocol.dart';
import '../../domain/entities/sleep_timer.dart';

const _accent = Color(0xFFFF5384);

Future<void> showSleepTimerSheet(BuildContext context, {JamController? jam}) =>
    showCupertinoSheet<void>(
      context: context,
      showDragHandle: true,
      scrollableBuilder: (_, scrollController) =>
          _SleepTimerSheet(jam: jam, scrollController: scrollController),
    );

String _formatRemaining(Duration remaining) {
  final seconds = remaining.isNegative
      ? 0
      : (remaining.inMilliseconds + 999) ~/ 1000;
  final minutes = seconds ~/ 60;
  return '$minutes:${(seconds % 60).toString().padLeft(2, '0')}';
}

class _Countdown extends StatefulWidget {
  const _Countdown({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class SleepTimerButton extends ConsumerWidget {
  const SleepTimerButton({super.key, this.jam});

  final JamController? jam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final solo = ref.watch(soloSleepTimerProvider);
    return ListenableBuilder(
      listenable: jam ?? solo,
      builder: (context, _) {
        final controller = jam;
        final soloTimer = controller == null ? solo.value : null;
        final active = soloTimer != null || controller?.mySleepTimer != null;
        return CupertinoButton(
          key: const Key('sleep-timer-button'),
          padding: EdgeInsets.zero,
          minimumSize: const Size.square(48),
          onPressed: () => showSleepTimerSheet(context, jam: controller),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? const Color(0x26FF5384) : const Color(0x14FFFFFF),
              border: Border.all(
                color: active
                    ? const Color(0x66FF5384)
                    : const Color(0x0DFFFFFF),
              ),
            ),
            child: Icon(
              active ? CupertinoIcons.moon_fill : CupertinoIcons.moon,
              semanticLabel: active ? 'Edit sleep timer' : 'Sleep timer',
              size: 22,
              color: active ? _accent : CupertinoColors.white,
            ),
          ),
        );
      },
    );
  }
}

class SoloSleepCountdown extends ConsumerWidget {
  const SoloSleepCountdown({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ValueListenableBuilder<SoloSleepTimer?>(
      valueListenable: ref.watch(soloSleepTimerProvider),
      builder: (_, timer, _) => timer == null
          ? const SizedBox.shrink()
          : _SoloSleepStatus(timer: timer),
    );
  }
}

class _SoloSleepStatus extends ConsumerWidget {
  const _SoloSleepStatus({required this.timer});

  final SoloSleepTimer timer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget status(Duration remaining, {bool paused = false}) => CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      minimumSize: const Size.square(44),
      onPressed: () => showSleepTimerSheet(context),
      child: _CountdownLabel('Sleep timer', remaining, paused: paused),
    );
    if (timer.endsAt case final deadline?) {
      return _Countdown(
        builder: (_) => status(deadline.difference(DateTime.now())),
      );
    }
    final song = ref.watch(
      playerStateProvider.select((state) {
        final player = state.value;
        return (
          remaining:
              (player?.duration ?? Duration.zero) -
              (player?.position ?? Duration.zero),
          paused: player?.isPlaying != true,
        );
      }),
    );
    return status(song.remaining, paused: song.paused);
  }
}

class JamSleepCountdowns extends StatelessWidget {
  const JamSleepCountdowns({
    super.key,
    required this.jam,
    this.allowEditing = false,
  });

  final JamController jam;
  final bool allowEditing;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: jam,
    builder: (_, _) {
      final room = jam.snapshot;
      if (room == null || room.sleepTimers.isEmpty) {
        return const SizedBox.shrink();
      }
      return _Countdown(
        builder: (context) => Wrap(
          alignment: allowEditing ? WrapAlignment.center : WrapAlignment.start,
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final timer in room.sleepTimers) _status(context, room, timer),
          ],
        ),
      );
    },
  );

  Widget _status(BuildContext context, JamSnapshot room, JamSleepTimer timer) {
    final owner = room.members
        .where((member) => member.id == timer.memberId)
        .firstOrNull;
    final successor = room.members
        .where((member) => member.id == timer.successorId && member.connected)
        .firstOrNull;
    final own = timer.memberId == jam.memberId;
    final title = switch ((owner?.host == true, successor, own)) {
      (true, final successor?, _) => '${successor.name} takes over',
      (true, null, _) => 'Jam ends',
      (false, _, true) => 'You’ll leave',
      (false, _, false) => '${owner?.name ?? 'Guest'} leaves',
    };
    final label = _CountdownLabel(
      title,
      timer.remaining(jam.sleepTimerNow),
      paused: timer.endsAtMs == null,
      shared: true,
    );
    if (own && allowEditing) {
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size.square(44),
        onPressed: () => showSleepTimerSheet(context, jam: jam),
        child: label,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: label,
    );
  }
}

class _CountdownLabel extends StatelessWidget {
  const _CountdownLabel(
    this.title,
    this.remaining, {
    this.paused = false,
    this.shared = false,
  });

  final String title;
  final Duration remaining;
  final bool paused;
  final bool shared;

  @override
  Widget build(BuildContext context) {
    final time = _formatRemaining(remaining);
    final separator = shared && !paused ? ' in ' : ' · ';
    return Text.rich(
      TextSpan(
        text: '$title$separator',
        children: [
          TextSpan(
            text: paused ? '$time remaining · Paused' : time,
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
      style: const TextStyle(
        color: Color(0xFFFFD0DF),
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _SleepTimerSheet extends ConsumerStatefulWidget {
  const _SleepTimerSheet({required this.jam, required this.scrollController});

  final JamController? jam;
  final ScrollController scrollController;

  @override
  ConsumerState<_SleepTimerSheet> createState() => _SleepTimerSheetState();
}

class _SleepTimerSheetState extends ConsumerState<_SleepTimerSheet> {
  late final String? _roomId;
  int _minutes = 30;
  bool _endOfSong = false;
  bool? _handOff;
  String? _successorId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final jam = widget.jam;
    _roomId = jam?.roomId;
    final room = jam?.mySleepTimer;
    final solo = jam == null ? ref.read(soloSleepTimerProvider).value : null;
    _minutes = room?.minutes ?? solo?.minutes ?? _minutes;
    _endOfSong = room?.entryId != null || solo?.endOfSong == true;
    _successorId = room?.successorId;
    if (room != null && jam?.host == true) _handOff = _successorId != null;
    jam?.addListener(_roomChanged);
  }

  @override
  void dispose() {
    widget.jam?.removeListener(_roomChanged);
    super.dispose();
  }

  void _roomChanged() => setState(() {});

  Future<void> _save({bool cancel = false}) async {
    final jam = widget.jam;
    final String? error;
    setState(() {
      _saving = true;
      _error = null;
    });
    if (jam == null) {
      if (cancel) {
        ref.read(soloSleepTimerProvider).cancel();
        error = null;
      } else {
        final saved = ref
            .read(musiiAudioHandlerProvider)
            .setSleepTimer(minutes: _minutes, endOfSong: _endOfSong);
        error = saved ? null : 'SLEEP_SONG_UNAVAILABLE';
      }
    } else {
      final entryId = jam.snapshot?.active?.entryId;
      if (jam.roomId != _roomId || (_endOfSong && entryId == null && !cancel)) {
        error = 'SLEEP_SONG_UNAVAILABLE';
      } else {
        error = await jam.roomCommand(
          cancel ? JamAction.cancelSleepTimer : JamAction.setSleepTimer,
          data: cancel
              ? null
              : {
                  if (_endOfSong) 'entryId': entryId else 'minutes': _minutes,
                  if (jam.host && _handOff == true) 'successorId': _successorId,
                },
        );
      }
    }
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = jamStatusMessage(error);
      });
    }
  }

  Widget _option(String label, bool selected, VoidCallback? onPressed) =>
      Semantics(
        selected: selected,
        child: CupertinoButton(
          minimumSize: const Size.square(48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          onPressed: _saving ? null : onPressed,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: onPressed == null
                        ? CupertinoColors.secondaryLabel.resolveFrom(context)
                        : CupertinoColors.label.resolveFrom(context),
                  ),
                ),
              ),
              if (selected) const Icon(CupertinoIcons.checkmark, size: 18),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final jam = widget.jam;
    final room = jam?.snapshot;
    final host = jam?.host == true;
    final connected =
        jam == null ||
        (jam.roomId == _roomId &&
            jam.connection == JamConnection.connected &&
            room?.supportsSleepTimer == true);
    final active = jam == null
        ? ref.watch(soloSleepTimerProvider).value != null
        : jam.mySleepTimer != null;
    final hasSong = jam == null
        ? ref.watch(
            playerStateProvider.select((state) {
              final player = state.value;
              return player?.currentTrack != null &&
                  player!.duration > player.position;
            }),
          )
        : room?.active != null &&
              room!.active!.project(jam.sleepTimerNow) <
                  room.active!.durationMs;
    final guests =
        room?.members
            .where((member) => !member.host && member.connected)
            .toList() ??
        [];
    final canSave =
        !_saving &&
        connected &&
        (!_endOfSong || hasSong) &&
        (!host ||
            _handOff == false ||
            (_handOff == true &&
                guests.any((member) => member.id == _successorId)));
    final action = host && _handOff == false
        ? 'Schedule End Jam'
        : host && _handOff == true
        ? 'Schedule Handoff'
        : jam != null
        ? 'Schedule Departure'
        : active
        ? 'Update Timer'
        : 'Start Timer';
    final background = CupertinoColors.systemGroupedBackground.resolveFrom(
      context,
    );

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Sleep Timer'),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size.square(44),
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.only(top: 8, bottom: 24),
              children: [
                CupertinoListSection.insetGrouped(
                  hasLeading: false,
                  backgroundColor: background,
                  footer: hasSong || _endOfSong
                      ? null
                      : const Text('Play a song to use this option.'),
                  children: [
                    MergeSemantics(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            const Expanded(child: Text('End of This Song')),
                            CupertinoSwitch(
                              value: _endOfSong,
                              onChanged: _saving || (!hasSong && !_endOfSong)
                                  ? null
                                  : (value) =>
                                        setState(() => _endOfSong = value),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (!_endOfSong)
                  CupertinoListSection.insetGrouped(
                    header: const Text('Duration'),
                    hasLeading: false,
                    backgroundColor: background,
                    children: [
                      for (final minutes in sleepTimerMinutes)
                        _option(
                          '$minutes minutes',
                          _minutes == minutes,
                          () => setState(() => _minutes = minutes),
                        ),
                    ],
                  ),
                if (host)
                  CupertinoListSection.insetGrouped(
                    header: const Text('When You Leave'),
                    hasLeading: false,
                    backgroundColor: background,
                    footer: _handOff == true
                        ? const Text(
                            'If the chosen guest is unavailable when the timer ends, the Jam ends for everyone.',
                          )
                        : guests.isEmpty
                        ? const Text('A guest must be connected to take over.')
                        : null,
                    children: [
                      _option(
                        'End Jam for Everyone',
                        _handOff == false,
                        () => setState(() => _handOff = false),
                      ),
                      _option(
                        'Hand Off to a Guest',
                        _handOff == true,
                        guests.isEmpty
                            ? null
                            : () => setState(() => _handOff = true),
                      ),
                      if (_handOff == true)
                        for (final guest in guests)
                          _option(
                            guest.name,
                            _successorId == guest.id,
                            () => setState(() => _successorId = guest.id),
                          ),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null || !connected)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              _error ??
                                  (room?.supportsSleepTimer == false
                                      ? 'Sleep timers require an updated Jam service.'
                                      : 'Reconnect to the Jam to change your timer.'),
                            ),
                          ),
                        ),
                      CupertinoButton.filled(
                        minimumSize: const Size.square(48),
                        color: host && _handOff == false
                            ? CupertinoColors.systemRed.resolveFrom(context)
                            : null,
                        onPressed: canSave ? () => _save() : null,
                        child: _saving
                            ? const CupertinoActivityIndicator()
                            : Text(action, textAlign: TextAlign.center),
                      ),
                      if (active)
                        CupertinoButton(
                          minimumSize: const Size.square(44),
                          foregroundColor: CupertinoColors.systemRed,
                          onPressed: !_saving && connected
                              ? () => _save(cancel: true)
                              : null,
                          child: const Text('Cancel Sleep Timer'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
