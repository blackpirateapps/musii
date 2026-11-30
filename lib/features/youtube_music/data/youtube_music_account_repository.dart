import 'dart:convert';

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
        final account = YouTubeMusicAccount(data['name'] as String);
        _session = (account: account, cookie: data['cookie'] as String);
        return account;
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<YouTubeMusicAccount?> signIn() async {
    final cookie = await _client.signIn();
    if (cookie == null) return null;
    final name = await _client.getAccountName(cookie);
    final account = YouTubeMusicAccount(name);
    await _store.write(_key, jsonEncode({'name': name, 'cookie': cookie}));
    _session = (account: account, cookie: cookie);
    return account;
  }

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
