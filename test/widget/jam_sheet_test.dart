import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/features/jam/data/jam_chat.dart';
import 'package:musii/features/jam/data/jam_controller.dart';
import 'package:musii/features/jam/data/jam_media.dart';
import 'package:musii/features/jam/data/jam_transport.dart';
import 'package:musii/features/jam/data/jam_reactions.dart';
import 'package:musii/features/jam/domain/jam_protocol.dart';
import 'package:musii/features/jam/presentation/jam_providers.dart';
import 'package:musii/features/jam/presentation/jam_sheet.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/library/presentation/widgets/track_overflow_sheet.dart';
import 'package:musii/features/lyrics/domain/entities/lyric_model.dart';
import 'package:musii/features/lyrics/presentation/pages/lyrics_sheet.dart';
import 'package:musii/features/playback/domain/entities/playback_repository.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/playback/presentation/pages/now_playing_page.dart';
import 'package:musii/features/playback/presentation/widgets/sleep_timer_sheet.dart';
import 'package:musii/features/settings/presentation/pages/settings_page.dart';

class _Jam extends Mock implements JamController {}

class _Playback extends Mock implements PlaybackRepository {}

class _NoInlineLyrics extends InlineLyricsNotifier {
  @override
  bool build() => false;
}

const _names = ['Sudip', 'Riya', 'Arjun', 'Mira', 'Kabir'];

final _smallPhoto = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAIAAAASFvFNAAAAFUlEQVR42mPcX+DIwMDAwMDAxAADABqaAXSKNUQhAAAAAElFTkSuQmCC',
);

class _PhotoTransport extends JamTransport {
  _PhotoTransport() : super(Uri.parse('https://jam.example'));
  final stages = <String>[];
  final id = jamId();
  final reservations = <JamJson>[];
  JamJson? caption;
  Completer<void>? upload;
  bool failDownload = false;

  @override
  Future<({Uint8List bytes, String? mime})> media(
    String method,
    String path,
    JamMembership member,
    String instance, {
    JamJson? data,
    Uint8List? photo,
    String? mime,
    int? length,
    JamMediaRequest? control,
    void Function(double)? onProgress,
  }) async {
    stages.add('$method $path');
    expect(instance, 'clock');
    if (method == 'GET') {
      if (failDownload) throw const JamApiError('MEDIA_BUSY');
      return (bytes: _smallPhoto, mime: 'image/png');
    }
    if (method == 'PUT') {
      onProgress?.call(.5);
      await upload?.future;
    }
    var response = <String, Object?>{};
    if (method == 'POST' && path.isEmpty) {
      reservations.add(data!);
      response = {'id': id, 'state': 'reserved'};
    } else if (method == 'POST') {
      caption = data;
      response = {'sequence': 2};
    }
    return (
      bytes: Uint8List.fromList(utf8.encode(jsonEncode(response))),
      mime: 'application/json',
    );
  }
}

class _Room {
  _Room({
    bool chatReplies = false,
    bool chatTyping = false,
    bool chatImages = false,
    bool chatSongs = false,
    bool chatMoments = false,
  }) {
    chat.start('member-0');
    chat.connect(
      supported: true,
      supportsReplies: chatReplies,
      supportsTyping: chatTyping,
      supportsImages: chatImages,
      supportsSongs: chatSongs,
      supportsMoments: chatMoments,
    );
    chat.receive({'type': 'chat_replay', 'complete': true, 'highWater': 0});
    when(() => jam.chat).thenReturn(chat);
    when(() => jam.photos).thenReturn(photos);
    when(() => jam.reactions).thenReturn(reactions);
    when(() => jam.profiles).thenReturn(ValueNotifier(const {}));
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
    when(() => jam.activeRoomId).thenReturn('test-room');
    when(() => jam.playbackAnchor).thenAnswer((_) => jam.snapshot?.active);
    when(() => jam.currentMomentTrack)
        .thenAnswer((_) => jam.snapshot?.current?.toTrack());
    when(() => jam.positionMs).thenReturn(2000);
    when(() => jam.host).thenAnswer((_) => host);
    when(() => jam.memberId).thenAnswer((_) => host ? 'member-0' : 'member-1');
    when(() => jam.sleepTimerNow).thenReturn(10_000);
    when(() => jam.myTurn).thenAnswer((_) {
      final turn = jam.snapshot?.songTurn;
      return turn?.memberId == jam.memberId ? turn : null;
    });
    when(() => jam.claimTurnPrompt(any())).thenAnswer(
      (call) => presentedTurns.add(call.positionalArguments.single as String),
    );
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
        if (supportsReactions) 'songReactions': true,
        if (supportsReactions) 'songReactionState': reactionState,
        'canGoPrevious': canGoPrevious,
        if (supportsPlaybackModes) 'shuffle': shuffleMode,
        if (supportsPlaybackModes) 'repeatMode': repeatMode.value,
        'clearUpNext': supportsClearUpNext,
        'enqueueNext': true,
        'guestControls': guestControls,
        'permanentInviteVersion': ?permanentInviteVersion,
        if (supportsSongTurn) 'songTurn': songTurn,
        'sleepTimers': sleepTimers,
        'sleepTimerFinishesSong': true,
        'sleepTimerFinishSongOptional': sleepTimerFinishSongOptional,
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
              if (supportsSongTurn) 'songTurn': true,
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
    when(() => jam.canRetryLocalPlayback).thenReturn(false);
    when(() => jam.playbackPending(any())).thenReturn(false);
    when(() => jam.controlsPlayback).thenAnswer((_) => host || guestControls);
    when(() => jam.canChangePlaybackModes)
        .thenAnswer((_) => jam.controlsPlayback && supportsPlaybackModes);
    when(() => jam.roomCommand(any(), data: any(named: 'data')))
        .thenAnswer((call) async {
          final data = call.namedArguments[#data] as JamJson?;
          if (call.positionalArguments.first == JamAction.removeEntry) {
            queue.removeWhere((entry) => entry['entryId'] == data!['entryId']);
            changed();
          } else if (call.positionalArguments.first == JamAction.clearUpNext) {
            queue.clear();
            changed();
          } else if (call.positionalArguments.first == JamAction.setShuffle) {
            shuffleMode = data!['enabled'] as bool;
            changed();
          } else if (call.positionalArguments.first == JamAction.setRepeat) {
            repeatMode = AudioRepeatMode.fromString(data!['mode'] as String);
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
  bool supportsPlaybackModes = false;
  bool shuffleMode = false;
  AudioRepeatMode repeatMode = AudioRepeatMode.off;
  int now = DateTime.now().millisecondsSinceEpoch;
  final photoTransport = _PhotoTransport();
  late JamMediaAccess? photoAccess = (
    member: JamMembership.fromJson({
      'roomId': jamId(),
      'memberId': jamId(),
      'credential': 'A' * 43,
    }),
    instance: 'clock',
  );
  late final photos = JamMedia(
    transport: photoTransport,
    access: () => photoAccess,
    serverTime: () => now,
    recover: () {},
    revoked: () {},
  );
  final chatFrames = <JamJson>[];
  final reactionFrames = <JamJson>[];
  late final reactions = JamReactions(
    send: (frame) {
      reactionFrames.add(frame);
      return true;
    },
  );
  late final chat = JamChat(
    media: photos,
    serverTime: () => now,
    send: (frame) {
      chatFrames.add(frame);
      return true;
    },
    recover: () {},
  );
  final _updates = ValueNotifier(0);
  final _members = [0];
  bool guestControls = false;
  bool host = true;
  int? permanentInviteVersion;
  bool canGoPrevious = false;
  bool supportsSongTurn = false;
  bool supportsReactions = false;
  JamJson? reactionState;
  bool supportsClearUpNext = false;
  bool sleepTimerFinishSongOptional = false;
  JamJson? songTurn;
  final presentedTurns = <String>{};
  JamJson? current;
  final queue = <JamJson>[];
  final sleepTimers = <JamJson>[];

  void changed() => _updates.value++;

  void receiveChat(
    int sequence,
    String body, {
    JamJson? sent,
    JamJson? quote,
    JamJson? song,
    JamJson? moment,
  }) {
    chat.receive({
      'type': 'chat_message',
      'message': {
        'sequence': sequence,
        'senderId': sent == null ? 'member-1' : 'member-0',
        'senderName': 'Sudip',
        'body': body,
        'clientId': sent?['clientId'] ?? 'message-$sequence',
        'acceptedAt': DateTime.now().millisecondsSinceEpoch,
        'quote': ?quote,
        if (song != null) ...{'kind': 'song', 'song': song},
        if (moment != null) ...{'kind': 'song_moment', 'moment': moment},
      },
    });
  }

  void receivePhoto(
    int sequence, {
    String? clientId,
    String caption = '',
    int? expiresAt,
  }) {
    chat.receive({
      'type': 'chat_message',
      'message': {
        'sequence': sequence,
        'senderId': clientId == null ? 'member-1' : 'member-0',
        'senderName': clientId == null ? 'Riya' : 'Sudip',
        'body': caption,
        'kind': 'image',
        'clientId': clientId ?? 'picture-$sequence',
        'acceptedAt': now,
        'media': {
          'id': jamId(),
          'mime': 'image/png',
          'width': 3,
          'height': 2,
          'size': _smallPhoto.length,
          'expiresAt': expiresAt ?? now + 15 * 60000,
        },
      },
    });
  }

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
Finder _chatMessage(String body) => find.descendant(
  of: find.byKey(const ValueKey('jam-room-chat')),
  matching: find.text(body),
);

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
  PlaybackRepository? playback,
  AppDatabase? database,
  bool openSheet = true,
  bool disableAnimations = false,
  Brightness brightness = Brightness.dark,
  AsyncValue<TrackLyrics?>? lyrics,
  Widget? home,
  Track? playingTrack,
  bool hasLoadError = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(room._updates.dispose);
  addTearDown(room.chat.dispose);
  addTearDown(room.photos.dispose);
  addTearDown(room.photoTransport.dispose);
  addTearDown(room.reactions.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        jamControllerProvider.overrideWithValue(room.jam),
        if (database != null)
          appDatabaseProvider.overrideWithValue(database)
        else
          jamChatPreviewEnabledProvider.overrideWith((_) => Stream.value(true)),
        if (playback != null)
          playbackRepositoryProvider.overrideWithValue(playback),
        if (lyrics != null)
          resolvedLyricsProvider.overrideWith((_, _) => lyrics),
        if (playingTrack != null)
          trackLyricsProvider(playingTrack.id)
              .overrideWith((_) => Stream.value(lyrics?.value)),
        playerStateProvider.overrideWith(
          (_) => Stream.value(
            PlayerStateSnapshot(
              currentTrack: playingTrack,
              hasLoadError: hasLoadError,
            ),
          ),
        ),
        lastScrobbledTrackProvider.overrideWith((_) => Stream.value(null)),
        inlineLyricsEnabledProvider.overrideWith(_NoInlineLyrics.new),
        playbackHistoryProvider.overrideWith(
          (_) => Stream.value([
            (
              track: JamEntry.fromJson(_song('history', 'My recent song'))
                  .toTrack(),
              resumePosition: null,
            ),
          ]),
        ),
      ],
      child: CupertinoApp(
        theme: CupertinoThemeData(brightness: brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 40, bottom: 20),
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: home ?? const NowPlayingPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (openSheet) {
    await tester.tap(find.text('Jam'));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets(
    'moment composer keeps chat draft and sends a range without seeking',
    (tester) async {
      final room = _Room(chatReplies: true, chatMoments: true)..addTracks();
      await _openJam(
        tester,
        room,
        lyrics: const AsyncData(null),
        size: const Size(360, 720),
        textScale: 1.25,
        brightness: Brightness.light,
      );
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      room.receiveChat(1, 'Reply target');
      await tester.pumpAndSettle();
      await tester.longPress(_chatMessage('Reply target'));
      await tester.pumpAndSettle();
      final roomDraft = find.byWidgetPredicate(
        (widget) =>
            widget is CupertinoTextField &&
            widget.placeholder == 'Message the room…',
      );
      await tester.enterText(roomDraft, 'Chat draft');
      await tester.tap(find.bySemanticsLabel('Add attachment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share Moment'));
      await tester.pumpAndSettle();
      expect(find.text('Share a Moment'), findsOneWidget);
      await tester.tap(find.text('Segment'));
      await tester.pumpAndSettle();
      expect(find.text('Start 0:02'), findsOneWidget);
      expect(find.text('End 0:14'), findsOneWidget);
      final caption = find.byWidgetPredicate(
        (widget) =>
            widget is CupertinoTextField &&
            widget.placeholder == 'Add a message (optional)',
      );
      await tester.ensureVisible(caption);
      await tester.tap(caption);
      await tester.pumpAndSettle();
      await tester.enterText(caption, 'Range 🎵');
      await tester.pump();
      expect(
        tester.widget<CupertinoTextField>(caption).controller!.text,
        'Range 🎵',
      );
      final share = find.text('Share to Jam');
      await tester.ensureVisible(share);
      await tester.tap(share);
      await tester.pumpAndSettle();
      final frame = room.chatFrames.last;
      expect(frame['replyTo'], 1);
      expect(frame['body'], 'Range 🎵');
      final moment = frame['moment'] as JamJson;
      expect(moment['startMs'], 2000);
      expect(moment['endMs'], 14000);
      expect(moment['lyrics'], isNull);
      expect(room.chat.draft, 'Chat draft');
      expect(room.chat.quote, isNotNull);
      room.receiveChat(2, 'Range 🎵', sent: frame, moment: moment);
      await tester.pumpAndSettle();
      expect(room.chat.quote, isNull);
      expect(find.text('Share a Moment'), findsNothing);
      expect(find.text('0:02–0:14'), findsOneWidget);
      expect(find.text('Open Moment'), findsOneWidget);
      verifyNever(() => room.jam.roomCommand(any(), data: any(named: 'data')));
      room.now = room.chat.latestMessage!.expiresAt;
      room.chat.refreshExpiry();
      await tester.pumpAndSettle();
      expect(find.text('Open Moment'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'lyrics long press opens selection and shares plain lines without a timestamp',
    (tester) async {
      final room = _Room(chatMoments: true)..addTracks();
      final track = room.jam.currentMomentTrack!;
      final lyrics = TrackLyrics(
        id: 'fictional',
        trackId: track.id,
        source: LyricSource.lrclib,
        isSynchronized: false,
        rawText: 'Paper windows\nA sun in the corner\nA ladder of light\nRooftops in the rain',
      );
      await _openJam(
        tester,
        room,
        openSheet: false,
        lyrics: AsyncData(lyrics),
        playingTrack: track,
        home: LyricsSheet(track: track),
      );
      await tester.longPress(find.text('Paper windows'));
      await tester.pumpAndSettle();
      expect(find.text('Share This Line'), findsOneWidget);
      await tester.tap(find.text('Share Lyrics Image'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 5 lines selected'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Close lyrics sharing'));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Paper windows'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select Multiple Lines'));
      await tester.pumpAndSettle();
      expect(find.text('Select Lyrics'), findsOneWidget);
      await tester.tap(find.text('A sun in the corner').last);
      await tester.pumpAndSettle();
      expect(find.text('2 of 4 selected'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      final only = find.text('Share lyrics without a timestamp');
      await tester.ensureVisible(only);
      final toggle = find.descendant(
        of: find.ancestor(of: only, matching: find.byType(Row)).first,
        matching: find.byType(CupertinoSwitch),
      );
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final send = find.text('Share to Jam');
      await tester.ensureVisible(send);
      await tester.tap(send);
      await tester.pumpAndSettle();
      final moment = room.chatFrames.last['moment'] as JamJson;
      expect(moment['startMs'], isNull);
      expect((moment['lyrics'] as JamJson)['lines'], [
        'Paper windows',
        'A sun in the corner',
      ]);
      room.receiveChat(1, '', sent: room.chatFrames.last, moment: moment);
      await tester.pumpAndSettle();
      room.chat.reset();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Now Playing track menu opens a moment with timestamp and matched lyrics',
    (tester) async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final room = _Room(chatMoments: true)..addTracks();
      final track = room.jam.currentMomentTrack!;
      final lyrics = TrackLyrics(
        id: 'fictional',
        trackId: track.id,
        source: LyricSource.lrclib,
        isSynchronized: true,
        lines: const [
          LyricLine(timestampMs: 1000, text: 'Paper windows'),
          LyricLine(timestampMs: 4000, text: 'A sun in the corner'),
          LyricLine(timestampMs: 7000, text: 'A ladder of light'),
        ],
      );
      await _openJam(
        tester,
        room,
        openSheet: false,
        lyrics: AsyncData(lyrics),
        database: database,
        playingTrack: track,
        home: Consumer(
          builder: (context, ref, _) => CupertinoButton(
            onPressed: () => showTrackActionSheet(
              context: context,
              track: track,
              ref: ref,
              trackContext: TrackActionContext.nowPlaying,
            ),
            child: const Text('Open Now Playing actions'),
          ),
        ),
      );
      await tester.tap(find.text('Open Now Playing actions'));
      await tester.pumpAndSettle();
      final entry = find.text('Share Moment');
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text('0:02'), findsOneWidget);
      expect(find.text('Paper windows'), findsOneWidget);
      final include = find.byType(CupertinoSwitch);
      await tester.ensureVisible(include);
      await tester.tap(include);
      await tester.pumpAndSettle();
      expect(find.text('Paper windows'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('chat shares a song, keeps the draft, and opens track actions', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    const picker = MethodChannel('musii/jam_photos');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(picker, (_) async => false);
    addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
    final song = JamEntry.trackPayload(
      JamEntry.fromJson(_song('history', 'My recent song')).toTrack(),
    )!;
    final room = _Room(chatImages: true, chatSongs: true)..host = false;
    when(() => room.jam.prepareChatSong(any())).thenAnswer((_) async => song);
    when(() => room.jam.playChatSong(any(), next: true))
        .thenAnswer((_) async => null);
    when(() => room.jam.playChatSong(any(), next: false))
        .thenAnswer((_) async => null);
    await _openJam(tester, room, database: database);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    final draft = find.byWidgetPredicate(
      (w) => w is CupertinoTextField && w.placeholder == 'Message the room…',
    );
    await tester.enterText(draft, 'Still drafting');
    await tester.tap(find.bySemanticsLabel('Add attachment'));
    await tester.pumpAndSettle();
    expect(find.text('Photo Library'), findsOneWidget);
    await tester.tap(find.text('Share a song'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoSearchTextField), findsOneWidget);
    await tester.tap(find.text('My recent song'));
    await tester.pumpAndSettle();
    final sent = room.chatFrames.last;
    expect(sent['type'], 'chat_send');
    expect(sent['song'], song);
    expect(
      tester.widget<CupertinoTextField>(draft).controller!.text,
      'Still drafting',
    );
    room.receiveChat(1, '', sent: sent, song: song);
    await tester.pumpAndSettle();
    final next = find.text('Play Next');
    final now = find.text('Play Now');
    expect(_button(tester, next).onPressed, isNull);
    expect(_button(tester, now).onPressed, isNull);

    room.guestControls = true;
    room.changed();
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.tap(now);
    await tester.pumpAndSettle();
    verify(
      () => room.jam.playChatSong(JamEntry.trackFromPayload(song), next: true),
    ).called(1);
    verify(
      () => room.jam.playChatSong(JamEntry.trackFromPayload(song), next: false),
    ).called(1);
    expect(find.byType(TrackOverflowSheet), findsNothing);

    await tester.tap(find.text('My recent song'));
    await tester.pumpAndSettle();
    expect(find.byType(TrackOverflowSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('temporary photo controls are hidden without Worker support', (
    tester,
  ) async {
    final room = _Room();
    await _openJam(tester, room);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Attach photo'), findsNothing);
    expect(find.byType(CupertinoTextField), findsOneWidget);
  });

  testWidgets(
    'temporary photo picker dismisses, handles native errors and preserves the draft',
    (tester) async {
      final room = _Room(chatImages: true);
      const picker = MethodChannel('musii/jam_photos');
      final picks = <bool>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(picker, (call) async {
        if (call.method == 'cameraAvailable') return true;
        final camera = call.arguments['camera'] as bool;
        picks.add(camera);
        if (camera) {
          throw PlatformException(
            code: 'PHOTO_ACCESS',
            message: 'Camera access was denied.',
          );
        }
        if (picks.length == 3) {
          throw PlatformException(
            code: 'PHOTO_INVALID',
            message: 'Could not prepare this photo.',
          );
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
      await _openJam(
        tester,
        room,
        size: const Size(320, 590),
        textScale: 1.55,
        brightness: Brightness.light,
      );
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      final draft = find.byWidgetPredicate(
        (w) => w is CupertinoTextField && w.placeholder == 'Message the room…',
      );
      await tester.enterText(draft, 'Keep my draft');
      await tester.tap(find.bySemanticsLabel('Attach photo'));
      await tester.pumpAndSettle();
      expect(find.text('Photo Library'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Photo Library'), findsNothing);
      expect(
        tester.widget<CupertinoTextField>(draft).controller!.text,
        'Keep my draft',
      );
      for (final action in ['Photo Library', 'Camera', 'Photo Library']) {
        await tester.tap(find.bySemanticsLabel('Attach photo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
      }
      expect(picks, [false, true, false]);
      expect(find.text('Could not prepare this photo.'), findsOneWidget);
      expect(room.photoTransport.stages, isEmpty);
      expect(
        tester.widget<CupertinoTextField>(draft).controller!.text,
        'Keep my draft',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'temporary photo preview preserves a quote and supports progress, retry, confirmation and cancel',
    (tester) async {
      final room = _Room(chatImages: true, chatReplies: true);
      const picker = MethodChannel('musii/jam_photos');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(picker, (call) async {
        if (call.method == 'cameraAvailable') return false;
        return {
          'bytes': _smallPhoto,
          'mime': 'image/png',
          'width': 3,
          'height': 2,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
      await _openJam(tester, room);
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      room.receiveChat(1, 'Reply to this');
      await tester.pumpAndSettle();
      await tester.longPress(_chatMessage('Reply to this'));
      await tester.pumpAndSettle();
      expect(room.chat.quote?.sequence, 1);
      final draft = find.byWidgetPredicate(
        (w) => w is CupertinoTextField && w.placeholder == 'Message the room…',
      );
      final caption = find.byWidgetPredicate(
        (w) => w is CupertinoTextField && w.placeholder == 'Add a caption…',
      );
      await tester.enterText(draft, 'Text draft');
      Future<void> preview() async {
        await tester.tap(find.bySemanticsLabel('Attach photo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Photo Library'));
        await tester.pumpAndSettle();
        expect(find.text('Disappears after 15 minutes'), findsOneWidget);
      }

      await preview();
      await tester.tap(find.bySemanticsLabel('Close preview'));
      await tester.pumpAndSettle();
      expect(room.photoTransport.stages, isEmpty);
      expect(room.chat.quote?.sequence, 1);

      await preview();
      await tester.enterText(caption, '  Found one  ');
      room.photoTransport.upload = Completer<void>();
      await tester.tap(find.bySemanticsLabel('Send photo').hitTestable().last);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(room.photos.pending?.progress, .5);
      expect(room.photos.pending?.replyTo, 1);
      expect(room.chat.draft, 'Text draft');
      room.photoTransport.upload!.completeError(
        const JamApiError('MEDIA_BUSY'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Retry upload').hitTestable(), findsOneWidget);
      room.photoTransport.upload = Completer<void>();
      await tester.tap(find.text('Retry upload'));
      await tester.pump();
      expect(
        room.photoTransport.reservations
            .map((request) => request['clientId'])
            .toSet(),
        hasLength(1),
      );
      final pending = room.photos.pending!;
      room.photoTransport.upload!.complete();
      await tester.pump();
      expect(room.photoTransport.caption, {
        'caption': 'Found one',
        'replyTo': 1,
      });
      room.receivePhoto(2, clientId: pending.clientId, caption: 'Found one');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Found one'), findsOneWidget);
      expect(room.photos.pending, isNull);

      await preview();
      room.photoTransport.upload = Completer<void>();
      await tester.tap(find.bySemanticsLabel('Send photo').hitTestable().last);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(room.photos.pending?.caption, '');
      await tester.tap(find.text('Cancel upload'));
      await tester.pump();
      room.photoTransport.upload!.complete();
      await tester.pump();
      expect(room.photos.pending, isNull);
      expect(
        room.photoTransport.stages,
        contains('DELETE /${room.photoTransport.id}'),
      );
      expect(
        tester.widget<CupertinoTextField>(draft).controller!.text,
        'Text draft',
      );
      room.chat.reset();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'temporary photo replies are lightweight and the viewer closes on expiry or lost membership',
    (tester) async {
      final room = _Room(chatReplies: true, chatImages: true);
      await _openJam(tester, room);
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      final end = room.now + 5000;
      room.photoTransport.failDownload = true;
      room.receivePhoto(1, caption: 'A photo', expiresAt: end);
      await tester.pump();
      await tester.pump();
      expect(find.text('Retry photo'), findsOneWidget);
      room.photoTransport.failDownload = false;
      await tester.tap(find.text('Retry photo'));
      await tester.pump();
      await tester.longPress(_chatMessage('A photo'));
      await tester.pump();
      expect(room.chat.quote?.body, 'Photo');
      expect(room.chat.quote?.photoExpiresAt, end);
      await tester.tap(find.bySemanticsLabel('Open photo'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Close photo'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Room chat'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Open photo'));
      await tester.pumpAndSettle();
      room.now = end;
      room.chat.refreshExpiry();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Close photo'), findsNothing);
      expect(find.text('A photo'), findsNothing);
      expect(find.text('Photo expired'), findsOneWidget);
      expect(room.chat.latestMessage, isNull);

      room.receivePhoto(2);
      await tester.pump();
      await tester.pump();
      expect(room.chat.latestMessage?.previewBody, '📷 Photo');
      await tester.tap(find.bySemanticsLabel('Open photo'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Close photo'), findsOneWidget);
      room.photoAccess = null;
      room.chat.reset();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Close photo'), findsNothing);
    },
  );

  testWidgets(
    'Now Playing previews only the newest message from someone else',
    (tester) async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final room = _Room();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _openJam(tester, room, database: database, openSheet: false);

      final dismiss = find.bySemanticsLabel('Dismiss chat preview');
      final tip = find.text(
        'You can turn off chat previews in Settings → Jam.',
      );
      Finder preview(String body) =>
          find.bySemanticsLabel('Open room chat. Sudip says $body');
      void activity(int sequence, String text) => room.chat.receive({
        'type': 'chat_activity',
        'activity': {
          'sequence': sequence,
          'kind': 'presence',
          'text': text,
          'acceptedAt': DateTime.now().millisecondsSinceEpoch,
        },
      });

      activity(1, 'Maya joined the Jam');
      await tester.pumpAndSettle();
      expect(dismiss, findsNothing);
      expect(room.chat.unread, isFalse);
      room.receiveChat(1, 'The first message');
      activity(2, 'Maya left the Jam');
      await tester.pumpAndSettle();
      expect(preview('The first message'), findsOneWidget);
      expect(
        tester.getTopLeft(dismiss).dy,
        greaterThan(tester.getTopLeft(find.text('Now Playing')).dy),
      );

      room.receiveChat(2, 'My own message', sent: {'clientId': 'own'});
      await tester.pumpAndSettle();
      expect(dismiss, findsNothing);
      expect(preview('The first message'), findsNothing);

      room.receiveChat(3, 'A new message');
      await tester.pumpAndSettle();
      await tester.tap(preview('A new message'));
      await tester.pumpAndSettle();
      expect(find.text('Room chat'), findsOneWidget);
      expect(_chatMessage('A new message').hitTestable(), findsOneWidget);
      expect(find.text('Maya left the Jam').hitTestable(), findsOneWidget);
      expect(room.chat.unread, isFalse);
      Navigator.of(tester.element(find.text('Room chat'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(dismiss);
      await tester.pumpAndSettle();
      expect(dismiss, findsNothing);
      expect(tip, findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(tip, findsNothing);

      room.chat.disconnect();
      room.chat.connect(supported: true);
      room.chat.receive({
        'type': 'chat_replay',
        'complete': true,
        'highWater': 3,
      });
      await tester.pumpAndSettle();
      expect(dismiss, findsNothing);

      room.receiveChat(4, 'Another message');
      await tester.pumpAndSettle();
      await tester.fling(
        preview('Another message'),
        const Offset(-260, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(dismiss, findsNothing);
      expect(tip, findsNothing);

      final navigator = Navigator.of(
        tester.element(find.byType(NowPlayingPage)),
      );
      Future<void> openSettings() async {
        unawaited(
          navigator.push(
            CupertinoPageRoute<void>(builder: (_) => const SettingsPage()),
          ),
        );
        await tester.pumpAndSettle();
      }

      await openSettings();
      final setting = find.ancestor(
        of: find.text('Chat Previews'),
        matching: find.byType(CupertinoListTile),
      );
      final toggle = find.descendant(
        of: setting,
        matching: find.byType(CupertinoSwitch),
      );
      expect(tester.widget<CupertinoSwitch>(toggle).value, isTrue);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<CupertinoSwitch>(toggle).value, isFalse);
      navigator.pop();
      room.receiveChat(5, 'Hidden by Settings');
      await tester.pumpAndSettle();
      expect(dismiss, findsNothing);
      expect(room.chat.unread, isTrue);

      await openSettings();
      expect(tester.widget<CupertinoSwitch>(toggle).value, isFalse);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<CupertinoSwitch>(toggle).value, isTrue);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(preview('Hidden by Settings'), findsOneWidget);

      room.chat.disconnect();
      room.chat.connect(supported: true);
      room.chat.receive({
        'type': 'chat_replay',
        'complete': true,
        'highWater': 6,
        'expiredGap': true,
      });
      await tester.pumpAndSettle();
      expect(dismiss, findsNothing);

      room.chat.reset();
      when(() => room.jam.joined).thenReturn(false);
      room.changed();
      await tester.pumpAndSettle();
      expect(dismiss, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('reaction pills are accessible and optimistic for a guest', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final room = _Room()
      ..host = false
      ..addTracks()
      ..supportsReactions = true
      ..reactionState = {
        'roundId': 'round',
        'entryId': 'current',
        'selected': null,
        'version': 0,
        'counts': <String, dynamic>{},
      };
    room.reactions.sync(room.jam.snapshot!, connected: true);
    await _openJam(tester, room);
    expect(_button(tester, find.bySemanticsLabel('Pause')).onPressed, isNull);
    for (final reaction in JamReaction.values) {
      expect(find.text(reaction.emoji), findsOneWidget);
      expect(
        find.bySemanticsLabel('${reaction.label}, no reactions'),
        findsOneWidget,
      );
    }
    final love = find.text('❤️');
    expect(
      tester.getTopLeft(love).dy,
      greaterThan(tester.getBottomLeft(find.bySemanticsLabel('Pause')).dy),
    );
    expect(
      tester.getTopLeft(love).dy,
      lessThan(tester.getTopLeft(find.text('Up next')).dy),
    );
    expect(
      tester
          .getSize(
            find.ancestor(of: love, matching: find.byType(CupertinoButton)),
          )
          .height,
      greaterThanOrEqualTo(44),
    );
    await tester.tap(love);
    await tester.pump();
    final selected = find.bySemanticsLabel('Love, 1 reaction');
    expect(selected, findsOneWidget);
    expect(
      tester
          .getSemantics(selected)
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    expect(
      tester
          .getSemantics(selected)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    final decoration =
        tester
                .widget<Container>(
                  find
                      .ancestor(of: love, matching: find.byType(Container))
                      .first,
                )
                .decoration
            as BoxDecoration;
    expect((decoration.border! as Border).top.width, 1.5);

    await tester.tap(find.text('🔥'));
    await tester.pump();
    expect(find.bySemanticsLabel('Love, no reactions'), findsOneWidget);
    expect(find.bySemanticsLabel('Banger, 1 reaction'), findsOneWidget);
    final sent = room.reactionFrames.single;
    expect(sent['reaction'], 'love');
    room.reactions.receive({
      'type': 'song_reaction_error',
      'commandId': sent['commandId'],
      'code': 'REACTION_RATE_LIMITED',
    });
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Banger, no reactions'), findsOneWidget);
    expect(room.reactionFrames, hasLength(1));

    room.reactions.disconnect();
    await tester.pump();
    expect(_button(tester, love).onPressed, isNull);
    room.reactionState = {
      ...room.reactionState!,
      'counts': {'love': 2},
      'selected': 'love',
      'version': 1,
    };
    room.reactions.sync(room.jam.snapshot!, connected: true);
    await tester.pump();
    expect(find.bySemanticsLabel('Love, 2 reactions'), findsOneWidget);
    expect(find.textContaining('reacted'), findsNothing);
    await tester.tap(love);
    await tester.pump();
    expect(room.reactionFrames.last['reaction'], isNull);
    expect(find.bySemanticsLabel('Love, 1 reaction'), findsOneWidget);
    room.reactionState = {
      ...room.reactionState!,
      'roundId': 'new-round',
      'counts': <String, dynamic>{},
      'selected': null,
      'version': 0,
    };
    room.reactions.sync(room.jam.snapshot!, connected: true);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Love, no reactions'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets(
    'reaction flashes overlap avatars and expire without moving Up next',
    (tester) async {
      final room = _Room()
        ..addTracks()
        ..fill()
        ..supportsReactions = true
        ..reactionState = {
          'roundId': 'round',
          'entryId': 'current',
          'selected': null,
          'version': 0,
          'counts': <String, dynamic>{},
        };
      room.reactions.sync(room.jam.snapshot!, connected: true);
      await _openJam(tester, room);
      final upNext = tester.getTopLeft(find.text('Up next'));
      Finder badge(int member) =>
          find.byKey(ValueKey('jam-reaction-badge-member-$member'));
      double opacity(Finder finder) =>
          tester.widget<AnimatedOpacity>(finder).opacity;
      final feedback = find.byKey(const ValueKey('jam-reaction-feedback'));
      void react(int member, String name, String? reaction) {
        room.reactions.receive({
          'type': 'song_reaction_state',
          ...room.reactionState!,
          'counts': {'love': 1},
          'change': {
            'memberId': 'member-$member',
            'displayName': name,
            'reaction': reaction,
          },
        });
      }

      react(1, 'Riya', 'love');
      react(2, 'Arjun', 'fire');
      await tester.pump();
      expect(opacity(badge(1)), 1);
      expect(opacity(badge(2)), 1);
      expect(find.text('Arjun reacted 🔥'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Up next')), upNext);
      expect(room.chat.unread, isFalse);

      await tester.pump(const Duration(seconds: 2));
      react(1, 'Riya', 'chill');
      react(2, 'Arjun', null);
      await tester.pump();
      expect(opacity(badge(2)), 0);
      expect(find.text('Riya reacted 😴'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(opacity(badge(1)), 1);
      await tester.pump(const Duration(seconds: 1));
      expect(opacity(badge(1)), 0);
      expect(opacity(feedback), 0);
      expect(tester.getTopLeft(find.text('Up next')), upNext);

      react(1, 'Riya', 'love');
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Done'));
      await tester.pumpAndSettle();
      react(1, 'Riya', 'love');
      await tester.tap(find.text('Jam'));
      await tester.pumpAndSettle();
      expect(opacity(badge(1)), 0);
      expect(opacity(feedback), 0);
    },
  );

  testWidgets(
    'older Workers hide reactions and supported empty rooms disable them at large text sizes',
    (tester) async {
      final room = _Room();
      await _openJam(tester, room, size: const Size(320, 640), textScale: 2);
      expect(find.text('❤️'), findsNothing);
      room.supportsReactions = true;
      room.changed();
      room.reactions.sync(room.jam.snapshot!, connected: true);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, -220),
      );
      await tester.pumpAndSettle();
      for (final reaction in JamReaction.values) {
        final emoji = find.text(reaction.emoji);
        expect(emoji, findsOneWidget);
        expect(_button(tester, emoji).onPressed, isNull);
      }
      expect(tester.takeException(), isNull);
    },
  );

  setUpAll(() {
    registerFallbackValue(() {});
    registerFallbackValue(JamAction.play);
    registerFallbackValue(
      JamEntry.fromJson(_song('fallback', 'Fallback')).toTrack(),
    );
  });

  testWidgets('the host sees a guest’s countdown in Jam and Now Playing', (
    tester,
  ) async {
    final room = _Room()
      ..fill()
      ..sleepTimers.add({
        'memberId': 'member-1',
        'minutes': 5,
        'endsAtServerMs': 50_000,
      });
    await _openJam(tester, room);
    final countdown = find.text('Riya leaves in 0:40', findRichText: true);
    expect(
      ModalRoute.of(tester.element(countdown.hitTestable())),
      isA<CupertinoSheetRoute<void>>(),
    );
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pumpAndSettle();
    expect(countdown.hitTestable(), findsOneWidget);
    room.sleepTimers.clear();
    room.changed();
    await tester.pumpAndSettle();
    expect(countdown, findsNothing);
  });

  testWidgets('the Jam sleep timer scrolls and sends the updated handoff', (
    tester,
  ) async {
    final room = _Room()
      ..fill()
      ..sleepTimers.add({
        'memberId': 'member-0',
        'minutes': 15,
        'endsAtServerMs': 910_000,
        'successorId': 'member-1',
      });
    when(() => room.jam.mySleepTimer)
        .thenAnswer((_) => room.jam.snapshot!.sleepTimers.single);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 560);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(room._updates.dispose);
    addTearDown(room.chat.dispose);
    addTearDown(room.reactions.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: CupertinoApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Center(
              child: CupertinoButton(
                onPressed: () => showSleepTimerSheet(context, jam: room.jam),
                child: const Text('Open timer'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open timer'));
    await tester.pumpAndSettle();
    final finishSwitch = find.byType(CupertinoSwitch);
    expect(tester.widget<CupertinoSwitch>(finishSwitch).onChanged, isNull);
    expect(find.text('15:00').hitTestable(), findsOneWidget);
    when(() => room.jam.sleepTimerNow).thenReturn(11_000);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('14:59').hitTestable(), findsOneWidget);

    room.sleepTimerFinishSongOptional = true;
    room.changed();
    await tester.pumpAndSettle();
    await tester.ensureVisible(finishSwitch);
    await tester.tap(finishSwitch);
    final save = find.text('Schedule Handoff');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    verify(
      () => room.jam.roomCommand(
        JamAction.setSleepTimer,
        data: {
          'minutes': 15,
          'finishCurrentSong': false,
          'successorId': 'member-1',
        },
      ),
    ).called(1);
    expect(find.text('Sleep Timer'), findsNothing);
  });

  testWidgets('Play starts the queue from an empty local player', (
    tester,
  ) async {
    final room = _Room();
    final playback = _Playback();
    when(() => playback.resume()).thenAnswer((_) async {});
    await _openJam(tester, room, playback: playback);
    final play = find.bySemanticsLabel('Play');
    expect(_button(tester, play).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pumpAndSettle();
    expect(_button(tester, play).onPressed, isNull);

    room.queue.add(_song('first', 'Queued song'));
    room.changed();
    await tester.pumpAndSettle();
    expect(_button(tester, play).onPressed, isNotNull);
    await tester.tap(play);
    await tester.pumpAndSettle();
    verify(() => playback.resume()).called(1);

    await tester.tap(find.text('Jam'));
    await tester.pumpAndSettle();
    final sheetPlay = play.hitTestable();
    expect(_button(tester, sheetPlay).onPressed, isNotNull);
    await tester.tap(sheetPlay);
    await tester.pumpAndSettle();
    verify(() => room.jam.roomCommand(JamAction.play)).called(1);
  });

  testWidgets('Now Playing allows a guest to retry failed local audio', (
    tester,
  ) async {
    final room = _Room()
      ..host = false
      ..current = _song('first', 'Current song');
    when(() => room.jam.canRetryLocalPlayback).thenReturn(true);
    final playback = _Playback();
    when(() => playback.resume()).thenAnswer((_) async {});
    await _openJam(
      tester,
      room,
      playback: playback,
      openSheet: false,
      disableAnimations: true,
      playingTrack: JamEntry.fromJson(room.current!).toTrack(),
      hasLoadError: true,
    );

    final play = find.bySemanticsLabel('Play');
    expect(
      find.text('Couldn’t start playback. Tap Play to retry.'),
      findsOneWidget,
    );
    expect(_button(tester, play).onPressed, isNotNull);
    await tester.tap(play);
    verify(() => playback.resume()).called(1);
    verifyNever(() => room.jam.roomCommand(JamAction.play));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Clear Up Next removes the waiting songs for a queue editor', (
    tester,
  ) async {
    final room = _Room()
      ..addTracks()
      ..supportsClearUpNext = true
      ..host = false;
    await _openJam(tester, room);
    final clear = find.widgetWithText(CupertinoButton, 'Clear Up Next');
    expect(clear, findsNothing);
    room.guestControls = true;
    room.changed();
    await tester.pumpAndSettle();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    verify(() => room.jam.roomCommand(JamAction.clearUpNext)).called(1);
    expect(find.text('Current song'), findsOneWidget);
    expect(find.text('First song'), findsNothing);
    expect(find.text('Second song'), findsNothing);
    expect(find.text('Third song'), findsNothing);
    expect(clear, findsNothing);
  });

  testWidgets(
    'Song Turn prompts only on Jam, defers, and invalidates an open picker',
    (tester) async {
      final room = _Room()
        ..supportsSongTurn = true
        ..host = false
        ..guestControls = true
        ..fill();
      when(
        () => room.jam.songTurnCommand(
          JamAction.pickTurn,
          assignmentId: 'first-turn',
          track: any<Track>(named: 'track'),
        ),
      ).thenAnswer((_) async => 'TURN_TRANSITION');
      await _openJam(tester, room);
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      room.songTurn = {'assignmentId': 'first-turn', 'memberId': 'member-1'};
      room.changed();
      await tester.pumpAndSettle();
      expect(find.text('You’re up!'), findsNothing);
      expect(room.presentedTurns, isEmpty);
      await tester.tap(find.bySemanticsLabel('Close chat'));
      await tester.pumpAndSettle();
      expect(find.text('You’re up!'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Your turn to pick'), findsOneWidget);
      expect(find.text('Pass my turn'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jam'));
      await tester.pumpAndSettle();
      expect(find.text('You’re up!'), findsNothing);
      await tester.tap(find.text('Choose a song'));
      await tester.pumpAndSettle();
      expect(find.text('Recently played'), findsOneWidget);
      await tester.tap(find.text('My recent song'));
      await tester.pumpAndSettle();
      expect(
        find.text('Playback is changing. Try again in a moment.'),
        findsOneWidget,
      );
      expect(find.text('My recent song'), findsOneWidget);
      room.guestControls = false;
      room.songTurn = null;
      room.changed();
      await tester.pumpAndSettle();
      expect(find.text('Recently played'), findsNothing);
      expect(find.text('Your turn to pick'), findsNothing);
      expect(find.text('You’re up!'), findsNothing);
    },
  );

  testWidgets(
    'host gates Song Turn with the existing setting and sees queue credits',
    (tester) async {
      final room = _Room()
        ..supportsSongTurn = true
        ..fill();
      room.queue.add({
        ..._song('credited', 'A credited song'),
        'addedBy': {'memberId': 'member-2', 'displayName': 'Arjun'},
        'pickedBy': {'memberId': 'member-3', 'displayName': 'Mira'},
      });
      await _openJam(tester, room, textScale: 1.35);
      await tester.tap(find.text('Song Turn'));
      await tester.pumpAndSettle();
      expect(find.text('Turn on guest playback control?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => room.jam.setGuestControls(true));
      await tester.tap(find.text('Song Turn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      verify(() => room.jam.setGuestControls(true)).called(1);
      expect(find.text('Who should pick the next song?'), findsOneWidget);
      final panel = find.byWidgetPredicate(
        (widget) =>
            widget is CupertinoButton &&
            widget.key == const ValueKey('member-0'),
      );
      expect(panel, findsNothing);
      await tester.tap(find.bySemanticsLabel('Close Give a turn'));
      await tester.pumpAndSettle();
      expect(find.text('Added by Arjun'), findsOneWidget);
      expect(find.text('Picked by Mira'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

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
    expect(find.text('5 of 5 participants'), findsOneWidget);
    final participantYs = List.generate(
      _names.length,
      (index) => tester.getCenter(find.byKey(ValueKey('member-$index'))).dy,
    );
    expect(participantYs.toSet(), hasLength(1));
    expect(_button(tester, find.text('Invite')).onPressed, isNull);
    expect(find.text('Chat').hitTestable(), findsOneWidget);
    await tester.drag(
      find.byKey(const PageStorageKey('jam-participants')),
      const Offset(-570, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kabir').hitTestable(), findsOneWidget);
    await tester.drag(
      find.byKey(const PageStorageKey('jam-participants')),
      const Offset(570, 0),
    );
    await tester.pumpAndSettle();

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
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(endJam);
      await tester.pumpAndSettle();
      expect(find.text('End Jam?'), findsOneWidget);
    },
  );

  testWidgets(
    'Room chat preserves queue, read position and draft across sheets',
    (tester) async {
      final room = _Room()..fill();
      room.queue.addAll([
        for (var i = 1; i <= 16; i++) _song('entry-$i', 'Queue song $i'),
      ]);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _openJam(tester, room, size: const Size(360, 690), textScale: 1.6);
      final queueScroll = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Queue song 8'),
        180,
        scrollable: queueScroll,
      );
      final queuePosition = tester.state<ScrollableState>(queueScroll).position;
      final queueOffset = queuePosition.pixels;
      final invite = find.ancestor(
        of: find.text('Invite'),
        matching: find.byType(CupertinoButton),
      );
      final chat = find.ancestor(
        of: find.text('Chat'),
        matching: find.byType(CupertinoButton),
      );
      expect(tester.getSize(invite).width, tester.getSize(chat).width);
      expect(tester.getCenter(invite).dy, tester.getCenter(chat).dy);
      for (var i = 1; i <= 18; i++) {
        room.receiveChat(i, 'A message from Sudip number $i');
      }
      await tester.pump();
      expect(find.bySemanticsLabel('Chat, unread messages'), findsOneWidget);
      await tester.tap(chat);
      await tester.pumpAndSettle();
      expect(find.text('Room chat'), findsOneWidget);
      expect(find.text('5 participants'), findsOneWidget);
      expect(
        find.text('A message from Sudip number 18').hitTestable(),
        findsOneWidget,
      );
      expect(room.chat.unread, isFalse);
      final history = find.byWidgetPredicate(
        (widget) => widget is CustomScrollView && widget.anchor == 1,
      );
      await tester.drag(history, const Offset(0, 280));
      await tester.pumpAndSettle();
      final scroll = tester.widget<CustomScrollView>(history).controller!;
      final position = scroll.offset;
      expect(position, lessThan(-36));
      room.receiveChat(19, '<b>Another message</b>');
      await tester.pumpAndSettle();
      expect(scroll.offset, position);
      await tester.tap(find.text('New messages'));
      await tester.pumpAndSettle();
      expect(find.text('<b>Another message</b>').hitTestable(), findsOneWidget);
      expect(room.chat.unread, isFalse);

      final composer = find.byType(CupertinoTextField);
      await tester.enterText(composer, '   ');
      expect(_button(tester, find.bySemanticsLabel('Send')).onPressed, isNull);
      await tester.enterText(composer, 'my unsent draft');
      tester.view.viewInsets = const FakeViewPadding(bottom: 270);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Close chat').hitTestable(), findsOneWidget);
      expect(find.bySemanticsLabel('Send').hitTestable(), findsOneWidget);
      expect(history.hitTestable(), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Close chat'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.text('Room chat'), findsNothing);
      expect(queuePosition.pixels, queueOffset);
      expect(_button(tester, find.text('Chat')).focusNode?.hasFocus, isTrue);
      await tester.tap(chat);
      await tester.pumpAndSettle();
      expect(find.text('my unsent draft'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pumpAndSettle();
      expect(room.chat.pending?.sending, isTrue);
      expect(find.text('Sending…'), findsOneWidget);
      final sent = room.chatFrames.last;
      room.chat.disconnect();
      await tester.pumpAndSettle();
      expect(find.text('Reconnecting…'), findsOneWidget);
      expect(_button(tester, find.text('Retry send')).onPressed, isNull);
      room.chat.connect(supported: true);
      expect(room.chatFrames.last, {'type': 'chat_sync', 'after': 19});
      room.chat.receive({
        'type': 'chat_replay',
        'complete': true,
        'highWater': 19,
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry send'));
      await tester.pumpAndSettle();
      expect(room.chatFrames.last, sent);
      room.receiveChat(20, sent['body'] as String, sent: sent);
      await tester.pumpAndSettle();
      expect(find.text('my unsent draft'), findsOneWidget);
      expect(find.text('Sending…'), findsNothing);
      expect(room.chat.unread, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      verifyNever(() => room.jam.leave());
    },
  );
  testWidgets(
    'Room chat groups typing avatars and expires the dots without adding unread messages',
    (tester) async {
      final room = _Room(chatTyping: true)..fill();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _openJam(tester, room, disableAnimations: true);
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      void typing(String id) => room.chat.receive({
        'type': 'chat_typing',
        'memberId': id,
        'active': true,
      });

      typing('member-1');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Riya is typing'), findsOneWidget);
      typing('member-2');
      typing('member-0');
      await tester.pumpAndSettle();
      final indicator = find.byKey(const ValueKey('jam-chat-typing'));
      expect(
        find.bySemanticsLabel('Riya and Arjun are typing'),
        findsOneWidget,
      );
      expect(
        find.descendant(of: indicator, matching: find.byType(JamMemberAvatar)),
        findsNWidgets(2),
      );
      expect(room.chat.unread, isFalse);
      expect(room.chat.preview, isNull);
      expect(room.chat.messageCount, 0);
      await tester.pump(const Duration(seconds: 7));
      expect(indicator, findsNothing);

      final draft = find.byType(CupertinoTextField);
      Iterable<Object?> signals() => room.chatFrames
          .where((frame) => frame['type'] == 'chat_typing')
          .map((frame) => frame['active']);
      await tester.enterText(draft, ' ');
      expect(signals(), isEmpty);
      await tester.enterText(draft, 'a');
      await tester.enterText(draft, 'ab');
      expect(signals(), [true]);
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.enterText(draft, 'abc');
      expect(signals(), [true, true]);
      await tester.pump(const Duration(seconds: 3));
      expect(signals(), [true, true]);
      await tester.pump(const Duration(seconds: 1));
      expect(signals(), [true, true, false]);
      await tester.enterText(draft, 'abcd');
      await tester.tap(find.bySemanticsLabel('Close chat'));
      await tester.pumpAndSettle();
      expect(signals(), [true, true, false, true, false]);
      expect(room.chat.draft, 'abcd');
    },
  );

  testWidgets(
    'Room chat keeps the Android keyboard open while quoting and sending',
    (tester) async {
      final room = _Room(chatReplies: true)..receiveChat(1, 'Play this next?');
      await _openJam(tester, room, size: const Size(360, 690), textScale: 1.6);
      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();

      final composer = find.byType(CupertinoTextField);
      final message = _chatMessage('Play this next?');
      final preview = find.text('Replying to Sudip');
      await tester.tap(composer);
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 270);
      addTearDown(tester.view.resetViewInsets);
      tester.testTextInput.enterText('Yes, please');
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      final inputLog = tester.testTextInput.log;
      inputLog.clear();

      await tester.drag(message, const Offset(100, 0));
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget);
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.tap(find.bySemanticsLabel('Cancel quote'));
      await tester.pumpAndSettle();
      expect(preview, findsNothing);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.drag(message, const Offset(100, 0));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pumpAndSettle();
      final sent = room.chatFrames.last;
      expect(sent['replyTo'], 1);
      expect(sent['body'], 'Yes, please');
      expect(preview, findsNothing);
      expect(tester.testTextInput.isVisible, isTrue);
      room.receiveChat(
        2,
        'Yes, please',
        sent: sent,
        quote: {
          'sequence': 1,
          'senderName': 'Sudip',
          'body': 'Play this next?',
        },
      );
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      expect(
        inputLog.where(
          (call) =>
              call.method == 'TextInput.hide' ||
              call.method == 'TextInput.clearClient',
        ),
        isEmpty,
      );
      tester.testTextInput.enterText('Another message');
      await tester.pump();
      expect(room.chat.draft, 'Another message');
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets('Swipe to quote keeps the draft and retries the same reply', (
    tester,
  ) async {
    final room = _Room(chatReplies: true)..receiveChat(1, 'Play this next?');
    await _openJam(tester, room, size: const Size(360, 690), textScale: 1.6);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    final message = _chatMessage('Play this next?');
    final preview = find.text('Replying to Sudip');
    final composer = find.byType(CupertinoTextField);
    await tester.enterText(composer, 'Yes, please');

    await tester.drag(message, const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(preview, findsNothing);
    await tester.longPress(message);
    await tester.pumpAndSettle();
    expect(preview, findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancel quote'));
    await tester.pumpAndSettle();
    expect(preview, findsNothing);
    expect(find.text('Yes, please'), findsOneWidget);

    await tester.drag(message, const Offset(100, 0));
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(preview.hitTestable(), findsOneWidget);
    expect(message, findsNWidgets(2));
    await tester.tap(find.bySemanticsLabel('Close chat'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(preview, findsOneWidget);
    expect(find.text('Yes, please'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    final sent = room.chatFrames.last;
    expect(sent['replyTo'], 1);
    expect(sent['body'], 'Yes, please');
    expect(preview, findsNothing);
    expect(message, findsNWidgets(2));

    room.chat.disconnect();
    room.chat.connect(supported: true, supportsReplies: true);
    room.chat.receive({
      'type': 'chat_replay',
      'complete': true,
      'highWater': 1,
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry send'));
    await tester.pumpAndSettle();
    expect(room.chatFrames.last, sent);
    room.receiveChat(
      2,
      'Yes, please',
      sent: sent,
      quote: {'sequence': 1, 'senderName': 'Sudip', 'body': 'Play this next?'},
    );
    await tester.pumpAndSettle();
    expect(room.chat.pending, isNull);
    expect(message, findsNWidgets(2));
    expect(find.text('Yes, please'), findsOneWidget);
  });

  testWidgets(
    'Now Playing enables room shuffle and repeat for a compatible host',
    (tester) async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final room = _Room()..addTracks();
      final playback = _Playback();
      when(() => playback.toggleShuffle()).thenAnswer((_) async {});
      when(() => playback.cycleRepeatMode()).thenAnswer((_) async {});
      await _openJam(
        tester,
        room,
        database: database,
        playback: playback,
        playingTrack: JamEntry.fromJson(room.current!).toTrack(),
        openSheet: false,
      );
      final shuffle = find.byIcon(CupertinoIcons.shuffle);
      final repeat = find.byIcon(CupertinoIcons.repeat);
      expect(_button(tester, shuffle).onPressed, isNull);
      expect(_button(tester, repeat).onPressed, isNull);
      room.supportsPlaybackModes = true;
      room.changed();
      await tester.pumpAndSettle();
      await tester.ensureVisible(shuffle);
      await tester.tap(shuffle);
      await tester.tap(repeat);
      verify(() => playback.toggleShuffle()).called(1);
      verify(() => playback.cycleRepeatMode()).called(1);

      room.host = false;
      room.changed();
      await tester.pumpAndSettle();
      expect(_button(tester, shuffle).onPressed, isNull);
      expect(_button(tester, repeat).onPressed, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Jam transport shows confirmed shuffle and repeat for permitted controllers',
    (tester) async {
      final room = _Room()
        ..addTracks()
        ..supportsPlaybackModes = true
        ..host = false;
      await _openJam(tester, room, size: const Size(320, 740));
      final transport = find.byKey(const ValueKey('jam-transport'));
      Finder modeLabel(String label) => find.descendant(
        of: transport,
        matching: find.bySemanticsLabel(label),
      );
      final shuffle = modeLabel('Shuffle off');
      final repeat = modeLabel('Repeat off');
      final shuffleButton = find.descendant(
        of: shuffle,
        matching: find.byType(CupertinoButton),
      );
      expect(tester.widget<CupertinoButton>(shuffleButton).onPressed, isNull);
      expect(
        find.descendant(
          of: repeat,
          matching: find.byIcon(CupertinoIcons.repeat),
        ),
        findsOneWidget,
      );
      room.guestControls = true;
      room.changed();
      await tester.pumpAndSettle();

      await tester.tap(shuffle);
      await tester.pumpAndSettle();
      expect(modeLabel('Shuffle on'), findsOneWidget);
      verify(
        () =>
            room.jam.roomCommand(JamAction.setShuffle, data: {'enabled': true}),
      ).called(1);
      await tester.tap(repeat);
      await tester.pumpAndSettle();
      await tester.tap(modeLabel('Repeat all'));
      await tester.pumpAndSettle();
      expect(find.byIcon(CupertinoIcons.repeat_1), findsOneWidget);
      await tester.tap(modeLabel('Repeat one'));
      await tester.pumpAndSettle();
      expect(repeat, findsOneWidget);
      verifyInOrder([
        () => room.jam.roomCommand(JamAction.setRepeat, data: {'mode': 'all'}),
        () => room.jam.roomCommand(JamAction.setRepeat, data: {'mode': 'one'}),
        () => room.jam.roomCommand(JamAction.setRepeat, data: {'mode': 'off'}),
      ]);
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
      room.receiveChat(1, 'A message during a queue drag');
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
    await tester.tap(find.text('Invite'));
    await tester.pumpAndSettle();
    expect(find.text('Permanent'), findsNothing);
    await tester.tap(find.text('Share invite link'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(CupertinoIcons.doc_on_doc));
    await tester.pumpAndSettle();
    expect(find.text('Invite copied.'), findsOneWidget);
    await tester.tap(find.text('New invite'));
    await tester.pumpAndSettle();
    expect(shared, [link, '$link-new']);
    expect(copied, [link]);
  });

  testWidgets('the permanent tab shares, copies and resets the room link', (
    tester,
  ) async {
    final room = _Room()..permanentInviteVersion = 1;
    const temporary = 'https://example.test/join#room=room&invite=temporary';
    const original = 'https://example.test/join#room=room&invite=permanent';
    const replacement = '$original-new';
    var permanent = original;
    final shared = <String>[];
    final copied = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(jamPlatform, (call) async {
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
    when(() => room.jam.shareLink()).thenAnswer((_) async => temporary);
    when(() => room.jam.shareLink(kind: JamInviteKind.permanent))
        .thenAnswer((_) async => permanent);
    when(() => room.jam.shareLink(kind: JamInviteKind.permanent, rotate: true))
        .thenAnswer((_) async {
          permanent = replacement;
          room.permanentInviteVersion = 2;
          room.changed();
          return replacement;
        });
    await _openJam(tester, room);
    await tester.tap(find.text('Invite'));
    await tester.pumpAndSettle();
    expect(find.text('Temporary link'), findsOneWidget);
    await tester.tap(find.text('Permanent'));
    await tester.pumpAndSettle();
    expect(find.text('Until the Jam ends'), findsOneWidget);
    expect(find.text('example.test/join…'), findsOneWidget);
    expect(find.text(original), findsNothing);
    await tester.tap(find.text('Share invite link'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset permanent link'));
    await tester.pumpAndSettle();
    expect(find.text('Permanent link reset.'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.doc_on_doc));
    await tester.pumpAndSettle();
    expect(shared, [original]);
    expect(copied, [replacement]);
    room.host = false;
    room.changed();
    await tester.pumpAndSettle();
    expect(find.text('Reset permanent link'), findsNothing);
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
        .first;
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
