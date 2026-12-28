import 'dart:async';

import 'package:flutter/foundation.dart';

const sleepTimerMinutes = [5, 15, 30, 45, 60];

class SoloSleepTimer {
  const SoloSleepTimer.timed({
    required this.minutes,
    required this.endsAt,
    this.finishCurrentSong = true,
  }) : queueItemId = null;

  const SoloSleepTimer.finishingSong({
    required this.minutes,
    required String itemId,
  }) : queueItemId = itemId,
       endsAt = null,
       finishCurrentSong = true;

  final int minutes;
  final DateTime? endsAt;
  final String? queueItemId;
  final bool finishCurrentSong;

  bool get isFinishingSong => queueItemId != null;
}

class SoloSleepTimerController extends ValueNotifier<SoloSleepTimer?> {
  SoloSleepTimerController() : super(null);

  Timer? _alarm;

  void start(SoloSleepTimer timer, VoidCallback expire) {
    _alarm?.cancel();
    value = timer;
    if (timer.endsAt case final deadline?) {
      _alarm = Timer(deadline.difference(DateTime.now()), expire);
    }
  }

  void cancel() {
    _alarm?.cancel();
    _alarm = null;
    value = null;
  }

  void finishSong(String itemId) {
    final timer = value;
    if (timer == null) return;
    _alarm?.cancel();
    _alarm = null;
    value = SoloSleepTimer.finishingSong(
      minutes: timer.minutes,
      itemId: itemId,
    );
  }

  @override
  void dispose() {
    _alarm?.cancel();
    super.dispose();
  }
}
