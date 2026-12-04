import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/logging/app_logger.dart';
import '../data/android_app_updates.dart';
import '../data/github_app_updates.dart';

final appUpdateFlowProvider = Provider<AppUpdateFlow?>((ref) {
  if (!Platform.isAndroid) return null;
  final client = http.Client();
  ref.onDispose(client.close);
  return AppUpdateFlow(GitHubAppUpdates(client), const AndroidAppUpdates());
});

final installedAppProvider = FutureProvider<InstalledApp?>(
  (ref) => ref.watch(appUpdateFlowProvider)?.android.getInstalledApp(),
);

class AppUpdateFlow {
  AppUpdateFlow(this._github, this.android);

  final GitHubAppUpdates _github;
  final AndroidAppUpdates android;
  Future<AppUpdateRelease?>? _automaticCheck;
  bool _showingDialog = false;

  Future<void> check(BuildContext context, {bool automatic = false}) async {
    if (_showingDialog) return;
    if (!automatic) {
      final pending = _automaticCheck;
      _automaticCheck = null;
      await _showDialog(
        context,
        pending == null ? _checkForUpdate : () => pending,
      );
      return;
    }

    if (_automaticCheck != null) return;
    final pending = _automaticCheck = _checkForUpdate();
    try {
      final release = await pending;
      if (_automaticCheck != pending || release == null || !context.mounted) {
        return;
      }
      await _showDialog(context, () async => release);
    } catch (error) {
      AppLogger.debug(LogCategory.ui, 'Automatic update check failed', error);
    } finally {
      if (_automaticCheck == pending) _automaticCheck = null;
    }
  }

  Future<void> _showDialog(
    BuildContext context,
    Future<AppUpdateRelease?> Function() check,
  ) async {
    _showingDialog = true;
    try {
      await showCupertinoDialog<void>(
        context: context,
        builder: (_) =>
            _AppUpdateDialog(check: check, github: _github, android: android),
      );
    } finally {
      _showingDialog = false;
    }
  }

  Future<AppUpdateRelease?> _checkForUpdate() async {
    final installed = await android.getInstalledApp();
    return _github.check(
      installedVersion: installed.version,
      supportedAbis: installed.supportedAbis,
    );
  }
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({
    required this.check,
    required this.github,
    required this.android,
  });

  final Future<AppUpdateRelease?> Function() check;
  final GitHubAppUpdates github;
  final AndroidAppUpdates android;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  late final _check = widget.check();
  Completer<void>? _cancelDownload;
  double _progress = 0;
  File? _apk;
  bool _openingInstaller = false;
  bool _needsPermission = false;
  String? _error;

  @override
  void dispose() {
    final cancel = _cancelDownload;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    super.dispose();
  }

  Future<void> _download(AppUpdateRelease release) async {
    final cancel = Completer<void>();
    setState(() {
      _cancelDownload = cancel;
      _progress = 0;
      _error = null;
    });
    try {
      final apk = await widget.github.download(
        release,
        cancel: cancel.future,
        onProgress: (progress) {
          if (!mounted || cancel.isCompleted) return;
          setState(() => _progress = progress);
        },
      );
      if (mounted && !cancel.isCompleted) setState(() => _apk = apk);
    } catch (error) {
      if (mounted && !cancel.isCompleted) {
        setState(() {
          _error = error is AppUpdateException
              ? error.message
              : 'Could not download the update. Try again.';
        });
      }
    } finally {
      if (!cancel.isCompleted) cancel.complete();
      if (mounted) setState(() => _cancelDownload = null);
    }
  }

  Future<void> _install(AppUpdateRelease release, File apk) async {
    setState(() {
      _openingInstaller = true;
      _error = null;
    });
    try {
      if (_needsPermission &&
          !await widget.android.openInstallPermissionSettings()) {
        return;
      }
      if (!mounted) return;
      final opened = await widget.android.openInstaller(apk, release.version);
      if (!mounted) return;
      if (opened) {
        Navigator.pop(context);
      } else {
        setState(() => _needsPermission = true);
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message ?? 'Could not open the Android installer.';
        if (error.code == 'missing_apk') {
          _apk = null;
          _needsPermission = false;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open the Android installer.');
      }
    } finally {
      if (mounted) setState(() => _openingInstaller = false);
    }
  }

  CupertinoDialogAction _close(String label) => CupertinoDialogAction(
    onPressed: () => Navigator.pop(context),
    child: Text(label),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<AppUpdateRelease?>(
    future: _check,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return CupertinoAlertDialog(
          title: const Text('Checking for Updates…'),
          content: const CupertinoActivityIndicator(),
          actions: [_close('Cancel')],
        );
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        return CupertinoAlertDialog(
          title: const Text('Update Check Failed'),
          content: Text(
            error is AppUpdateException
                ? error.message
                : 'Could not check for updates. Try again later.',
          ),
          actions: [_close('OK')],
        );
      }
      final release = snapshot.data;
      if (release == null) {
        return CupertinoAlertDialog(
          title: const Text('No Update Available'),
          content: const Text(
            'No newer GitHub release is available for Musii.',
          ),
          actions: [_close('OK')],
        );
      }
      final cancel = _cancelDownload;
      if (cancel != null) {
        return PopScope(
          canPop: false,
          child: CupertinoAlertDialog(
            title: Text(
              cancel.isCompleted ? 'Cancelling…' : 'Downloading Update…',
            ),
            content: Text('${(_progress * 100).floor()}%'),
            actions: [
              CupertinoDialogAction(
                onPressed: cancel.isCompleted
                    ? null
                    : () => setState(cancel.complete),
                child: const Text('Cancel Download'),
              ),
            ],
          ),
        );
      }
      final apk = _apk;
      if (apk == null) {
        return CupertinoAlertDialog(
          title: Text('Musii ${release.version} Available'),
          content: Text(
            _error ??
                'Download the ${(release.size / (1024 * 1024)).toStringAsFixed(1)} MB update from GitHub?',
          ),
          actions: [
            _close('Later'),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => _download(release),
              child: Text(_error == null ? 'Download' : 'Retry Download'),
            ),
          ],
        );
      }
      return PopScope(
        canPop: !_openingInstaller,
        child: CupertinoAlertDialog(
          title: const Text('Update Ready to Install'),
          content: Text(
            _error ??
                (_needsPermission
                    ? 'In Android settings, turn on “Allow from this source” for Musii.'
                    : 'Open the Android installer to update to Musii ${release.version}.'),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: _openingInstaller
                  ? null
                  : () => Navigator.pop(context),
              child: const Text('Later'),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: _openingInstaller
                  ? null
                  : () => _install(release, apk),
              child: Text(_needsPermission ? 'Open Settings' : 'Install'),
            ),
          ],
        ),
      );
    },
  );
}
