import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:musii/features/app_update/data/android_app_updates.dart';
import 'package:musii/features/app_update/data/github_app_updates.dart';
import 'package:musii/features/app_update/presentation/app_update_flow.dart';

class _Updates extends GitHubAppUpdates {
  _Updates(super.client);

  int downloads = 0;

  @override
  Future<File> download(
    AppUpdateRelease release, {
    required Future<void> cancel,
    required void Function(double fraction) onProgress,
  }) async {
    downloads++;
    onProgress(1);
    return File('/cache/app-updates/${release.assetId}.apk');
  }
}

void main() {
  testWidgets(
    'prompts for download and install, then checks Android permission',
    (tester) async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'tag_name': 'v1.1.0',
            'assets': [
              {
                'id': 10,
                'size': 10 * 1024 * 1024,
                'name': 'app-arm64-v8a-release.apk',
                'state': 'uploaded',
                'browser_download_url': 'https://github.com/blackpirateapps/musii/releases/download/v1.1.0/app-arm64-v8a-release.apk',
              },
            ],
          }),
          200,
        ),
      );
      addTearDown(client.close);
      final updates = _Updates(client);
      final flow = AppUpdateFlow(updates, const AndroidAppUpdates());
      const channel = MethodChannel('musii/app_update');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <String>[];
      var grantInSettings = false;
      var granted = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'getInstalledApp':
            return {
              'version': '1.0.0',
              'buildNumber': 2,
              'supportedAbis': ['arm64-v8a'],
            };
          case 'openInstallPermissionSettings':
            granted = grantInSettings;
            return granted;
          case 'openInstaller':
            expect(call.arguments, {
              'path': '/cache/app-updates/10.apk',
              'version': '1.1.0',
            });
            return granted;
          default:
            fail('Unexpected method ${call.method}');
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => flow.check(context, automatic: true),
              child: const Text('Start'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.text('Musii 1.1.0 Available'), findsOneWidget);
      expect(updates.downloads, 0);

      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(find.text('Update Ready to Install'), findsOneWidget);
      expect(updates.downloads, 1);
      expect(calls, ['getInstalledApp']);

      await tester.tap(find.text('Install'));
      await tester.pumpAndSettle();
      expect(find.text('Open Settings'), findsOneWidget);
      expect(calls.last, 'openInstaller');
      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Open Settings'), findsOneWidget);
      expect(calls.last, 'openInstallPermissionSettings');

      grantInSettings = true;
      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();
      expect(calls, [
        'getInstalledApp',
        'openInstaller',
        'openInstallPermissionSettings',
        'openInstallPermissionSettings',
        'openInstaller',
      ]);
      expect(find.text('Update Ready to Install'), findsNothing);
      expect(updates.downloads, 1);
    },
  );
}
