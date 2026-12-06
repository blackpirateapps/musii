import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/features/jam/data/jam_controller.dart';
import 'package:musii/features/jam/domain/jam_protocol.dart';
import 'package:musii/features/jam/presentation/jam_providers.dart';
import 'package:musii/features/jam/presentation/jam_sheet.dart';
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
    when(() => jam.host).thenAnswer((_) => host);
    when(() => jam.busy).thenReturn(false);
    when(() => jam.connection).thenReturn(JamConnection.connected);
    when(() => jam.previousName()).thenAnswer((_) async => 'Sudip');
    when(() => jam.seatFree).thenAnswer((_) => _members.length < jamMaxMembers);
    when(() => jam.snapshot).thenAnswer(
      (_) => JamSnapshot.fromJson({
        'clockEpoch': 'clock',
        'revision': 1,
        'playbackRevision': 0,
        'queue': queue,
        'currentTrack': current,
        'canGoPrevious': canGoPrevious,
        'active': current == null
            ? null
            : {
                'transitionId': 'transition',
                'entryId': current!['entryId'],
                'videoId': current!['videoId'],
                'durationMs': current!['durationMs'],
                'positionMs': 2000,
                'effectiveAtServerMs': 0,
                'playing': true,
              },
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
    when(() => jam.controlsPlayback).thenAnswer((_) => host || guestControls);
    when(() => jam.roomCommand(any(), data: any(named: 'data')))
        .thenAnswer((call) async {
          final data = call.namedArguments[#data] as JamJson?;
          if (call.positionalArguments.first == JamAction.removeEntry) {
            queue.removeWhere((entry) => entry['entryId'] == data!['entryId']);
            changed();
          }
          return null;
        });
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
  bool host = true;
  bool canGoPrevious = false;
  JamJson? current;
  final queue = <JamJson>[];

  void changed() => _updates.value++;

  void addTracks() {
    current = _song('current', 'Current song');
    queue.addAll([
      _song('first', 'First song'),
      _song('second', 'Second song'),
      _song('third', 'Third song'),
    ]);
    canGoPrevious = true;
  }

  void fill() {
    _members
      ..clear()
      ..addAll(List.generate(jamMaxMembers, (index) => index));
    _updates.value++;
  }
}

JamJson _song(String id, String title) => {
  'entryId': id,
  'videoId': 'sameVideoID',
  'durationMs': 150000,
  'title': title,
  'artist': 'Artist',
};

Finder _menu(String title) => find.bySemanticsLabel('Actions for $title');
Finder _grip(String id) => find.byKey(ValueKey('jam-grip-$id'));

CupertinoButton _button(WidgetTester tester, Finder label) {
  final child = find.descendant(
    of: label,
    matching: find.byType(CupertinoButton),
  );
  return tester.widget(
    child.evaluate().isNotEmpty
        ? child.first
        : find
              .ancestor(of: label, matching: find.byType(CupertinoButton))
              .first,
  );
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
  setUpAll(() {
    registerFallbackValue(() {});
    registerFallbackValue(JamAction.play);
  });

  testWidgets('Jam updates from the waiting layout to a full room', (
    tester,
  ) async {
    final room = _Room();
    await _openJam(tester, room);

    expect(find.text('Waiting for a guest'), findsOneWidget);
    expect(find.text('1 of 5 participants'), findsOneWidget);
    expect(find.text('Nothing playing'), findsOneWidget);
    expect(find.text('No songs up next'), findsOneWidget);
    expect(find.text('Invite').hitTestable(), findsOneWidget);
    expect(_button(tester, find.bySemanticsLabel('Next')).onPressed, isNull);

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
    final participantYs = _names.map(
      (name) => tester.getCenter(find.text(name)).dy,
    );
    expect(participantYs.toSet(), hasLength(_names.length));
    expect(find.text('Invite'), findsNothing);

    await tester.tap(find.text('Riya'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Riya?'), findsOneWidget);
    await tester.tap(find.text('Remove guest'));
    await tester.pumpAndSettle();
    verify(() => room.jam.removeGuest('member-1')).called(1);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Riya'), findsNothing);
    expect(find.text('Invite'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Done'));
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
      await tester.scrollUntilVisible(
        endJam,
        160,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      await tester.pumpAndSettle();
      await tester.tap(endJam);
      await tester.pumpAndSettle();
      expect(find.text('End Jam?'), findsOneWidget);
    },
  );
  testWidgets(
    'transport and song menus use the confirmed entry and permissions',
    (tester) async {
      final room = _Room()..addTracks();
      final response = Completer<String?>();
      when(
        () => room.jam.roomCommand(
          JamAction.playNext,
          data: {'entryId': 'second'},
        ),
      ).thenAnswer((_) => response.future);
      await _openJam(tester, room);
      expect(find.text('Seek'), findsNothing);
      expect(find.text('Position in seconds'), findsNothing);
      expect(
        find.descendant(
          of: find.bySemanticsLabel('Previous'),
          matching: find.byIcon(CupertinoIcons.backward_end_fill),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.bySemanticsLabel('Pause'),
          matching: find.byIcon(CupertinoIcons.pause_fill),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.bySemanticsLabel('Next'),
          matching: find.byIcon(CupertinoIcons.forward_end_fill),
        ),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('Previous'));
      await tester.pumpAndSettle();
      verify(() => room.jam.roomCommand(JamAction.previous)).called(1);

      await tester.tap(_menu('Current song'));
      await tester.pumpAndSettle();
      for (final name in ['Play now', 'Play next', 'Remove from queue']) {
        expect(_button(tester, find.text(name)).onPressed, isNull);
      }
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(
        _button(tester, _menu('Current song')).focusNode!.hasFocus,
        isTrue,
      );

      await tester.tap(_menu('Second song'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play next'));
      await tester.pump();
      expect(_button(tester, find.text('Play next')).onPressed, isNull);
      verify(
        () => room.jam.roomCommand(
          JamAction.playNext,
          data: {'entryId': 'second'},
        ),
      ).called(1);
      response.complete('STALE_QUEUE');
      room.queue.removeAt(1);
      room.changed();
      await tester.pumpAndSettle();
      expect(
        find.text('The queue changed. Check Up next and try again.'),
        findsOneWidget,
      );
      expect(_button(tester, find.text('Remove from queue')).onPressed, isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      room.host = false;
      room.changed();
      await tester.pumpAndSettle();
      expect(_grip('first'), findsNothing);
      expect(_button(tester, find.bySemanticsLabel('Pause')).onPressed, isNull);
      await tester.tap(_menu('First song'));
      await tester.pumpAndSettle();
      expect(
        find.text('The host has turned off guest controls.'),
        findsOneWidget,
      );
      room.guestControls = true;
      room.changed();
      await tester.pumpAndSettle();
      expect(_button(tester, find.text('Play now')).onPressed, isNotNull);
      expect(_button(tester, find.text('Play next')).onPressed, isNull);
    },
  );

  testWidgets(
    'drag targets an occurrence and a full swipe requires tapping Remove',
    (tester) async {
      final room = _Room()..addTracks();
      await _openJam(tester, room);
      final grip = _grip('third');
      final start = tester.getCenter(grip);
      final first = tester.getCenter(_grip('first'));

      final canceled = await tester.startGesture(start);
      await canceled.moveTo(first);
      await tester.pump(const Duration(milliseconds: 280));
      await canceled.cancel();
      await tester.pumpAndSettle();
      verifyNever(
        () =>
            room.jam.roomCommand(JamAction.moveEntry, data: any(named: 'data')),
      );

      final sameSlot = await tester.startGesture(start);
      await sameSlot.moveBy(const Offset(0, -20));
      await tester.pump();
      await sameSlot.moveTo(start);
      await sameSlot.up();
      await tester.pumpAndSettle();
      verifyNever(
        () =>
            room.jam.roomCommand(JamAction.moveEntry, data: any(named: 'data')),
      );

      final drag = await tester.startGesture(start);
      await drag.moveBy(const Offset(0, -20));
      await tester.pump();
      for (var y = start.dy - 30; y > first.dy - 22; y -= 12) {
        await drag.moveTo(Offset(start.dx, y));
        await tester.pump(const Duration(milliseconds: 80));
      }
      await drag.up();
      await tester.pumpAndSettle();
      verify(
        () => room.jam.roomCommand(
          JamAction.moveEntry,
          data: {
            'entryId': 'third',
            'neighborId': 'first',
            'placement': 'before',
          },
        ),
      ).called(1);

      await tester.drag(find.text('Second song'), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Remove').hitTestable(), findsOneWidget);
      expect(find.text('Second song').hitTestable(), findsOneWidget);
      verifyNever(
        () => room.jam.roomCommand(
          JamAction.removeEntry,
          data: any(named: 'data'),
        ),
      );
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      verify(
        () => room.jam.roomCommand(
          JamAction.removeEntry,
          data: {'entryId': 'second'},
        ),
      ).called(1);
      expect(find.text('Second song'), findsNothing);
      expect(find.text('Invite').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('Invite shares and copies the same link and can renew it', (
    tester,
  ) async {
    final room = _Room();
    const link = 'https://example.test/join#room=room&invite=secret';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final shared = <String>[];
    final copied = <String>[];
    messenger.setMockMethodCallHandler(jamPlatform, (call) async {
      expect(call.method, 'share');
      shared.add(call.arguments as String);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(jamPlatform, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    when(() => room.jam.shareLink(rotate: false)).thenAnswer((_) async => link);
    when(() => room.jam.shareLink(rotate: true))
        .thenAnswer((_) async => '$link-new');
    await _openJam(tester, room);
    for (final label in ['Share link', 'Copy link', 'New invite']) {
      await tester.tap(find.text('Invite'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      if (label == 'Copy link') {
        expect(find.text('Invite copied.'), findsOneWidget);
      }
    }
    expect(shared, [link, '$link-new']);
    expect(copied, [link]);
    await tester.pump(const Duration(seconds: 4));
  });
  testWidgets(
    'accessible reorder uses the same move and revocation cancels a drag',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final room = _Room()..addTracks();
      await _openJam(tester, room);
      final first = tester.getSemantics(find.text('First song'));
      final labels = first.getSemanticsData().customSemanticsActionIds!.map(
        (id) => CustomSemanticsAction.getAction(id)!.label,
      );
      expect(labels, contains('Move down'));
      expect(labels, isNot(contains('Move up')));
      first.owner!.performAction(
        first.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Move down'),
        ),
      );
      await tester.pumpAndSettle();
      verify(
        () => room.jam.roomCommand(
          JamAction.moveEntry,
          data: {
            'entryId': 'first',
            'neighborId': 'second',
            'placement': 'after',
          },
        ),
      ).called(1);

      room.host = false;
      room.guestControls = true;
      room.changed();
      await tester.pumpAndSettle();
      final grip = tester.getCenter(_grip('third'));
      final drag = await tester.startGesture(grip);
      await drag.moveBy(const Offset(0, -80));
      await tester.pump();
      room.guestControls = false;
      room.changed();
      await tester.pumpAndSettle();
      await drag.up();
      await tester.pumpAndSettle();
      verifyNever(
        () =>
            room.jam.roomCommand(JamAction.moveEntry, data: any(named: 'data')),
      );
      expect(_grip('third'), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  testWidgets('long compact queues scroll independently of Invite', (
    tester,
  ) async {
    final room = _Room()..addTracks();
    final title = List.filled(18, 'Long title').join(' ');
    room.queue.addAll([
      _song('long', title),
      for (var i = 4; i <= 24; i++) _song('song-$i', 'Song $i'),
    ]);
    await _openJam(tester, room, size: const Size(320, 640), textScale: 1.7);
    final inviteY = tester.getCenter(find.text('Invite')).dy;
    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .last;
    await tester.scrollUntilVisible(
      find.text(title),
      140,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    final visibleTitle = find.text(title).hitTestable();
    expect(visibleTitle, findsOneWidget);
    final text = tester.widget<Text>(visibleTitle);
    expect(text.semanticsLabel, title);
    expect(text.overflow, TextOverflow.ellipsis);
    final position = tester.state<ScrollableState>(scrollable).position;
    final beforeGesture = position.pixels;
    await tester.drag(visibleTitle, const Offset(-12, -80));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(beforeGesture));
    expect(find.text('Remove').hitTestable(), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Song 24'),
      160,
      scrollable: scrollable,
    );
    expect(tester.getCenter(find.text('Invite')).dy, inviteY);
    expect(find.text('Invite').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
