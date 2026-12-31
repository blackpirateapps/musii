import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/features/playlist_import/data/spotify_playlist_source.dart';

const _owned = 'AAAAAAAAAAAAAAAAAAAAAA';
const _other = 'BBBBBBBBBBBBBBBBBBBBBB';
const _clientId = '00000000000000000000000000000000';
const _owner = 'fixture-owner';

Map<String, Object?> _playlist(
  String id, {
  String owner = _owner,
  String revision = 'rev',
}) => {
  'id': id,
  'name': 'Fixture playlist',
  'owner': {'id': owner},
  'snapshot_id': revision,
  'collaborative': false,
  'items': {'total': 3},
};

Map<String, Object?> _item(String title) => {
  'item': {
    'id': _owned,
    'type': 'track',
    'name': title,
    'artists': [
      {'name': 'Example Artist'},
    ],
    'duration_ms': 160000,
  },
};

http.Response _json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<int> _callback(Uri callback, Map<String, String> fields) async {
  final browser = HttpClient();
  try {
    final request = await browser.getUrl(
      callback.replace(queryParameters: fields),
    );
    final response = await request.close();
    await response.drain<void>();
    return response.statusCode;
  } finally {
    browser.close(force: true);
  }
}

void main() {
  test('PKCE authorizes owned playlists, checks state and preserves paginated order', () async {
    Uri? authorization;
    final calls = <String>[];
    final client = MockClient((request) async {
      expect(request.followRedirects, isFalse);
      calls.add(request.url.path);
      expect(request.url.scheme, 'https');
      switch (request.url.path) {
        case '/api/token':
          expect(request.url.host, 'accounts.spotify.com');
          expect(request.bodyFields['redirect_uri'], spotifyRedirectUri);
          expect(request.bodyFields['code'], 'fixture-code');
          expect(request.bodyFields['client_secret'], isNull);
          final verifier = request.bodyFields['code_verifier']!;
          final challenge = base64Url
              .encode(sha256.convert(ascii.encode(verifier)).bytes)
              .replaceAll('=', '');
          expect(authorization!.queryParameters['code_challenge'], challenge);
          return _json({
            'access_token': 'fixture-access',
            'refresh_token': 'fixture-refresh',
            'expires_in': 3600,
            'scope': 'playlist-read-private',
          });
        case '/v1/me':
          expect(request.headers['authorization'], 'Bearer fixture-access');
          return _json({'id': _owner});
        case '/v1/me/playlists':
          return _json({
            'offset': 0,
            'total': 2,
            'next': null,
            'items': [
              _playlist(_owned),
              _playlist(_other, owner: 'someone else'),
            ],
          });
        case '/v1/playlists/$_owned':
          return _json(_playlist(_owned));
        case '/v1/playlists/$_other':
          return _json(_playlist(_other, owner: 'someone else'));
        case '/v1/playlists/$_owned/items':
          final offset = request.url.queryParameters['offset'];
          if (offset == '0') {
            return _json({
              'offset': 0,
              'total': 3,
              'items': [_item('First')],
              'next':
                  'https://api.spotify.com/v1/playlists/$_owned/items?offset=1',
            });
          }
          expect(offset, '1');
          return _json({
            'offset': 1,
            'total': 3,
            'next': null,
            'items': [
              _item('First'),
              {'item': null},
            ],
          });
        default:
          fail('Unexpected request: ${request.url.path}');
      }
    });
    final source = SpotifyPlaylistSource(
      client: client,
      clientId: _clientId,
      approved: true,
      openBrowser: (uri) async {
        authorization = uri;
        expect(uri.host, 'accounts.spotify.com');
        expect(uri.queryParameters['scope'], 'playlist-read-private');
        expect(uri.queryParameters['code_challenge_method'], 'S256');
        final callback = Uri.parse(uri.queryParameters['redirect_uri']!);
        expect(
          await _callback(callback, {'code': 'ignored', 'state': 'wrong'}),
          400,
        );
        expect(
          await _callback(callback, {
            'code': 'fixture-code',
            'state': uri.queryParameters['state']!,
          }),
          200,
        );
        return true;
      },
    );
    addTearDown(source.dispose);

    await source.connect();
    expect(source.owner, _owner);
    expect((await source.listOwned()).map((item) => item.id), [_owned]);
    final snapshots = await source.read('spotify:playlist:$_owned');
    expect(snapshots.single.songs.map((song) => song.title), [
      'First',
      'First',
      'Unavailable source entry',
    ]);
    expect(snapshots.single.songs.last.unsupported, isNotNull);
    await expectLater(
      source.read('https://open.spotify.com/playlist/$_other'),
      throwsA(isA<AuthorizationFailure>()),
    );
    expect(calls, isNot(contains('/v1/playlists/$_other/items')));
    source.disconnect();
    expect(source.owner, isNull);
    await expectLater(
      source.listOwned(),
      throwsA(isA<AuthenticationFailure>()),
    );
  });

  test('a cancelled browser authorization exchanges no code', () async {
    final source = SpotifyPlaylistSource(
      client: MockClient((_) async => fail('No Spotify requests expected')),
      clientId: _clientId,
      approved: true,
      openBrowser: (uri) async {
        final callback = Uri.parse(uri.queryParameters['redirect_uri']!);
        expect(
          await _callback(callback, {
            'error': 'access_denied',
            'state': uri.queryParameters['state']!,
          }),
          200,
        );
        return true;
      },
    );
    addTearDown(source.dispose);
    await expectLater(source.connect(), throwsA(isA<AuthenticationFailure>()));
  });

  test('a client ID without the approval gate cannot authorize', () async {
    final source = SpotifyPlaylistSource(
      client: MockClient((_) async => fail('No Spotify requests expected')),
      clientId: _clientId,
      approved: false,
      openBrowser: (_) async => fail('No browser expected'),
    );
    addTearDown(source.dispose);
    await expectLater(source.connect(), throwsA(isA<AuthorizationFailure>()));
  });
}
