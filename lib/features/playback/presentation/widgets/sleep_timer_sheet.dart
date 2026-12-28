import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../jam/data/jam_controller.dart';
import '../../../jam/domain/jam_protocol.dart';
import '../../domain/entities/sleep_timer.dart';

const _accent = Color(0xFFFF5384);
const _timerPink = Color(0xFFFF1749);
const _timerAccentText = CupertinoDynamicColor.withBrightness(
  color: Color(0xFFC90036),
  darkColor: Color(0xFFFF668C),
);
const _sheetBackground = CupertinoDynamicColor.withBrightness(
  color: Color(0xFFEDF0F5),
  darkColor: Color(0xFF1C1C24),
);
const _sheetCard = CupertinoDynamicColor.withBrightness(
  color: Color(0xFFFAFAFB),
  darkColor: Color(0xFF2A2A34),
);

Future<void> showSleepTimerSheet(BuildContext context, {JamController? jam}) =>
    Navigator.of(context, rootNavigator: true).push<void>(
      _SleepTimerRoute(
        barrierLabel: CupertinoLocalizations.of(context)
            .modalBarrierDismissLabel,
        scrollableBuilder: (_, scrollController) => DisplayFeatureSubScreen(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: _SleepTimerSheet(
              jam: jam,
              scrollController: scrollController,
            ),
          ),
        ),
      ),
    );

class _SleepTimerRoute extends CupertinoSheetRoute<void> {
  _SleepTimerRoute({
    required super.scrollableBuilder,
    required this.barrierLabel,
  });

  @override
  final String barrierLabel;

  @override
  Color get barrierColor => const Color(0x99000000);

  @override
  bool get barrierDismissible => true;
}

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
      child: _CountdownLabel(
        timer.isFinishingSong ? 'Finishing song' : 'Sleep timer',
        remaining,
        paused: paused,
      ),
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
      timer.finishingSong ? '$title after this song' : title,
      timer.remaining(jam.sleepTimerNow),
      paused: timer.endsAtMs == null,
      shared: !timer.finishingSong,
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
  late final SoloSleepTimerController? _solo;
  int _minutes = 30;
  bool _finishCurrentSong = true;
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
    _solo = jam == null ? ref.read(soloSleepTimerProvider) : null;
    _minutes = room?.minutes ?? _solo?.value?.minutes ?? _minutes;
    _finishCurrentSong =
        room?.finishCurrentSong ?? _solo?.value?.finishCurrentSong ?? true;
    _successorId = room?.successorId;
    if (room != null && jam?.host == true) _handOff = _successorId != null;
    jam?.addListener(_roomChanged);
    _solo?.addListener(_roomChanged);
  }

  @override
  void dispose() {
    widget.jam?.removeListener(_roomChanged);
    _solo?.removeListener(_roomChanged);
    super.dispose();
  }

  void _roomChanged() => setState(() {});

  Future<void> _save({bool cancel = false}) async {
    final route = ModalRoute.of(context)!;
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
            .setSleepTimer(
              minutes: _minutes,
              finishCurrentSong: _finishCurrentSong,
            );
        error = saved ? null : 'SLEEP_SONG_UNAVAILABLE';
      }
    } else {
      if (jam.roomId != _roomId) {
        error = 'SLEEP_SONG_UNAVAILABLE';
      } else {
        error = await jam.roomCommand(
          cancel ? JamAction.cancelSleepTimer : JamAction.setSleepTimer,
          data: cancel
              ? null
              : {
                  'minutes': _minutes,
                  if (!_finishCurrentSong) 'finishCurrentSong': false,
                  if (jam.host && _handOff == true) 'successorId': _successorId,
                },
        );
      }
    }
    if (!mounted || !route.isActive) return;
    if (error == null) {
      final navigator = route.navigator!;
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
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
    final soloTimer = _solo?.value;
    final jamTimer = jam?.mySleepTimer;
    final host = jam?.host == true;
    final connected =
        jam == null ||
        (jam.roomId == _roomId &&
            jam.connection == JamConnection.connected &&
            room?.supportsSleepTimer == true);
    final active = soloTimer != null || jamTimer != null;
    final canFinishSong = jam == null || room?.sleepTimerFinishesSong == true;
    final canChangeFinishSong =
        jam == null || room?.sleepTimerFinishSongOptional == true;
    final guests =
        room?.members
            .where((member) => !member.host && member.connected)
            .toList() ??
        [];
    final canSave =
        !_saving &&
        connected &&
        canFinishSong &&
        (_finishCurrentSong || canChangeFinishSong) &&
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
    final background = _sheetBackground.resolveFrom(context);
    final card = _sheetCard.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final accent = _timerAccentText.resolveFrom(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: ColoredBox(
          color: background,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _header(context, label),
                Flexible(
                  child: SingleChildScrollView(
                    controller: widget.scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (active) ...[
                          _remaining(soloTimer, jamTimer, card),
                          const SizedBox(height: 16),
                        ],
                        Padding(
                          padding: const EdgeInsets.only(left: 2, bottom: 10),
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Duration',
                              style: TextStyle(
                                color: label,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: card,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: _durationOptions(context, label, accent),
                          ),
                        ),
                        const SizedBox(height: 18),
                        _finishSongOption(
                          context,
                          card: card,
                          enabled: !_saving && connected && canChangeFinishSong,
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
                                ? const Text(
                                    'A guest must be connected to take over.',
                                  )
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
                                    () =>
                                        setState(() => _successorId = guest.id),
                                  ),
                            ],
                          ),
                        const SizedBox(height: 18),
                        if (_error != null ||
                            !connected ||
                            !canFinishSong ||
                            (!_finishCurrentSong && !canChangeFinishSong))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                _error ??
                                    (room != null &&
                                            (!canFinishSong ||
                                                !canChangeFinishSong)
                                        ? 'Sleep timers require an updated Jam service.'
                                        : 'Reconnect to the Jam to change your timer.'),
                              ),
                            ),
                          ),
                        CupertinoButton(
                          minimumSize: const Size.square(46),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          color: _timerPink,
                          foregroundColor: CupertinoColors.white,
                          onPressed: canSave ? () => _save() : null,
                          child: _saving
                              ? const CupertinoActivityIndicator(
                                  color: CupertinoColors.white,
                                )
                              : Text(
                                  action,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                        if (active)
                          CupertinoButton(
                            minimumSize: const Size.square(44),
                            foregroundColor: accent,
                            onPressed: !_saving && connected
                                ? () => _save(cancel: true)
                                : null,
                            child: const Text(
                              'Cancel Sleep Timer',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, Color label) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(height: 10),
      Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: CupertinoColors.opaqueSeparator.resolveFrom(context),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
        child: Row(
          children: [
            const SizedBox(width: 44),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Sleep Timer',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: label,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size.square(44),
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: Icon(
                CupertinoIcons.xmark,
                semanticLabel: 'Close sleep timer',
                size: 22,
                color: label,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _finishSongOption(
    BuildContext context, {
    required Color card,
    required bool enabled,
  }) {
    final label = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Finish current song',
                      style: TextStyle(
                        color: label,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.jam != null
                          ? 'Let the song end before leaving the Jam.'
                          : 'Let the song end before stopping playback.',
                      style: TextStyle(color: secondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CupertinoSwitch(
                value: _finishCurrentSong,
                activeTrackColor: _timerPink,
                onChanged: enabled
                    ? (value) => setState(() => _finishCurrentSong = value)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _remaining(SoloSleepTimer? solo, JamSleepTimer? jamTimer, Color card) {
    final finishing =
        solo?.isFinishingSong == true ||
        jamTimer?.finishingSong == true ||
        jamTimer?.entryId != null;
    Widget status(Duration remaining, {bool paused = false}) => DecoratedBox(
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(
              CupertinoIcons.moon,
              size: 23,
              color: CupertinoColors.label.resolveFrom(context),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: Text(
                paused
                    ? 'Finishing song · Paused'
                    : finishing
                    ? 'Finishing song'
                    : 'Time remaining',
                style: TextStyle(
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _formatRemaining(remaining),
                  style: TextStyle(
                    color: _timerAccentText.resolveFrom(context),
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (jamTimer != null) {
      return _Countdown(
        builder: (_) => status(
          jamTimer.remaining(widget.jam!.sleepTimerNow),
          paused: jamTimer.endsAtMs == null,
        ),
      );
    }
    if (solo?.endsAt case final deadline?) {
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

  Widget _durationOptions(BuildContext context, Color label, Color accent) {
    const gap = 4.0;
    final radius = BorderRadius.circular(10);
    final minWidth = MediaQuery.textScalerOf(context).scale(14) * 3.6 + 8;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ((constraints.maxWidth + gap) / (minWidth + gap))
            .floor()
            .clamp(1, sleepTimerMinutes.length);
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final minutes in sleepTimerMinutes)
              SizedBox(
                width: width,
                child: Semantics(
                  selected: _minutes == minutes,
                  label: '$minutes minutes',
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _minutes == minutes
                          ? _timerPink.withValues(alpha: 0.14)
                          : CupertinoColors.tertiarySystemFill.resolveFrom(
                              context,
                            ),
                      borderRadius: radius,
                      border: _minutes == minutes
                          ? Border.all(color: _timerPink)
                          : null,
                    ),
                    child: CupertinoButton(
                      minimumSize: const Size.square(44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 8,
                      ),
                      borderRadius: radius,
                      foregroundColor: _minutes == minutes ? accent : label,
                      onPressed: _saving
                          ? null
                          : () => setState(() => _minutes = minutes),
                      child: ExcludeSemantics(
                        child: Text(
                          '$minutes min',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
