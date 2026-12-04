import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/youtube_music/data/youtube_music_account_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/youtube_music_account');
  const client = YouTubeMusicClient(channel);
  const cookie = 'SAPISID=fixture';
  const photoUrl = 'https://yt3.ggpht.com/fixture';
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late InMemoryCredentialStore store;

  setUp(() => store = InMemoryCredentialStore({'last_fm_session': 'existing'}));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'a verified account restores after restart and sign-out clears its session',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'signIn');
        return {
          'name': 'Music listener',
          'cookie': cookie,
          'photoUrl': photoUrl,
        };
      });
      final accounts = YouTubeMusicAccountRepository(store, client);
      final account = (await accounts.signIn())!;
      expect(account.name, 'Music listener');
      expect(account.photoUrl, photoUrl);
      expect(accounts.cookieFor(account), cookie);

      final reopened = YouTubeMusicAccountRepository(store, client);
      final restored = (await reopened.restore())!;
      expect(restored.name, account.name);
      expect(restored.photoUrl, photoUrl);
      expect(reopened.cookieFor(restored), cookie);
      expect(
        () => reopened.cookieFor(account),
        throwsA(isA<AuthenticationFailure>()),
      );
      await reopened.signOut();
      expect(
        () => reopened.cookieFor(restored),
        throwsA(isA<AuthenticationFailure>()),
      );
      expect(
        await YouTubeMusicAccountRepository(store, client).restore(),
        isNull,
      );
      expect(await store.read('last_fm_session'), 'existing');
    },
  );

  test(
    'legacy sessions can look up an optional photo without signing in again',
    () async {
      await store.write(
        'youtube_music_session',
        '{"name":"Music listener","cookie":"$cookie"}',
      );
      String? responsePhoto = photoUrl;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getAccountProfile');
        expect(call.arguments, {'cookie': cookie});
        return {'name': 'Music listener', 'photoUrl': responsePhoto};
      });

      final accounts = YouTubeMusicAccountRepository(store, client);
      final restored = (await accounts.restore())!;
      expect(restored.photoUrl, isNull);
      expect(await accounts.loadPhoto(restored), photoUrl);
      responsePhoto = 'http://yt3.ggpht.com/insecure';
      expect(await accounts.loadPhoto(restored), isNull);
      await accounts.signOut();
      expect(
        () => accounts.loadPhoto(restored),
        throwsA(isA<AuthenticationFailure>()),
      );
    },
  );

  test(
    'cancelled sign-in and responses without a verified name save no session',
    () async {
      final accounts = YouTubeMusicAccountRepository(store, client);
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'signIn');
        return <String, String>{};
      });
      expect(await accounts.signIn(), isNull);
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'signIn');
        return {'cookie': cookie};
      });
      await expectLater(
        accounts.signIn(),
        throwsA(isA<AuthenticationFailure>()),
      );
      expect(await accounts.restore(), isNull);
    },
  );
}
