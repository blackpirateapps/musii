import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:musii/features/youtube_music/data/youtube_music_account_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_playback_history.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_account.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('musii/youtube_music_history_test');
  const videoId = 'dQw4w9WgXcQ';
  const tracking = {
    'playback': 'https://s.youtube.com/api/stats/playback',
    'watchtime': 'https://s.youtube.com/api/stats/watchtime',
    'atr': 'https://s.youtube.com/api/stats/atr',
  };

  test('history is off by default and the preference persists', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final settings = SettingsRepositoryImpl(database: database);
    expect(await settings.getYouTubeMusicHistoryEnabled(), isFalse);
    await settings.setYouTubeMusicHistoryEnabled(true);
    final restored = SettingsRepositoryImpl(database: database);
    expect(await restored.getYouTubeMusicHistoryEnabled(), isTrue);
    await restored.setYouTubeMusicHistoryEnabled(false);
    expect(await settings.getYouTubeMusicHistoryEnabled(), isFalse);
  });

  test(
    'background playback follows history settings without a widget listener',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      const client = YouTubeMusicClient(channel);
      final accounts = YouTubeMusicAccountRepository(
        InMemoryCredentialStore({
          'youtube_music_session':
              '{"name":"Listener","cookie":"SAPISID=fixture"}',
        }),
        client,
      );
      final container = ProviderContainer.test(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          youtubeMusicClientProvider.overrideWithValue(client),
          youtubeMusicAccountRepositoryProvider.overrideWithValue(accounts),
        ],
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'getPlaybackTracking' ? tracking : {};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final history = container.read(youtubeMusicPlaybackHistoryProvider);
      await container.read(youtubeMusicHistoryEnabledProvider.future);

      Future<void> finishShortTrack() async {
        history.update(
          videoId,
          playing: true,
          position: Duration.zero,
          speed: 1,
        );
        history.update(
          videoId,
          playing: false,
          position: const Duration(milliseconds: 100),
          speed: 1,
        );
        history.endSession(completed: true);
        await Future<void>.delayed(Duration.zero);
      }

      await finishShortTrack();
      expect(calls, isEmpty);

      final settings = container.read(
        youtubeMusicHistoryEnabledProvider.notifier,
      );
      await settings.setEnabled(true);
      await container.read(youtubeMusicAccountProvider.future);
      await container.pump();
      await finishShortTrack();
      expect(calls.map((call) => call.method), [
        'getPlaybackTracking',
        'reportPlayback',
        'reportPlayback',
        'reportPlayback',
      ]);
      expect((calls.first.arguments as Map)['cookie'], 'SAPISID=fixture');

      calls.clear();
      await settings.setEnabled(false);
      await container.pump();
      await finishShortTrack();
      expect(calls, isEmpty);
    },
  );

  group('playback history', () {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const account = YouTubeMusicAccount('Music account');
    late YouTubeMusicPlaybackHistory history;
    late Duration elapsed;
    late List<YouTubeMusicAccount> expired;
    late List<MethodCall> calls;
    late FutureOr<Object?> Function(MethodCall) reply;

    Object? success(MethodCall call) =>
        call.method == 'getPlaybackTracking' ? tracking : {};

    setUp(() {
      elapsed = Duration.zero;
      expired = [];
      calls = [];
      reply = success;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return reply(call);
      });
      history = YouTubeMusicPlaybackHistory(
        const YouTubeMusicClient(channel),
        cookieFor: (account) => account.name,
        onAuthenticationFailure: expired.add,
        elapsed: () => elapsed,
      );
    });
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    void sample(
      int milliseconds,
      int position, {
      bool playing = true,
      String? id = videoId,
    }) {
      elapsed = Duration(milliseconds: milliseconds);
      history.update(
        id,
        playing: playing,
        position: Duration(milliseconds: position),
        speed: 1,
      );
    }

    Future<void> drainRequests() => Future<void>.delayed(Duration.zero);

    test(
      'sends played ranges, reuses the nonce and reports the tail',
      () async {
        sample(0, 0);
        sample(9000, 9000);
        await drainRequests();
        expect(calls, isEmpty);
        history.configure(account);
        sample(10000, 0, id: null);
        sample(19000, 9000, id: null);
        expect(calls, isEmpty);

        sample(20000, 0);
        sample(22000, 2000, playing: false);
        sample(50000, 2000);
        sample(50100, 90000); // Position jump before the seek notification.
        sample(53100, 93000);
        await drainRequests();
        expect(calls.map((c) => c.method), [
          'getPlaybackTracking',
          'reportPlayback',
          'reportPlayback',
          'reportPlayback',
        ]);
        final nonce = (calls.first.arguments as Map)['nonce'];
        expect(nonce, matches(r'^[A-Za-z0-9_-]{16}$'));
        expect((calls.first.arguments as Map)['videoId'], videoId);
        expect((calls[2].arguments as Map)['start'], '0.000,90.000');
        expect((calls[2].arguments as Map)['end'], '2.000,93.000');
        expect((calls[3].arguments as Map)['kind'], 'atr');

        sample(73100, 113000);
        await drainRequests();
        expect((calls[4].arguments as Map)['end'], '113.000');
        sample(74600, 114500, playing: false);
        history.endSession(completed: true);
        await drainRequests();
        expect((calls[5].arguments as Map)['start'], '113.000');
        expect((calls[5].arguments as Map)['end'], '114.500');
        expect(calls, hasLength(6));
        for (final call in calls) {
          expect((call.arguments as Map)['nonce'], nonce);
          expect((call.arguments as Map)['cookie'], account.name);
        }
      },
    );

    test(
      'disabling history discards an outstanding lookup after re-enabling',
      () async {
        final lookup = Completer<Object?>();
        reply = (_) => lookup.future;
        history.configure(account);
        sample(0, 0);
        sample(5000, 5000);
        await drainRequests();
        expect(calls.single.method, 'getPlaybackTracking');

        history.configure(null);
        history.configure(account);
        lookup.complete(tracking);
        await drainRequests();
        expect(calls, hasLength(1));
        reply = success;
        sample(6000, 6000);
        sample(11000, 11000);
        await drainRequests();
        expect((calls[3].arguments as Map)['start'], '6.000');
        expect((calls[3].arguments as Map)['end'], '11.000');
      },
    );

    test(
      'reports authentication rejection only for the configured account',
      () async {
        final lookup = Completer<Object?>();
        reply = (_) => lookup.future;
        history.configure(account);
        sample(0, 0);
        sample(5000, 5000);
        await drainRequests();

        const replacement = YouTubeMusicAccount('Replacement');
        history.configure(replacement);
        lookup.completeError(PlatformException(code: 'authentication'));
        await drainRequests();
        expect(expired, isEmpty);

        reply = (_) => throw PlatformException(code: 'authentication');
        sample(5000, 5000);
        sample(10000, 10000);
        await drainRequests();
        expect(expired, [replacement]);
        expect((calls.last.arguments as Map)['cookie'], replacement.name);
      },
    );
  });
}
