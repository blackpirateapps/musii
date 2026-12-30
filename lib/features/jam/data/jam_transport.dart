import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
