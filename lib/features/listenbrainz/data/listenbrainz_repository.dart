import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import 'package:rxdart/rxdart.dart';

import '../../../core/database/app_database.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/storage/secure_credential_store.dart';
import 'listenbrainz_api.dart';

typedef ListenBrainzAccount = ({String username, bool needsReconnect});
typedef _Connection = ({ListenBrainzAccount account, String? token});

class ListenBrainzRepository {
  ListenBrainzRepository({
    required AppDatabase database,
    required SecureCredentialStore credentials,
    required ConnectivityService connectivity,
    required ListenBrainzApi api,
  }) : _database = database,
       _storage = credentials,
       _connectivity = connectivity,
       _api = api;

  static const _credentialKey = 'listenbrainz_connection';

  final AppDatabase _database;
  final SecureCredentialStore _storage;
  final ConnectivityService _connectivity;
  final ListenBrainzApi _api;
  final _connection = BehaviorSubject<_Connection?>.seeded(null);
  late final Future<void> _ready = _restoreConnection();
  Future<void> _credentialWrite = Future<void>.value();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _retry;
  var _retryDelay = const Duration(seconds: 15);
  Future<void>? _syncing;
  bool _syncRequested = false;
  bool _disposed = false;

  void start() {
    _connectivitySubscription ??= _connectivity.onConnectivityChanged.listen(
      (results) {
        if (results.any((result) => result != ConnectivityResult.none)) {
          _retry?.cancel();
          _retry = null;
          unawaited(sync());
        }
      },
      onError: (Object _) {
        AppLogger.debug(
          LogCategory.listenBrainz,
          'Connectivity monitoring failed',
        );
      },
    );
    unawaited(sync());
  }

  Stream<ListenBrainzAccount?> watchAccount() async* {
    await _ready;
    yield* _connection.stream.map((entry) => entry?.account).distinct();
  }

  Future<void> _restoreConnection() async {
    try {
      final value = await _storage.read(_credentialKey);
      if (_disposed || value == null) return;
      if (jsonDecode(value)
          case {'username': final String username, 'token': final String? token}
          when username.isNotEmpty) {
        _connection.add((
          account: (username: username, needsReconnect: token == null),
          token: token,
        ));
      }
    } catch (_) {
      AppLogger.warning(
        LogCategory.listenBrainz,
        'Could not read saved account',
      );
    }
  }

  Future<bool> connect(String input) async {
    final token = input.trim();
    if (token.isEmpty || token.contains(RegExp(r'\s'))) return false;
    await _ready;
    final username = await _api.validateToken(token);
    if (username == null) return false;
    await _saveConnection((
      account: (username: username, needsReconnect: false),
      token: token,
    ));
    _resetRetry();
    unawaited(sync());
    return true;
  }

  Future<void> disconnect() async {
    await _ready;
    await _saveConnection(null);
    _resetRetry();
  }

  Future<void> _saveConnection(_Connection? value, {_Connection? previous}) {
    final write = _credentialWrite.then((_) async {
      if (_disposed || (previous != null && _connection.value != previous)) {
        return;
      }
      if (value == null) {
        await _storage.delete(_credentialKey);
      } else {
        try {
          await _storage.write(
            _credentialKey,
            jsonEncode({
              'username': value.account.username,
              'token': value.token,
            }),
          );
        } catch (_) {
          if (!_disposed && value.account.needsReconnect) {
            _connection.add(value);
          }
          rethrow;
        }
      }
      if (!_disposed) _connection.add(value);
    });
    _credentialWrite = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  Future<void> _requireReconnect(_Connection connection) => _saveConnection((
    account: (username: connection.account.username, needsReconnect: true),
    token: null,
  ), previous: connection);

  Future<void> sendPlayingNow(
    Map<String, Object> payload, {
    required bool Function() isCurrent,
  }) async {
    await _ready;
    if (_disposed || !isCurrent()) return;
    final connection = _connection.value;
    final token = connection?.token;
    if (connection == null || token == null) return;

    try {
      await _api.submit(
        token,
        payload,
        playingNow: true,
        isCurrent: () =>
            !_disposed && _connection.value == connection && isCurrent(),
      );
    } catch (error) {
      if (error is ListenBrainzApiFailure && error.needsToken) {
        try {
          await _requireReconnect(connection);
        } catch (_) {
          AppLogger.warning(
            LogCategory.listenBrainz,
            'Could not save reconnect status',
          );
        }
      }
    }
  }

  Future<void> recordListen({
    required String trackId,
    required int listenedAt,
    required Map<String, Object> payload,
  }) async {
    await _ready;
    if (_disposed) return;
    final username = _connection.value?.account.username;
    if (username == null) return;

    try {
      await _database
          .into(_database.pendingListenBrainzListens)
          .insert(
            PendingListenBrainzListensCompanion.insert(
              username: username,
              trackId: trackId,
              listenedAt: listenedAt,
              payload: jsonEncode(payload),
            ),
            mode: InsertMode.insertOrIgnore,
          );
      unawaited(sync());
    } catch (_) {
      AppLogger.warning(LogCategory.listenBrainz, 'Could not queue a listen');
    }
  }

  Future<void> sync() {
    if (_disposed || _retry != null) return Future<void>.value();
    if (_syncing case final inProgress?) {
      _syncRequested = true;
      return inProgress;
    }

    return _syncing = _drainQueue().whenComplete(() {
      _syncing = null;
      final repeat = _syncRequested;
      _syncRequested = false;
      if (repeat) unawaited(sync());
    });
  }

  Future<void> _drainQueue() async {
    await _ready;
    if (_disposed) return;
    final connection = _connection.value;
    final token = connection?.token;
    if (connection == null || token == null) return;
    final table = _database.pendingListenBrainzListens;

    try {
      while (!_disposed && _connection.value == connection) {
        final row =
            await (_database.select(table)
                  ..where((t) => t.username.equals(connection.account.username))
                  ..orderBy([(t) => OrderingTerm.asc(t.listenedAt)])
                  ..limit(1))
                .getSingleOrNull();
        if (row == null) return;

        try {
          final accepted = await _api.submit(
            token,
            Map<String, Object?>.from(jsonDecode(row.payload) as Map),
            isCurrent: () => !_disposed && _connection.value == connection,
          );
          if (!accepted) return;
        } on ListenBrainzApiFailure catch (error) {
          if (error.needsToken) {
            await _requireReconnect(connection);
            return;
          }
          if (error.status != 400 && error.status != 413) rethrow;
          AppLogger.warning(
            LogCategory.listenBrainz,
            'Listen rejected (${error.status})',
          );
        }
        await (_database.delete(table)..where(
              (t) =>
                  t.username.equals(row.username) &
                  t.listenedAt.equals(row.listenedAt) &
                  t.trackId.equals(row.trackId),
            ))
            .go();
        _retryDelay = const Duration(seconds: 15);
      }
    } catch (error) {
      if (_disposed || _connection.value != connection) return;
      final retryAfter = error is ListenBrainzApiFailure
          ? error.retryAfter
          : null;
      final delay = retryAfter != null && retryAfter > _retryDelay
          ? retryAfter
          : _retryDelay;
      final nextSeconds = (_retryDelay.inSeconds * 2).clamp(15, 900);
      _retryDelay = Duration(seconds: nextSeconds);
      _retry = Timer(delay, () {
        _retry = null;
        unawaited(sync());
      });
    }
  }

  void _resetRetry() {
    _retry?.cancel();
    _retry = null;
    _retryDelay = const Duration(seconds: 15);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _resetRetry();
    unawaited(_connectivitySubscription?.cancel());
    unawaited(_connection.close());
  }
}
