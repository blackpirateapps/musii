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
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late InMemoryCredentialStore store;

  setUp(() => store = InMemoryCredentialStore({'last_fm_session': 'existing'}));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'a verified account restores after restart and sign-out clears its session',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'signIn') return {'cookie': cookie};
        expect(call.method, 'getAccount');
        expect(call.arguments, {'cookie': cookie});
        return {'name': 'Music listener'};
      });
      final accounts = YouTubeMusicAccountRepository(store, client);
      final account = (await accounts.signIn())!;
      expect(account.name, 'Music listener');
      expect(accounts.cookieFor(account), cookie);

      final reopened = YouTubeMusicAccountRepository(store, client);
      final restored = (await reopened.restore())!;
      expect(restored.name, account.name);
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

  test('cancelled and rejected sign-ins do not save a session', () async {
    final accounts = YouTubeMusicAccountRepository(store, client);
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'signIn');
      return <String, String>{};
    });
    expect(await accounts.signIn(), isNull);
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'signIn') return {'cookie': cookie};
      throw PlatformException(code: 'authentication');
    });
    await expectLater(accounts.signIn(), throwsA(isA<AuthenticationFailure>()));
    expect(await accounts.restore(), isNull);
  });
}
