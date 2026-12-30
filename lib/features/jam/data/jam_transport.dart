import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../domain/jam_protocol.dart';

class JamApiError implements Exception {
  const JamApiError(this.code);
  final String code;
}

class JamTransport {
  JamTransport(this.baseUrl);

  final Uri baseUrl;
  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 7);

  Uri _url([String path = '']) => baseUrl.replace(path: '/api/v1/rooms$path');

  Future<JamJson> post(
    String path, {
    JamMembership? credential,
    JamJson? data,
    String? accountToken,
  }) async {
    final uri = _url(path);
    final request = await _client
        .postUrl(uri)
        .timeout(const Duration(seconds: 8));
    request.followRedirects = false;
    if (credential != null) {
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${credential.credential}',
      );
    }
    if (accountToken != null) {
      request.headers.set('X-Musii-Account', accountToken);
    }
    if (data != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(data));
    }
    final response = await request.close().timeout(const Duration(seconds: 8));
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 8))) {
      if (bytes.length + chunk.length > jamMessageBytes) {
        throw const FormatException('Invalid Jam response');
      }
      bytes.addAll(chunk);
    }
    final result = jsonDecode(utf8.decode(bytes)) as JamJson;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw JamApiError(result['code'] as String? ?? 'INTERNAL_ERROR');
    }
    return result;
  }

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
    final operation = control ?? JamMediaRequest();
    final timer = Timer(const Duration(seconds: 35), operation.cancel);
    try {
      final request = await _client.openUrl(
        method,
        _url('/${member.roomId}/media$path'),
      );
      operation._onCancel = request.abort;
      operation._check();
      request.followRedirects = false;
      request.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer ${member.credential}')
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..set('X-Jam-Instance', instance);
      if (photo != null) {
        request.headers.contentType = ContentType.parse(mime!);
        request.bufferOutput = false;
        request.contentLength = photo.length;
        for (var start = 0; start < photo.length;) {
          operation._check();
          final end = (start + 64 * 1024).clamp(0, photo.length);
          request.add(Uint8List.sublistView(photo, start, end));
          await request.flush();
          start = end;
          onProgress?.call(start / photo.length);
        }
      } else if (data != null) {
        final encoded = utf8.encode(jsonEncode(data));
        request.headers.contentType = ContentType.json;
        request.contentLength = encoded.length;
        request.add(encoded);
      }
      final response = await request.close();
      final ok = response.statusCode >= 200 && response.statusCode < 300;
      final maxBytes = ok && length != null ? length : jamMessageBytes;
      final chunks = StreamIterator(response);
      operation._onCancel = () => unawaited(chunks.cancel());
      final bytes = BytesBuilder(copy: false);
      try {
        operation._check();
        if (response.contentLength > maxBytes) {
          throw const FormatException('Invalid Jam media response');
        }
        while (await chunks.moveNext()) {
          if (bytes.length + chunks.current.length > maxBytes) {
            throw const FormatException('Invalid Jam media response');
          }
          bytes.add(chunks.current);
        }
        operation._check();
      } finally {
        await chunks.cancel();
      }
      final value = bytes.takeBytes();
      if (!ok) {
        final error = jsonDecode(utf8.decode(value)) as JamJson;
        throw JamApiError(error['code'] as String? ?? 'INTERNAL_ERROR');
      }
      if (length != null && value.length != length) {
        throw const FormatException('Invalid Jam media response length');
      }
      return (bytes: value, mime: response.headers.contentType?.mimeType);
    } finally {
      timer.cancel();
      operation._onCancel = null;
    }
  }

  Future<WebSocket> connect(JamMembership membership) async {
    final reply = await post(
      '/${membership.roomId}/socket-ticket',
      credential: membership,
      data: {
        'songTurn': true,
        'sleepTimer': true,
        'largeQueue': true,
        'songReactions': true,
        'musiiProfiles': true,
        'chatTyping': true,
        'chatImages': true,
        'chatSongs': true,
        'chatSongMoments': true,
        'momentPlaybackOffsets': true,
      },
    );
    final uri = _url('/${membership.roomId}/ws')
        .replace(scheme: baseUrl.scheme == 'https' ? 'wss' : 'ws');
    final opening = WebSocket.connect(
      uri.toString(),
      protocols: [jamProtocol, 'ticket.${reply['ticket']}'],
      customClient: _client,
    );
    final socket = await opening.timeout(
      const Duration(seconds: 8),
      onTimeout: () {
        unawaited(
          opening.then<void>((lateSocket) async {
            await lateSocket.close();
          }, onError: (Object _) {}),
        );
        throw TimeoutException('Jam connection timed out');
      },
    );
    if (socket.protocol != jamProtocol) {
      unawaited(socket.close());
      throw const JamApiError('INVALID_PROTOCOL');
    }
    socket.pingInterval = const Duration(seconds: 20);
    return socket;
  }

  void dispose() => _client.close(force: true);
}

class JamMediaRequest {
  void Function()? _onCancel;
  bool _cancelled = false;

  void cancel() {
    _cancelled = true;
    _onCancel?.call();
  }

  void _check() {
    if (!_cancelled) return;
    _onCancel?.call();
    throw const JamApiError('MEDIA_CANCELLED');
  }
}
