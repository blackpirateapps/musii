import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/jam_protocol.dart';
import 'jam_transport.dart';

typedef JamMediaAccess = ({JamMembership member, String instance});

class JamPhoto {
  const JamPhoto(this.bytes, this.mime, this.width, this.height);

  final Uint8List bytes;
  final String mime;
  final int width;
  final int height;
}

const _photoPicker = MethodChannel('musii/jam_photos');

Future<bool> jamCameraAvailable() async {
  try {
    return await _photoPicker.invokeMethod<bool>('cameraAvailable') == true;
  } on Exception {
    return false;
  }
}

Future<JamPhoto?> pickJamPhoto({required bool camera}) async {
  final value = await _photoPicker.invokeMapMethod<String, Object?>('pick', {
    'camera': camera,
    'maxBytes': jamImageMaxBytes,
    'maxSide': jamImageMaxSide,
  });
  if (value == null) return null;
  final bytes = value['bytes'] as Uint8List;
  if (bytes.isEmpty || bytes.length > jamImageMaxBytes) {
    throw const FormatException('Invalid photo size');
  }
  return JamPhoto(
    bytes,
    value['mime'] as String,
    value['width'] as int,
    value['height'] as int,
  );
}

class JamChatImage {
  JamChatImage.fromJson(JamJson json)
    : id = json['id'] as String,
      mime = json['mime'] as String,
      width = json['width'] as int,
      height = json['height'] as int,
      size = json['size'] as int,
      expiresAt = json['expiresAt'] as int {
    if (!RegExp(r'^[\w-]{22}$').hasMatch(id) ||
        !const {'image/jpeg', 'image/png', 'image/webp'}.contains(mime) ||
        width < 1 ||
        width > jamImageMaxSide ||
        height < 1 ||
        height > jamImageMaxSide ||
        size < 1 ||
        size > jamImageMaxBytes) {
      throw const FormatException('Invalid Jam image');
    }
  }

  final String id;
  final String mime;
  final int width;
  final int height;
  final int size;
  final int expiresAt;
}

enum JamPhotoPhase { uploading, finalizing, confirming, failed }

class JamPendingPhoto {
  JamPendingPhoto(this.photo, this.caption, this.replyTo, this.access);

  final JamPhoto photo;
  final String caption;
  final JamMediaAccess access;
  int? replyTo;
  final String clientId = jamId();
  JamPhotoPhase phase = JamPhotoPhase.uploading;
  double? progress;
  String? reservation;
  String? error;
  JamMediaRequest? request;

  String get feedback => switch (phase) {
    JamPhotoPhase.uploading => 'Uploading photo…',
    JamPhotoPhase.finalizing || JamPhotoPhase.confirming => 'Confirming photo…',
    JamPhotoPhase.failed => switch (error) {
      'MEDIA_RATE_LIMIT' || 'CHAT_RATE_LIMIT' =>
        'You’re sending photos too quickly. Try again shortly.',
      'MEDIA_ROOM_LIMIT' => 'This Jam has reached its temporary photo limit.',
      'MEDIA_CONCURRENT_LIMIT' => 'Finish another photo upload first.',
      'MEDIA_TOO_LARGE' => 'This image is too large to send.',
      'MEDIA_INVALID_IMAGE' => 'Choose a supported, still photo.',
      'MEDIA_EXPIRED' => 'The photo expired.',
      'CHAT_QUOTE_UNAVAILABLE' => 'The quoted message has expired.',
      'CHAT_BUFFER_FULL' => 'The room’s recent message buffer is full.',
      _ => 'Photo delivery could not be confirmed.',
    },
  };
}

class _PhotoDownload {
  _PhotoDownload(this.photo, this.access);
  final JamChatImage photo;
  final JamMediaAccess access;
  final request = JamMediaRequest();
  final result = Completer<Uint8List?>();
}

class JamMedia extends ChangeNotifier {
  JamMedia({
    required JamTransport transport,
    required JamMediaAccess? Function() access,
    required int Function() serverTime,
    required VoidCallback recover,
    required VoidCallback revoked,
  }) : _transport = transport,
       _access = access,
       _serverTime = serverTime,
       _recover = recover,
       _revoked = revoked;

  final JamTransport _transport;
  final JamMediaAccess? Function() _access;
  final int Function() _serverTime;
  final VoidCallback _recover;
  final VoidCallback _revoked;
  final clock = ValueNotifier<int>(0);
  final revokedPhoto = ValueNotifier<String?>(null);
  final _unavailable = <String>{};
  final _cache = <String, ({Uint8List bytes, int expiry})>{};
  final _downloads = <String, _PhotoDownload>{};
  final _waiting = Queue<_PhotoDownload>();
  int _activeDownloads = 0;
  int _cachedBytes = 0;
  JamPendingPhoto? _pending;
  bool _supported = false;
  bool _ready = false;
  bool _disposed = false;

  bool get supported => _supported;
  bool get ready => _ready;
  bool get canAttach => _supported && _pending == null;
  JamPendingPhoto? get pending => _pending;
  JamMediaAccess? get access => _access();

  bool canView(JamChatImage photo) => _ready && valid(photo);

  bool valid(JamChatImage photo) =>
      _supported &&
      _access() != null &&
      !_unavailable.contains(photo.id) &&
      photo.expiresAt > _serverTime();

  void connect({required bool supported, required bool ready}) {
    if (!supported && _supported) reset();
    _supported = supported;
    _ready = supported && ready;
    notifyListeners();
    _pump();
  }

  void disconnect() {
    if (!_ready) return;
    _ready = false;
    notifyListeners();
  }

  void updateTime() {
    final time = _serverTime();
    for (final id in _cache.keys.toList()) {
      if (_cache[id]!.expiry <= time) _remove(id);
    }
    for (final download in _downloads.values.toList()) {
      if (download.photo.expiresAt <= time) _cancelDownload(download);
    }
    clock.value = time;
  }

  void reset() {
    _supported = _ready = false;
    discard();
    for (final download in _downloads.values.toList()) {
      _cancelDownload(download);
    }
    _cache.clear();
    _unavailable.clear();
    _cachedBytes = 0;
    revokedPhoto.value = null;
    notifyListeners();
  }

  bool submit(
    JamPhoto photo,
    String caption,
    int? replyTo,
    JamMediaAccess owner,
  ) {
    if (!canAttach || !_ready || _access() != owner) return false;
    final pending = JamPendingPhoto(photo, caption, replyTo, owner);
    _pending = pending;
    unawaited(_send(pending));
    return true;
  }

  void retry({bool withoutQuote = false}) {
    final pending = _pending;
    if (pending == null ||
        !_ready ||
        (pending.phase != JamPhotoPhase.failed &&
            pending.phase != JamPhotoPhase.confirming)) {
      return;
    }
    if (withoutQuote) pending.replyTo = null;
    unawaited(_send(pending));
  }

  void confirm(String clientId) {
    if (_pending?.clientId == clientId) discard(cancelReservation: false);
  }

  void discard({bool cancelReservation = true}) {
    final pending = _pending;
    if (pending == null) return;
    _pending = null;
    if (cancelReservation) pending.request?.cancel();
    if (cancelReservation &&
        pending.phase != JamPhotoPhase.finalizing &&
        pending.phase != JamPhotoPhase.confirming) {
      _cancelReservation(pending);
    }
    notifyListeners();
  }

  void _cancelReservation(JamPendingPhoto pending) {
    unawaited(
      _transport
          .media(
            'DELETE',
            pending.reservation == null ? '' : '/${pending.reservation}',
            pending.access.member,
            pending.access.instance,
            data: pending.reservation == null
                ? {'clientId': pending.clientId}
                : null,
          )
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  Future<void> _send(JamPendingPhoto pending) async {
    bool current() =>
        !_disposed &&
        identical(_pending, pending) &&
        _access() == pending.access;
    Future<JamJson> json(String path, JamJson data) async {
      final response = await _transport.media(
        'POST',
        path,
        pending.access.member,
        pending.access.instance,
        data: data,
        control: pending.request,
      );
      return jsonDecode(utf8.decode(response.bytes)) as JamJson;
    }

    pending.phase = JamPhotoPhase.uploading;
    pending.error = null;
    pending.progress = null;
    pending.request = JamMediaRequest();
    notifyListeners();
    try {
      final reservation = await json('', {
        'clientId': pending.clientId,
        'bytes': pending.photo.bytes.length,
      });
      pending.reservation = reservation['id'] as String;
      final state = reservation['state'] as String;
      if (!current()) {
        if (state != 'accepted') _cancelReservation(pending);
        return;
      }
      if (state == 'reserved') {
        await _transport.media(
          'PUT',
          '/${pending.reservation}',
          pending.access.member,
          pending.access.instance,
          photo: pending.photo.bytes,
          mime: pending.photo.mime,
          control: pending.request,
          onProgress: (progress) {
            if (!current()) return;
            pending.progress = progress;
            notifyListeners();
          },
        );
      }
      if (!current()) return;
      pending.phase = JamPhotoPhase.finalizing;
      notifyListeners();
      if (state != 'accepted') {
        await json('/${pending.reservation}/finalize', {
          'caption': pending.caption,
          'replyTo': ?pending.replyTo,
        });
      }
      if (!current()) return;
      pending.phase = JamPhotoPhase.confirming;
      // Normally the chat event arrives before the HTTP result. Let an
      // in-flight event settle first, then replay with the same message ID.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (current()) _recover();
    } catch (error) {
      if (!current()) return;
      if (error case JamApiError(code: 'ROOM_ENDED' || 'INVALID_CREDENTIAL')) {
        _revoked();
        return;
      }
      final uncertain =
          pending.phase == JamPhotoPhase.finalizing &&
          (error is! JamApiError ||
              error.code == 'INTERNAL_ERROR' ||
              error.code == 'MEDIA_CANCELLED');
      pending.phase = JamPhotoPhase.failed;
      pending.error = error is JamApiError ? error.code : null;
      if (uncertain) _recover();
    } finally {
      if (current()) {
        pending.request = null;
        notifyListeners();
      }
    }
  }

  Future<Uint8List?> load(JamChatImage photo) {
    final access = _access();
    if (access == null || !valid(photo)) return Future.value();
    final cached = _cache.remove(photo.id);
    if (cached != null && cached.expiry > _serverTime()) {
      _cache[photo.id] = cached;
      return Future.value(cached.bytes);
    }
    if (cached != null) _cachedBytes -= cached.bytes.length;
    final existing = _downloads[photo.id];
    if (existing != null) return existing.result.future;
    final download = _PhotoDownload(photo, access);
    _downloads[photo.id] = download;
    _waiting.add(download);
    _pump();
    return download.result.future;
  }

  void _pump() {
    if (!_ready || _disposed) return;
    while (_activeDownloads < 3 && _waiting.isNotEmpty) {
      final download = _waiting.removeFirst();
      if (!valid(download.photo) || download.access != _access()) {
        _cancelDownload(download);
        continue;
      }
      _activeDownloads++;
      unawaited(_get(download));
    }
  }

  Future<void> _get(_PhotoDownload download) async {
    final photo = download.photo;
    try {
      final result = await _transport.media(
        'GET',
        '/${photo.id}',
        download.access.member,
        download.access.instance,
        control: download.request,
        length: photo.size,
      );
      if (_disposed || download.result.isCompleted) return;
      if (result.mime != photo.mime ||
          !valid(photo) ||
          _access() != download.access) {
        download.result.complete(null);
        return;
      }
      const cacheBudget = 10 * 1000 * 1000;
      while (_cache.isNotEmpty &&
          _cachedBytes + result.bytes.length > cacheBudget) {
        _remove(_cache.keys.first);
      }
      _cache[photo.id] = (bytes: result.bytes, expiry: photo.expiresAt);
      _cachedBytes += result.bytes.length;
      download.result.complete(result.bytes);
    } catch (error) {
      if (!download.result.isCompleted) download.result.complete(null);
      if (!_disposed && _access() == download.access && error is JamApiError) {
        if (error.code == 'ROOM_ENDED' || error.code == 'INVALID_CREDENTIAL') {
          _revoked();
        } else if (error.code == 'MEDIA_EXPIRED') {
          _unavailable.add(photo.id);
          _remove(photo.id);
          revokedPhoto.value = photo.id;
          notifyListeners();
        }
      }
    } finally {
      if (identical(_downloads[photo.id], download)) {
        _downloads.remove(photo.id);
      }
      _activeDownloads--;
      _pump();
    }
  }

  void _cancelDownload(_PhotoDownload download) {
    _downloads.remove(download.photo.id);
    _waiting.remove(download);
    download.request.cancel();
    if (!download.result.isCompleted) download.result.complete(null);
  }

  void _remove(String id) {
    _cachedBytes -= _cache.remove(id)?.bytes.length ?? 0;
  }

  @override
  void dispose() {
    reset();
    _disposed = true;
    clock.dispose();
    revokedPhoto.dispose();
    super.dispose();
  }
}

String jamPhotoTimeLeft(int milliseconds) => milliseconds >= 60000
    ? '${milliseconds ~/ 60000} min left'
    : '${milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000} sec left';
