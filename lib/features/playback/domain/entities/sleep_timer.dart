import 'dart:async';

import 'package:flutter/foundation.dart';

const sleepTimerMinutes = [5, 15, 30, 45, 60];

class SoloSleepTimer {
  const SoloSleepTimer.timed({required this.minutes, required this.endsAt})
    : queueItemId = null;

  const SoloSleepTimer.atSongEnd(String itemId)
    : queueItemId = itemId,
      minutes = null,
      endsAt = null;

  final int? minutes;
  final DateTime? endsAt;
  final String? queueItemId;

  bool get endOfSong => queueItemId != null;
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

  @override
  void dispose() {
    _alarm?.cancel();
    super.dispose();
  }
}
