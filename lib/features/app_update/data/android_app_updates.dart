import 'dart:io';

import 'package:flutter/services.dart';

typedef InstalledApp = ({
  String version,
  int buildNumber,
  List<String> supportedAbis,
});

class AndroidAppUpdates {
  const AndroidAppUpdates();

  static const _channel = MethodChannel('musii/app_update');

  Future<InstalledApp> getInstalledApp() async {
    final info = (await _channel.invokeMapMethod<String, dynamic>(
      'getInstalledApp',
    ))!;
    return (
      version: info['version'] as String,
      buildNumber: info['buildNumber'] as int,
      supportedAbis: (info['supportedAbis'] as List).cast<String>(),
    );
  }

  Future<bool> openInstallPermissionSettings() async =>
      (await _channel.invokeMethod<bool>('openInstallPermissionSettings'))!;

  Future<bool> openInstaller(File apk, String version) async =>
      (await _channel.invokeMethod<bool>('openInstaller', {
        'path': apk.path,
        'version': version,
      }))!;
}
