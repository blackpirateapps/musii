import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AppUpdateRelease {
  const AppUpdateRelease._({
    required this.version,
    required this.assetId,
    required this.size,
    required this.downloadUrl,
    required this.sha256Digest,
  });

  final String version;
  final int assetId;
  final int size;
  final Uri downloadUrl;
  final String? sha256Digest;
}

class AppUpdateException implements Exception {
  const AppUpdateException(this.message);

  final String message;
}

class GitHubAppUpdates {
  GitHubAppUpdates(
    this._client, {
    Future<Directory> Function() cacheDirectory = getTemporaryDirectory,
  }) : _cacheDirectory = cacheDirectory;

  static final _latestRelease = Uri.https(
    'api.github.com',
    '/repos/blackpirateapps/musii/releases/latest',
  );
  static final _versionPattern = RegExp(
    r'^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?$',
  );
  static final _digestPattern = RegExp(r'^sha256:([a-fA-F0-9]{64})$');
  static const _networkTimeout = Duration(seconds: 30);
  static const _githubHeaders = {
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'Musii',
  };

  final http.Client _client;
  final Future<Directory> Function() _cacheDirectory;

  Future<AppUpdateRelease?> check({
    required String installedVersion,
    required List<String> supportedAbis,
  }) async {
    final response = await _client
        .get(_latestRelease, headers: _githubHeaders)
        .timeout(_networkTimeout);
    if (response.statusCode == HttpStatus.notFound) return null;
    if (response.statusCode != HttpStatus.ok) {
      throw const AppUpdateException('Could not check GitHub for updates.');
    }

    final release = jsonDecode(utf8.decode(response.bodyBytes));
    if (release is! Map<String, dynamic>) {
      throw const AppUpdateException('GitHub returned invalid release data.');
    }
    if (release['draft'] == true || release['prerelease'] == true) return null;

    final tag = release['tag_name'];
    final installed = _versionPattern.firstMatch(installedVersion);
    final available = tag is String && tag.startsWith('v')
        ? _versionPattern.firstMatch(tag.substring(1))
        : null;
    if (installed == null || available == null || available[4] != null) {
      throw const AppUpdateException('Could not compare Musii versions.');
    }

    if (!_isNewer(available, installed)) {
      await _cleanDownloads();
      return null;
    }

    final assets = release['assets'];
    if (assets is List) {
      for (final abi in supportedAbis) {
        final name = 'app-$abi-release.apk';
        final url = Uri.https(
          'github.com',
          '/blackpirateapps/musii/releases/download/$tag/$name',
        );
        for (final asset in assets.whereType<Map<String, dynamic>>()) {
          final id = asset['id'];
          final size = asset['size'];
          if (asset['name'] != name ||
              asset['state'] != 'uploaded' ||
              asset['browser_download_url'] != url.toString() ||
              id is! int ||
              id <= 0 ||
              size is! int ||
              size <= 0) {
            continue;
          }
          final digest = asset['digest'];
          final sha256Digest = digest is String
              ? _digestPattern.firstMatch(digest)?.group(1)?.toLowerCase()
              : null;
          if (digest != null && sha256Digest == null) continue;
          return AppUpdateRelease._(
            version: available[0]!,
            assetId: id,
            size: size,
            downloadUrl: url,
            sha256Digest: sha256Digest,
          );
        }
      }
    }
    throw const AppUpdateException(
      'This release has no APK compatible with your device.',
    );
  }

  Future<File> download(
    AppUpdateRelease release, {
    required Future<void> cancel,
    required void Function(double fraction) onProgress,
  }) async {
    final directory = await _updateDirectory();
    await directory.create(recursive: true);
    final apk = File(p.join(directory.path, '${release.assetId}.apk'));
    if (await _matchesRelease(apk, release)) return apk;

    final partial = File('${apk.path}.partial');
    final abort = Completer<void>();
    unawaited(
      cancel.then((_) {
        if (!abort.isCompleted) abort.complete();
      }),
    );
    try {
      final request = http.AbortableRequest(
        'GET',
        release.downloadUrl,
        abortTrigger: abort.future,
      )..headers['User-Agent'] = 'Musii';
      final response = await _client.send(request).timeout(_networkTimeout);
      if (response.statusCode != HttpStatus.ok) {
        throw const AppUpdateException('GitHub could not provide the APK.');
      }

      final output = await partial.open(mode: FileMode.write);
      try {
        var received = 0;
        await for (final chunk in response.stream.timeout(_networkTimeout)) {
          received += chunk.length;
          if (received > release.size) {
            throw const AppUpdateException('The APK failed verification.');
          }
          await output.writeFrom(chunk);
          onProgress(received / release.size);
        }
      } finally {
        await output.close();
      }

      if (!await _matchesRelease(partial, release)) {
        throw const AppUpdateException('The APK failed verification.');
      }
      if (abort.isCompleted) {
        throw http.RequestAbortedException(release.downloadUrl);
      }
      await partial.rename(apk.path);
      await _cleanDownloads(keep: apk.path);
      return apk;
    } finally {
      if (!abort.isCompleted) abort.complete();
      await _deleteIfPresent(partial);
    }
  }

  static bool _isNewer(Match available, Match installed) {
    for (var index = 1; index <= 3; index++) {
      final comparison = BigInt.parse(available[index]!)
          .compareTo(BigInt.parse(installed[index]!));
      if (comparison != 0) return comparison > 0;
    }
    return installed[4] != null;
  }

  Future<Directory> _updateDirectory() async =>
      Directory(p.join((await _cacheDirectory()).path, 'app-updates'));

  static Future<bool> _matchesRelease(
    File apk,
    AppUpdateRelease release,
  ) async {
    if (!await apk.exists() || await apk.length() != release.size) return false;
    final digest = release.sha256Digest;
    return digest == null ||
        (await sha256.bind(apk.openRead()).first).toString() == digest;
  }

  Future<void> _cleanDownloads({String? keep}) async {
    try {
      final directory = await _updateDirectory();
      if (!await directory.exists()) return;
      await for (final entry in directory.list()) {
        if (entry is File && entry.path != keep) await _deleteIfPresent(entry);
      }
    } on FileSystemException {
      // Android can clear the app cache while a check is in progress.
    }
  }

  static Future<void> _deleteIfPresent(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Cleanup is best effort.
    }
  }
}
