import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../../../core/error/failures.dart';
import '../../../core/storage/secure_credential_store.dart';
import '../domain/youtube_music_account.dart';
import 'youtube_music_client.dart';

class YouTubeMusicAccountRepository {
  YouTubeMusicAccountRepository(this._store, this._client);

  static const _key = 'youtube_music_session';
  final SecureCredentialStore _store;
  final YouTubeMusicClient _client;
  ({YouTubeMusicAccount account, String cookie})? _session;

  static String _newSessionId() {
    final random = Random.secure();
    return base64Url.encode(List.generate(18, (_) => random.nextInt(256)));
  }

  Future<YouTubeMusicAccount?> restore() async {
    final String? saved;
    try {
      saved = await _store.read(_key);
    } on MissingPluginException {
      return null;
    }
    if (saved == null) return null;
    try {
      final data = jsonDecode(saved);
      if (data is Map && data['name'] is String && data['cookie'] is String) {
        final photoUrl = data['photoUrl'];
        final sessionId = data['sessionId'] is String
            ? data['sessionId'] as String
            : _newSessionId();
        if (data['sessionId'] == null) {
          await _store.write(
            _key,
            jsonEncode({...data, 'sessionId': sessionId}),
          );
        }
        final account = YouTubeMusicAccount(
          data['name'] as String,
          photoUrl: photoUrl is String ? photoUrl : null,
          sessionId: sessionId,
        );
        _session = (account: account, cookie: data['cookie'] as String);
        return account;
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<YouTubeMusicAccount?> signIn() async {
    final result = await _client.signIn();
    if (result == null) return null;
    final (:name, :cookie, :photoUrl) = result;
    final sessionId = _newSessionId();
    final account = YouTubeMusicAccount(
      name,
      photoUrl: photoUrl,
      sessionId: sessionId,
    );
    await _store.write(
      _key,
      jsonEncode({
        'name': name,
        'cookie': cookie,
        'photoUrl': ?photoUrl,
        'sessionId': sessionId,
      }),
    );
    _session = (account: account, cookie: cookie);
    return account;
  }

  Future<String?> loadPhoto(YouTubeMusicAccount account) =>
      _client.getAccountPhoto(cookieFor(account));

  Future<void> signOut() async {
    await _store.delete(_key);
    _session = null;
  }

  String cookieFor(YouTubeMusicAccount account) {
    final session = _session;
    if (session != null && identical(session.account, account)) {
      return session.cookie;
    }
    throw const AuthenticationFailure('Sign in to YouTube Music to continue.');
  }
}
