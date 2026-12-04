import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:musii/features/app_update/data/github_app_updates.dart';

const _tag = 'v1.10.0';
const _apk = 'test apk';

Map<String, Object?> _asset(String abi, int id) => {
  'name': 'app-$abi-release.apk',
  'id': id,
  'state': 'uploaded',
  'size': _apk.length,
  'digest': 'sha256:${sha256.convert(utf8.encode(_apk))}',
  'browser_download_url':
      'https://github.com/blackpirateapps/musii/releases/download/$_tag/app-$abi-release.apk',
};

http.Response _release(List<Map<String, Object?>> assets) =>
    http.Response(jsonEncode({'tag_name': _tag, 'assets': assets}), 200);

void main() {
  late Directory cache;

  setUp(() async {
    cache = await Directory.systemTemp.createTemp('musii-updates');
    addTearDown(() => cache.delete(recursive: true));
  });

  GitHubAppUpdates updates(http.Client client) {
    addTearDown(client.close);
    return GitHubAppUpdates(client, cacheDirectory: () async => cache);
  }

  test('compares versions numerically and picks the preferred available ABI', () async {
    final service = updates(
      MockClient((request) async {
        expect(
          request.url.toString(),
          'https://api.github.com/repos/blackpirateapps/musii/releases/latest',
        );
        return _release([_asset('armeabi-v7a', 1), _asset('arm64-v8a', 2)]);
      }),
    );

    final release = await service.check(
      installedVersion: '1.9.5',
      supportedAbis: ['x86_64', 'arm64-v8a', 'armeabi-v7a'],
    );
    expect(release?.version, '1.10.0');
    expect(release?.assetId, 2);
    for (final installed in ['1.10.0', '1.11.0']) {
      expect(
        await service.check(
          installedVersion: installed,
          supportedAbis: ['arm64-v8a'],
        ),
        isNull,
      );
    }
  });

  test('handles an empty release feed and reports HTTP failures', () async {
    var status = 404;
    final service = updates(MockClient((_) async => http.Response('', status)));
    Future<AppUpdateRelease?> check() =>
        service.check(installedVersion: '1.0.0', supportedAbis: ['arm64-v8a']);

    expect(await check(), isNull);
    status = 403;
    await expectLater(check(), throwsA(isA<AppUpdateException>()));
  });

  test(
    'rejects incompatible APKs and asset URLs outside the Musii release',
    () async {
      final service = updates(
        MockClient(
          (_) async => _release([
            _asset('x86_64', 1),
            _asset('arm64-v8a', 2)
              ..['browser_download_url'] = 'https://example.com/app.apk',
          ]),
        ),
      );

      await expectLater(
        service.check(installedVersion: '1.0.0', supportedAbis: ['arm64-v8a']),
        throwsA(isA<AppUpdateException>()),
      );
    },
  );

  test(
    'rejects corrupted downloads and reuses only the verified APK',
    () async {
      var downloads = 0;
      final service = updates(
        MockClient((request) async {
          if (request.url.host == 'api.github.com') {
            return _release([_asset('arm64-v8a', 2)]);
          }
          return http.Response(++downloads == 1 ? 'bad file' : _apk, 200);
        }),
      );
      final release = (await service.check(
        installedVersion: '1.0.0',
        supportedAbis: ['arm64-v8a'],
      ))!;
      final cancellation = Completer<void>();
      final progress = <double>[];
      Future<File> download() => service.download(
        release,
        cancel: cancellation.future,
        onProgress: progress.add,
      );

      await expectLater(download(), throwsA(isA<AppUpdateException>()));
      final directory = Directory('${cache.path}/app-updates');
      expect(await directory.list().toList(), isEmpty);
      final apk = await download();
      expect(await apk.readAsString(), _apk);
      expect(progress.last, 1);
      expect((await download()).path, apk.path);
      expect(downloads, 2);
      await service.check(
        installedVersion: release.version,
        supportedAbis: ['arm64-v8a'],
      );
      expect(await directory.list().toList(), isEmpty);
    },
  );

  test(
    'cancellation aborts the download and removes the staging file',
    () async {
      final service = updates(
        MockClient.streaming((request, _) async {
          if (request.url.host == 'api.github.com') {
            final response = _release([_asset('arm64-v8a', 2)]);
            return http.StreamedResponse(Stream.value(response.bodyBytes), 200);
          }
          final download = request as http.AbortableRequest;
          return http.StreamedResponse(() async* {
            yield [1];
            await download.abortTrigger;
            throw http.RequestAbortedException(download.url);
          }(), 200);
        }),
      );
      final release = (await service.check(
        installedVersion: '1.0.0',
        supportedAbis: ['arm64-v8a'],
      ))!;
      final cancel = Completer<void>();
      await expectLater(
        service.download(
          release,
          cancel: cancel.future,
          onProgress: (_) => cancel.complete(),
        ),
        throwsA(isA<http.RequestAbortedException>()),
      );
      expect(
        await Directory('${cache.path}/app-updates').list().toList(),
        isEmpty,
      );
    },
  );
}
