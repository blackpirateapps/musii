import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/error/failures.dart';
import '../../../core/result/result.dart';
import '../../../core/storage/secure_credential_store.dart';
import '../domain/musii_profile.dart';

class MusiiAccountController extends ChangeNotifier {
  MusiiAccountController(this.repository, this._storage, {String? storageScope})
    : _storageSuffix = storageScope == null ? '' : '.$storageScope';

  final MusiiProfileRepository repository;
  final SecureCredentialStore _storage;
  static const storageKey = 'musii.profile.session.v1';
  final String _storageSuffix;
  String get _sessionKey => '$storageKey$_storageSuffix';
  String get _setupKey => 'musii.profile.setup.v1$_storageSuffix';
  String get _returningKey => 'musii.profile.returning.v1$_storageSuffix';

  MusiiProfile? profile;
  AppFailure? problem;
  bool? supported;
  bool restoring = true;
  bool returning = false;
  bool busy = false;
  bool storageReady = true;
  String? _token;
  Future<void>? _restore;
  Future<void>? _check;
  Future<void>? _accountSync;
  ProfileRoomAccess? _room;
  Timer? _retry;
  int _retrySeconds = 2;
  int _generation = 0;
  bool _disposed = false;
  DateTime? _verifiedAt;
  DateTime? _probeAt;
  ProfileRoomAccess? _linkedRoom;
  ProfileJson? _pending;

  String? get admissionToken => supported == false ? null : _token;
  bool get needsSignIn =>
      supported != false && returning && _token == null && !_newProfile;
  bool get setupPending => _pending != null && profile == null;
  bool _newProfile = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> restore() => _restore ??= _restoreLocal();

  Future<void> _restoreLocal() async {
    try {
      returning = await _storage.read(_returningKey) != null;
      final pendingRaw = await _storage.read(_setupKey);
      final saved = await _storage.read(_sessionKey);
      if (_disposed) return;
      if (pendingRaw != null) _pending = jsonDecode(pendingRaw) as ProfileJson;
      if (saved != null) {
        final session = jsonDecode(saved) as ProfileJson;
        final token = session['token'] as String;
        if (!RegExp(r'^[\w-]{43}$').hasMatch(token)) {
          throw const FormatException('Invalid profile session.');
        }
        profile = MusiiProfile.fromJson(session['profile'] as ProfileJson);
        _token = token;
        returning = true;
      }
    } catch (_) {
      storageReady = false;
      returning = true;
      problem = const CacheFailure('Could not read your saved Musii profile.');
    } finally {
      restoring = false;
      _notify();
    }
    if (_token != null) unawaited(refresh());
    if (_pending != null) unawaited(_sync());
  }

  Future<void> refresh({bool force = false}) {
    if (_disposed) return Future.value();
    return _check ??= _refresh(force).whenComplete(() => _check = null);
  }

  Future<void> _refresh(bool force) async {
    if (restoring) await restore();
    final generation = _generation;
    final time = DateTime.now();
    if (force ||
        supported == null ||
        time.difference(_probeAt ?? DateTime(0)) > const Duration(minutes: 5)) {
      final result = await repository.request(ProfileOperation.capabilities);
      if (!_current(generation)) return;
      final payload = result.dataOrNull;
      if (payload != null ||
          result.failureOrNull?.technicalDetails == 'NOT_FOUND') {
        supported = payload?['musiiProfiles'] == true;
        _probeAt = time;
      } else {
        problem = result.failureOrNull;
      }
    }
    final token = _token;
    if (supported == true &&
        token != null &&
        (force ||
            time.difference(_verifiedAt ?? DateTime(0)) >
                const Duration(minutes: 2))) {
      final reply = await repository.request(
        ProfileOperation.renew,
        token: token,
      );
      if (!_current(generation) || busy) return;
      if (reply.dataOrNull case final value?) {
        await _accept(value, generation, token: token);
      } else {
        problem = reply.failureOrNull;
        await _handleExpired(reply.failureOrNull, generation);
      }
    }
    _notify();
  }

  bool _current(int generation) => !_disposed && generation == _generation;

  Future<void> allowNewProfile() async {
    if (!storageReady) {
      try {
        await _storage.delete(_sessionKey);
        await _storage.delete(_setupKey);
        if (_disposed) return;
        _pending = null;
        storageReady = true;
        problem = null;
      } catch (_) {
        problem = const CacheFailure(
          'Could not clear the saved Musii session. Try again.',
        );
        _notify();
        return;
      }
    }
    _newProfile = true;
    _notify();
  }

  void attachRoom(ProfileRoomAccess access) {
    _room = access;
    if (_linkedRoom == access) _linkedRoom = null;
    _retry?.cancel();
    unawaited(_sync());
  }

  void detachRoom() {
    _room = null;
    _linkedRoom = null;
    if (_pending == null) _retry?.cancel();
  }

  void networkChanged() {
    if (_token != null || _room != null || _pending != null) {
      unawaited(refresh());
    }
    if (_room != null || _pending != null) {
      _retry?.cancel();
      unawaited(_sync());
    }
  }

  Future<void> retrySetup({String? replacementName}) async {
    final pending = _pending;
    if (replacementName != null && pending != null) {
      if (_accountSync != null ||
          validateProfileName(replacementName) != null) {
        return;
      }
      final next = {...pending, 'displayName': replacementName.trim()};
      try {
        await _storage.write(_setupKey, jsonEncode(next));
        _pending = next;
      } catch (_) {
        problem = const CacheFailure(
          'Could not save your display name. Try again.',
        );
        _notify();
        return;
      }
    }
    await _sync();
  }

  Future<void> _sync() {
    final target = _room;
    return _accountSync ??= _syncRoom().whenComplete(() {
      _accountSync = null;
      if (_room != null && _room != target) unawaited(_sync());
    });
  }

  Future<void> _syncRoom() async {
    await restore();
    await refresh();
    if (_disposed ||
        busy ||
        !storageReady ||
        supported != true ||
        needsSignIn) {
      if (!_disposed && !busy && supported == null) _scheduleRetry();
      return;
    }
    final generation = _generation;
    final room = _room;
    if (_token == null) {
      if (_pending == null && room == null) return;
      try {
        if (_pending == null) {
          final generator = Random.secure();
          final secret = base64UrlEncode(
            List<int>.generate(32, (_) => generator.nextInt(256)),
          ).replaceAll('=', '');
          final pending = {
            'intent': secret,
            ...room!.toJson(),
            'startedAt': DateTime.now().millisecondsSinceEpoch,
          };
          await _storage.write(_setupKey, jsonEncode(pending));
          if (!_current(generation)) return;
          _pending = pending;
          _notify();
        }
        final pending = _pending!;
        var reply = await repository.request(
          ProfileOperation.provision,
          data: pending,
        );
        // Recover a committed receipt first. Only move an uncommitted intent
        // to another room after the original proof can no longer be used.
        final age =
            DateTime.now().millisecondsSinceEpoch -
            (pending['startedAt'] as int? ?? 0);
        final expired = age >= const Duration(days: 2).inMilliseconds;
        if (_current(generation) &&
            !expired &&
            room != null &&
            room.roomId != pending['roomId'] &&
            const {
              'ROOM_ENDED',
              'INVALID_CREDENTIAL',
            }.contains(reply.failureOrNull?.technicalDetails)) {
          final next = {...pending, ...room.toJson()};
          await _storage.write(_setupKey, jsonEncode(next));
          if (!_current(generation)) return;
          _pending = next;
          reply = await repository.request(
            ProfileOperation.provision,
            data: next,
          );
        }
        if (!_current(generation)) return;
        if (reply.dataOrNull case final value?) {
          if (!await _accept(value, generation)) {
            _scheduleRetry();
            return;
          }
          await _storage.delete(_setupKey);
          if (!_current(generation)) return;
          _pending = null;
        } else {
          problem = reply.failureOrNull;
          const terminal = {
            'INVALID_NAME',
            'PROVISION_EXPIRED',
            'MEMBERSHIP_ALREADY_CLAIMED',
            'ROOM_ENDED',
            'INVALID_CREDENTIAL',
          };
          if (!terminal.contains(problem?.technicalDetails)) _scheduleRetry();
          if (problem?.technicalDetails == 'PROVISION_EXPIRED' || expired) {
            await _storage.write(_returningKey, 'yes');
            returning = true;
            _newProfile = false;
            await _storage.delete(_setupKey);
            if (!_current(generation)) return;
            _pending = null;
          }
          _notify();
          return;
        }
      } catch (_) {
        if (!_current(generation)) return;
        problem = const CacheFailure(
          'Could not save your Musii account on this device. Retry setup.',
        );
        _scheduleRetry();
        _notify();
        return;
      }
    }
    if (!_current(generation) ||
        room == null ||
        room != _room ||
        _linkedRoom == room) {
      return;
    }
    final linked = await repository.request(
      ProfileOperation.link,
      token: _token,
      data: room.toJson(),
    );
    if (!_current(generation) || room != _room) return;
    if (linked.isSuccess) {
      _linkedRoom = room;
      _retrySeconds = 2;
    } else {
      problem = linked.failureOrNull;
      await _handleExpired(problem, generation);
      if (!const {
        'ROOM_ENDED',
        'INVALID_CREDENTIAL',
        'MEMBERSHIP_ALREADY_CLAIMED',
        'SIGN_IN_REQUIRED',
      }.contains(problem?.technicalDetails)) {
        _scheduleRetry();
      }
    }
    _notify();
  }

  void _scheduleRetry() {
    _retry?.cancel();
    _retry = Timer(Duration(seconds: _retrySeconds), () => unawaited(_sync()));
    _retrySeconds = min(_retrySeconds * 2, 120);
  }

  Future<bool> _accept(
    ProfileJson payload,
    int generation, {
    String? token,
  }) async {
    try {
      final loaded = MusiiProfile.fromJson(payload['profile'] as ProfileJson);
      final nextToken = token ?? payload['token'] as String;
      if (!_current(generation)) return false;
      if (token != null && profile?.userId != loaded.userId) return false;
      if ((profile?.profileRevision ?? 0) > loaded.profileRevision &&
          profile?.userId == loaded.userId) {
        return true;
      }
      await _storage.write(
        _sessionKey,
        jsonEncode({'token': nextToken, 'profile': loaded.toJson()}),
      );
      if (!_current(generation)) return false;
      final previous = profile;
      final previousToken = _token;
      if (previous != null &&
          previous.hasAvatar &&
          previousToken != null &&
          (previous.userId != loaded.userId ||
              previous.avatarRevision != loaded.avatarRevision)) {
        onAvatarDiscard?.call(previous, previousToken);
      }
      _token = nextToken;
      profile = loaded;
      returning = true;
      _newProfile = false;
      _verifiedAt = DateTime.now();
      problem = null;
      _notify();
      return true;
    } catch (_) {
      if (_current(generation)) {
        problem = const CacheFailure(
          'Could not save your profile on this device. Try again.',
        );
        _notify();
      }
      return false;
    }
  }

  Future<void> _clearLocal(int generation) async {
    if (!_current(generation)) return;
    final previous = profile;
    final previousToken = _token;
    _token = null;
    profile = null;
    _pending = null;
    _newProfile = false;
    _retry?.cancel();
    _linkedRoom = null;
    returning = true;
    try {
      await _storage.write(_returningKey, 'yes');
      await _storage.delete(_sessionKey);
      await _storage.delete(_setupKey);
    } catch (_) {
      problem = const CacheFailure(
        'Could not clear your saved session. Try again.',
      );
    }
    if (previous != null && previous.hasAvatar && previousToken != null) {
      onAvatarDiscard?.call(previous, previousToken);
    }
    _notify();
  }

  void Function(MusiiProfile, String)? onAvatarDiscard;

  Future<void> _handleExpired(AppFailure? failure, int generation) async {
    if (failure?.technicalDetails == 'SIGN_IN_REQUIRED' &&
        _current(generation)) {
      await _clearLocal(++_generation);
    }
  }

  Future<AppFailure?> submit(
    ProfileOperation operation, {
    ProfileJson? data,
    Uint8List? image,
    String? expectedUserId,
  }) async {
    if (busy) {
      return const NetworkFailure('A profile request is still running.');
    }
    busy = true;
    _notify();
    // Finish writing any previously accepted credentials before account changes.
    try {
      await restore();
      await _check;
      await _accountSync;
      if (expectedUserId != null && profile?.userId != expectedUserId) {
        return const AuthenticationFailure('Your Musii session changed.');
      }
      final generation = ++_generation;
      final token = _token;
      final reply = await repository.request(
        operation,
        token: token,
        data: data,
        image: image,
      );
      if (!_current(generation)) {
        return const NetworkFailure('Your session changed.');
      }
      if (reply.failureOrNull case final failure?) {
        problem = failure;
        await _handleExpired(failure, generation);
        return failure;
      }
      if (operation == ProfileOperation.signOut ||
          operation == ProfileOperation.delete) {
        problem = null;
        await _clearLocal(generation);
        return problem;
      }
      final success = await _accept(
        reply.dataOrNull!,
        generation,
        token: operation == ProfileOperation.signIn ? null : token,
      );
      if (!success) return problem;
      if (operation == ProfileOperation.signIn) {
        storageReady = true;
        await _storage.delete(_setupKey);
        _pending = null;
      }
      return null;
    } catch (_) {
      return const CacheFailure(
        'Could not save your account changes on this device.',
      );
    } finally {
      busy = false;
      _notify();
      if (_room != null && _linkedRoom == null && profile != null) {
        unawaited(_sync());
      }
    }
  }

  Future<Result<ProfileJson, AppFailure>> checkUsername(String name) =>
      repository.request(
        ProfileOperation.availability,
        token: _token,
        data: {'username': name},
      );

  Map<String, String> get avatarHeaders =>
      _token == null ? const {} : {'Authorization': 'Bearer $_token'};

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    repository.close();
    super.dispose();
  }
}
