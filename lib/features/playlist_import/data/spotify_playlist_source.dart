import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/error/failures.dart';
import '../domain/playlist_import.dart';
import 'file_playlist_source.dart';

const spotifyRedirectUri = 'http://127.0.0.1:43827/spotify/callback';
const _scope = 'playlist-read-private';
const _configuredClientId = String.fromEnvironment('SPOTIFY_CLIENT_ID');
const _configuredApproval = bool.fromEnvironment(
  'SPOTIFY_PLAYLIST_IMPORT_APPROVED',
);
final _playlistId = RegExp(r'^[A-Za-z0-9]{22}$');

String? spotifyPlaylistId(String input) {
  final value = input.trim();
  final spotifyUri = RegExp(r'^spotify:playlist:([A-Za-z0-9]{22})$')
      .firstMatch(value);
  if (spotifyUri != null) return spotifyUri[1];
  if (value.length > 2048 || !value.startsWith('https://open.spotify.com/')) {
    return null;
  }
  final uri = Uri.tryParse(value);
  if (uri == null || uri.authority != 'open.spotify.com' || uri.hasFragment) {
    return null;
  }
  final match = RegExp(r'^/playlist/([A-Za-z0-9]{22})/?$').firstMatch(uri.path);
  return match?[1];
}

typedef SpotifyPlaylistSummary = ({String id, String name, int? count});
typedef _SpotifySession = ({
  String owner,
  String access,
  String refresh,
  DateTime expires,
});

class SpotifyPlaylistSource implements PlaylistImportSource<String> {
  SpotifyPlaylistSource({
    http.Client? client,
    String clientId = _configuredClientId,
    bool approved = _configuredApproval,
    Future<bool> Function(Uri)? openBrowser,
  }) : _client = client ?? http.Client(),
       _clientId = clientId.trim(),
       _approved = approved,
       _openBrowser =
           openBrowser ??
           ((uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

  final http.Client _client;
  final String _clientId;
  final bool _approved;
  final Future<bool> Function(Uri) _openBrowser;
  _SpotifySession? _session;
  Completer<String>? _callback;
  Future<_SpotifySession>? _refreshing;
  bool _signingIn = false;
  int _revision = 0;
  DateTime? _retryAfter;

  bool get available =>
      _approved && RegExp(r'^[A-Za-z0-9]{32}$').hasMatch(_clientId);
  String? get owner => _session?.owner;

  void cancelSignIn() {
    _revision++;
    final callback = _callback;
    if (callback != null && !callback.isCompleted) {
      callback.completeError(
        const AuthenticationFailure('Spotify sign-in was cancelled.'),
      );
    }
  }

  void disconnect() {
    cancelSignIn();
    _session = null;
    _refreshing = null;
  }

  void dispose() {
    disconnect();
    _client.close();
  }

  Future<void> connect() async {
    if (!available) {
      throw const AuthorizationFailure(
        'Spotify import is unavailable in this build.',
      );
    }
    if (_signingIn) {
      throw const AuthenticationFailure('Spotify sign-in is already open.');
    }
    if (_session != null) return;
    _signingIn = true;
    final revision = _revision;
    HttpServer? server;
    try {
      final verifier = _random();
      final state = _random();
      final challenge = base64Url
          .encode(sha256.convert(ascii.encode(verifier)).bytes)
          .replaceAll('=', '');
      final redirect = Uri.parse(spotifyRedirectUri);
      try {
        server = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          redirect.port,
        );
      } on SocketException {
        throw const AuthenticationFailure(
          'The Spotify callback could not open. Close other Spotify sign-ins and try again.',
        );
      }
      _checkRevision(revision);
      final callback = _callback = Completer<String>();
      final result = callback.future.timeout(
        const Duration(minutes: 3),
        onTimeout: () => throw const AuthenticationFailure(
          'Spotify sign-in timed out. Try again.',
        ),
      );
      // Observe cancellation even while launching the browser.
      unawaited(result.then<void>((_) {}, onError: (Object _) {}));
      server.listen((request) async {
        final query = request.uri.queryParametersAll;
        final correct =
            request.method == 'GET' &&
            request.headers.value(HttpHeaders.hostHeader) ==
                redirect.authority &&
            request.uri.path == redirect.path &&
            query['state']?.length == 1 &&
            query['state']!.single == state &&
            !callback.isCompleted;
        final code = query['code']?.singleOrNull;
        final accepted =
            correct &&
            query['error'] == null &&
            code != null &&
            code.isNotEmpty &&
            code.length <= 2048;
        request.response
          ..statusCode = correct ? 200 : 400
          ..headers.contentType = ContentType.text
          ..headers.set('Cache-Control', 'no-store')
          ..headers.set('Referrer-Policy', 'no-referrer')
          ..write(
            accepted
                ? 'Spotify sign-in received. Return to Musii to continue.'
                : correct
                ? 'Spotify sign-in was cancelled. Return to Musii.'
                : 'Invalid callback.',
          );
        await request.response.close();
        if (!correct || callback.isCompleted) return;
        if (accepted) {
          callback.complete(code);
        } else {
          callback.completeError(
            const AuthenticationFailure(
              'Spotify sign-in was cancelled or denied.',
            ),
          );
        }
      });
      final authorize = Uri.https('accounts.spotify.com', '/authorize', {
        'client_id': _clientId,
        'response_type': 'code',
        'redirect_uri': spotifyRedirectUri,
        'scope': _scope,
        'state': state,
        'code_challenge_method': 'S256',
        'code_challenge': challenge,
        'show_dialog': 'true',
      });
      if (!await _openBrowser(authorize) && !callback.isCompleted) {
        callback.completeError(
          const AuthenticationFailure('Open a browser to connect Spotify.'),
        );
      }
      final code = await result;
      _checkRevision(revision);
      final tokens = await _token({
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': spotifyRedirectUri,
        'code_verifier': verifier,
      });
      final profile = await _request(
        Uri.https('api.spotify.com', '/v1/me'),
        bearer: tokens.access,
      );
      final owner = profile['id'];
      if (owner is! String || owner.isEmpty || owner.length > 200) {
        throw const AuthorizationFailure(
          'Spotify could not verify this account.',
        );
      }
      _checkRevision(revision);
      _session = (
        owner: owner,
        access: tokens.access,
        refresh: tokens.refresh,
        expires: tokens.expires,
      );
    } finally {
      _callback = null;
      _signingIn = false;
      await server?.close(force: true);
    }
  }

  Future<List<SpotifyPlaylistSummary>> listOwned() async {
    final session = await _current();
    final summaries = <SpotifyPlaylistSummary>[];
    final seen = <String>{};
    await for (final item in _pages(
      '/v1/me/playlists',
      session.owner,
      maxItems: 5000,
    )) {
      final id = item['id'];
      if (!_owned(item, session.owner) ||
          id is! String ||
          !_playlistId.hasMatch(id) ||
          !seen.add(id)) {
        continue;
      }
      final tracks = item['items'] ?? item['tracks'];
      summaries.add((
        id: id,
        name: importText(item['name'], fallback: 'Spotify playlist'),
        count: tracks is Map && tracks['total'] is int
            ? tracks['total'] as int
            : null,
      ));
    }
    _requireOwner(session.owner);
    return summaries;
  }

  @override
  Future<List<ImportSnapshot>> read(String input) async {
    final id = spotifyPlaylistId(input);
    if (id == null) {
      throw const ValidationFailure(
        'Use the full link to your own Spotify playlist.',
      );
    }
    final session = await _current();
    final owner = session.owner;
    final path = '/v1/playlists/$id';
    final uri = Uri.https('api.spotify.com', path, {
      'fields': 'id,name,owner(id),snapshot_id,collaborative',
    });
    final before = await _get(uri, owner);
    if (!_owned(before, owner) || before['id'] != id) {
      throw const AuthorizationFailure(
        'You can import playlists owned by your connected Spotify account.',
      );
    }
    final snapshot = before['snapshot_id'];
    if (snapshot is! String || snapshot.isEmpty) {
      throw const AuthorizationFailure(
        'Spotify did not provide a verifiable playlist revision.',
      );
    }
    final songs = <ImportSong>[];
    await for (final item in _pages(
      '$path/items',
      owner,
      maxItems: FilePlaylistSource.maxSongs,
    )) {
      songs.add(spotifySong(item));
    }
    final after = await _get(uri, owner);
    if (!_owned(after, owner) || after['snapshot_id'] != snapshot) {
      throw const ValidationFailure(
        'The playlist changed while loading. Open it again to refresh.',
      );
    }
    if (songs.isEmpty) {
      throw const ValidationFailure('This Spotify playlist is empty.');
    }
    _requireOwner(owner);
    final key = sha256.convert(utf8.encode(jsonEncode([owner, id, snapshot])));
    return [
      ImportSnapshot(
        key: 'spotify:$key',
        name: importText(before['name'], fallback: 'Spotify playlist'),
        songs: songs,
        spotifyId: id,
        owner: owner,
      ),
    ];
  }

  bool _owned(Map item, String owner) {
    final record = item['owner'];
    return record is Map &&
        record['id'] == owner &&
        item['collaborative'] != true;
  }

  Stream<Map> _pages(
    String path,
    String owner, {
    required int maxItems,
  }) async* {
    var offset = 0;
    int? expected;
    final seen = <int>{};
    while (true) {
      if (!seen.add(offset) || seen.length > 250) {
        throw const NetworkFailure(
          'Spotify returned repeating pages. Open the playlist again.',
        );
      }
      final page = await _get(
        Uri.https('api.spotify.com', path, {
          'limit': '50',
          'offset': '$offset',
          if (path.endsWith('/items')) 'additional_types': 'track,episode',
        }),
        owner,
      );
      final items = page['items'];
      final total = page['total'];
      if (items is! List ||
          items.length > 50 ||
          total is! int ||
          total < 0 ||
          page['offset'] != offset ||
          (expected != null && expected != total)) {
        throw const NetworkFailure(
          'Spotify returned an incomplete list. Try again.',
        );
      }
      expected = total;
      if (total > maxItems) {
        throw const ValidationFailure(
          'Spotify returned more than 5,000 entries.',
        );
      }
      for (final item in items) {
        if (item != null && item is! Map) {
          throw const NetworkFailure(
            'Spotify returned an incomplete list. Try again.',
          );
        }
        yield item is Map ? item : const {};
      }
      final next = page['next'];
      final count = offset + items.length;
      if (next == null && count == total) return;
      final nextUri = next is String ? Uri.tryParse(next) : null;
      if (items.isEmpty ||
          count >= total ||
          nextUri == null ||
          nextUri.scheme != 'https' ||
          nextUri.authority != 'api.spotify.com' ||
          nextUri.path != path ||
          nextUri.hasFragment ||
          nextUri.queryParametersAll['offset']?.singleOrNull != '$count') {
        throw const NetworkFailure(
          'Spotify returned an incomplete list. Try again.',
        );
      }
      offset = count;
    }
  }

  Future<Map> _get(Uri uri, String owner) async {
    final revision = _revision;
    final session = await _current();
    _requireOwner(owner);
    final data = await _request(uri, bearer: session.access);
    _checkRevision(revision);
    return data;
  }

  void _requireOwner(String owner) {
    if (this.owner != owner) {
      throw const AuthenticationFailure(
        'Reconnect the Spotify account that owns this playlist.',
      );
    }
  }

  void _checkRevision(int revision) {
    if (revision != _revision) {
      throw const AuthenticationFailure(
        'The Spotify connection changed. Try again.',
      );
    }
  }

  Future<_SpotifySession> _current() async {
    if (!available) {
      throw const AuthorizationFailure(
        'Spotify import is unavailable in this build.',
      );
    }
    final session = _session;
    if (session == null) {
      throw const AuthenticationFailure(
        'Connect Spotify to open this playlist.',
      );
    }
    if (session.expires.isAfter(
      DateTime.now().add(const Duration(minutes: 1)),
    )) {
      return session;
    }
    if (_refreshing case final refresh?) return refresh;
    final pending = _refreshing = _refresh(session);
    try {
      return await pending;
    } finally {
      if (identical(_refreshing, pending)) _refreshing = null;
    }
  }

  Future<_SpotifySession> _refresh(_SpotifySession session) async {
    final revision = _revision;
    try {
      final token = await _token({
        'grant_type': 'refresh_token',
        'refresh_token': session.refresh,
      }, fallbackRefresh: session.refresh);
      _checkRevision(revision);
      return _session = (
        owner: session.owner,
        access: token.access,
        refresh: token.refresh,
        expires: token.expires,
      );
    } on AuthenticationFailure {
      if (_revision == revision) _session = null;
      rethrow;
    }
  }

  Future<({String access, String refresh, DateTime expires})> _token(
    Map<String, String> fields, {
    String? fallbackRefresh,
  }) async {
    final data = await _request(
      Uri.https('accounts.spotify.com', '/api/token'),
      fields: {'client_id': _clientId, ...fields},
    );
    final access = data['access_token'];
    final refresh = data['refresh_token'] ?? fallbackRefresh;
    final expiry = data['expires_in'];
    final scopes = data['scope'];
    if (access is! String ||
        access.isEmpty ||
        refresh is! String ||
        refresh.isEmpty ||
        expiry is! int ||
        expiry <= 0 ||
        (scopes == null
            ? fallbackRefresh == null
            : scopes is! String || !scopes.split(' ').contains(_scope))) {
      throw const AuthenticationFailure(
        'Spotify did not grant private playlist read access.',
      );
    }
    return (
      access: access,
      refresh: refresh,
      expires: DateTime.now().add(Duration(seconds: min(expiry, 86400))),
    );
  }

  Future<Map> _request(
    Uri url, {
    String? bearer,
    Map<String, String>? fields,
  }) async {
    final cooldown = _retryAfter;
    if (cooldown != null && cooldown.isAfter(DateTime.now())) {
      final seconds = cooldown.difference(DateTime.now()).inSeconds + 1;
      throw NetworkFailure(
        'Spotify is rate limiting requests. Retry in $seconds seconds.',
      );
    }
    try {
      return await (() async {
        final request = http.Request(fields == null ? 'GET' : 'POST', url)
          ..followRedirects = false
          ..headers['Accept'] = 'application/json';
        if (bearer != null) request.headers['Authorization'] = 'Bearer $bearer';
        if (fields != null) request.bodyFields = fields;
        final response = await _client.send(request);
        if (response.statusCode != 200) {
          unawaited(response.stream.listen((_) {}).cancel());
          switch (response.statusCode) {
            case 401:
            case 400 when fields != null:
              // Reconnect explicitly if an access token is rejected ahead of expiry.
              if (bearer != null && _session?.access == bearer) _session = null;
              throw const AuthenticationFailure(
                'Spotify authorization expired or was denied. Connect again.',
              );
            case 403:
              throw const AuthorizationFailure(
                'Spotify denied access for this account or app tier. Check the app’s Spotify access or import a file.',
              );
            case 404:
              throw const AuthorizationFailure(
                'Spotify could not find an accessible playlist. It may be private, deleted, or editorial. Try an eligible playlist or import a file.',
              );
            case 429:
              final delay = int.tryParse(response.headers['retry-after'] ?? '');
              _retryAfter = DateTime.now().add(
                Duration(seconds: delay != null && delay > 0 ? delay : 10),
              );
              throw NetworkFailure(
                delay == null || delay <= 0
                    ? 'Spotify is rate limiting requests. Wait and retry.'
                    : 'Spotify is rate limiting requests. Retry in $delay seconds.',
              );
            default:
              throw const NetworkFailure(
                'Spotify could not load the playlist. Try again.',
              );
          }
        }
        final bytes = <int>[];
        await for (final part in response.stream) {
          if (bytes.length + part.length > 2 * 1024 * 1024) {
            throw const NetworkFailure(
              'Spotify returned an oversized response.',
            );
          }
          bytes.addAll(part);
        }
        final data = jsonDecode(utf8.decode(bytes));
        if (data is Map) return data;
        throw const FormatException('Invalid response');
      })().timeout(const Duration(seconds: 25));
    } on AppFailure {
      rethrow;
    } catch (_) {
      throw const NetworkFailure(
        'Spotify could not load the playlist. Check your connection and retry.',
      );
    }
  }

  static String _random() {
    final random = Random.secure();
    return base64Url
        .encode(List.generate(32, (_) => random.nextInt(256)))
        .replaceAll('=', '');
  }
}
