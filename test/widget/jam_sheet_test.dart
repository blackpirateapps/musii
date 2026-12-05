import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/features/jam/data/jam_controller.dart';
import 'package:musii/features/jam/domain/jam_protocol.dart';
import 'package:musii/features/jam/presentation/jam_providers.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/presentation/pages/now_playing_page.dart';

class _Jam extends Mock implements JamController {}

class _NoInlineLyrics extends InlineLyricsNotifier {
  @override
  bool build() => false;
}

const _names = ['Sudip', 'Riya', 'Arjun', 'Mira', 'Kabir'];

class _Room {
  _Room() {
    when(() => jam.addListener(any())).thenAnswer(
      (call) =>
          _updates.addListener(call.positionalArguments.single as VoidCallback),
    );
    when(() => jam.removeListener(any())).thenAnswer(
      (call) => _updates.removeListener(
        call.positionalArguments.single as VoidCallback,
      ),
    );
    when(() => jam.joined).thenReturn(true);
    when(() => jam.host).thenReturn(true);
    when(() => jam.busy).thenReturn(false);
    when(() => jam.connection).thenReturn(JamConnection.connected);
    when(() => jam.previousName()).thenAnswer((_) async => 'Sudip');
    when(() => jam.seatFree).thenAnswer((_) => _members.length < jamMaxMembers);
    when(() => jam.snapshot).thenAnswer(
      (_) => JamSnapshot.fromJson({
        'clockEpoch': 'clock',
        'revision': 1,
        'playbackRevision': 0,
        'queue': [],
        'members': [
          for (final i in _members)
            {
              'memberId': 'member-$i',
              'displayName': _names[i],
              'role': i == 0 ? 'host' : 'guest',
              'connected': true,
            },
        ],
      }),
    );
    when(() => jam.guestControls).thenAnswer((_) => guestControls);
    when(() => jam.setGuestControls(true)).thenAnswer((_) async {
      guestControls = true;
      _updates.value++;
    });
    when(() => jam.locallySuspended).thenReturn(false);
    when(() => jam.controlsPlayback).thenReturn(true);
    when(() => jam.removeGuest('member-1')).thenAnswer((_) async {
      _members.remove(1);
      _updates.value++;
    });
    when(() => jam.leave()).thenAnswer((_) async => true);
  }

  final jam = _Jam();
  final _updates = ValueNotifier(0);
  final _members = [0];
  bool guestControls = false;

  void fill() {
    _members
      ..clear()
      ..addAll(List.generate(jamMaxMembers, (index) => index));
    _updates.value++;
  }
}

Future<void> _openJam(
  WidgetTester tester,
  _Room room, {
  Size size = const Size(393, 852),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(room._updates.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        jamControllerProvider.overrideWithValue(room.jam),
        playerStateProvider.overrideWith(
          (_) => Stream.value(const PlayerStateSnapshot()),
        ),
        lastScrobbledTrackProvider.overrideWith((_) => Stream.value(null)),
        inlineLyricsEnabledProvider.overrideWith(_NoInlineLyrics.new),
      ],
      child: CupertinoApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 40, bottom: 20),
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: const NowPlayingPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Jam'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => registerFallbackValue(() {}));

  testWidgets('Jam updates from the waiting layout to a full room', (
    tester,
  ) async {
    final room = _Room();
    await _openJam(tester, room);

    expect(find.text('Waiting for a guest'), findsOneWidget);
    expect(find.text('1 of 5 participants'), findsOneWidget);
    expect(find.text('Browse YouTube Music to add a track.'), findsOneWidget);
    expect(find.text('Play'), findsNothing);
    expect(find.text('Share invite'), findsOneWidget);
    expect(find.text('Copy invite'), findsOneWidget);
    expect(find.text('New invite'), findsOneWidget);
    final share = tester.getRect(find.text('Share invite'));
    final copy = tester.getRect(find.text('Copy invite'));
    expect(share.center.dy, closeTo(copy.center.dy, 1));

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CupertinoSwitch>(find.byType(CupertinoSwitch)).value,
      isTrue,
    );

    room.fill();
    await tester.pumpAndSettle();
    expect(find.text('Room full'), findsOneWidget);
    expect(find.text('5 of 5'), findsOneWidget);
    final hostY = tester.getCenter(find.text('Sudip')).dy;
    for (final name in _names) {
      expect(tester.getCenter(find.text(name)).dy, closeTo(hostY, 1));
    }
    expect(find.text('Share invite'), findsNothing);
    expect(find.text('Copy invite'), findsNothing);
    expect(find.text('New invite'), findsNothing);
    expect(find.text('End Jam').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Riya'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Riya?'), findsOneWidget);
    await tester.tap(find.text('Remove guest'));
    await tester.pumpAndSettle();
    verify(() => room.jam.removeGuest('member-1')).called(1);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Riya'), findsNothing);
    expect(find.text('Share invite'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Queue'), findsNothing);
    verifyNever(() => room.jam.leave());
  });

  testWidgets(
    'Jam keeps End Jam reachable on a compact screen with large text',
    (tester) async {
      final room = _Room()..fill();
      await _openJam(tester, room, size: const Size(320, 620), textScale: 1.7);
      expect(tester.takeException(), isNull);

      final endJam = find.text('End Jam');
      await tester.ensureVisible(endJam);
      await tester.pumpAndSettle();
      await tester.tap(endJam);
      await tester.pumpAndSettle();
      expect(find.text('End Jam?'), findsOneWidget);
    },
  );
}
