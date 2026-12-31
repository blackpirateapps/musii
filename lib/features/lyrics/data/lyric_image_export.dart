import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/error/failures.dart';
import '../../../core/filesystem/app_file_system.dart';
import '../../../core/result/result.dart';

enum LyricImageDestination { share, save }

typedef LyricImageDelivery = Future<bool> Function(
  LyricImageDestination destination,
  String fileName,
);

final _owned = RegExp(r'^Musii-\d+-[0-9a-f]{24}\.png(?:\.partial)?$');

class LyricImageExporter {
  LyricImageExporter({
    required this.fileSystem,
    this.cacheRoot = getTemporaryDirectory,
    this.deliver = _deliver,
    this.now = DateTime.now,
    this.maxBytes = 48 * 1024 * 1024,
  });

  final AppFileSystem fileSystem;
  final Future<Directory> Function() cacheRoot;
  final LyricImageDelivery deliver;
  final DateTime Function() now;
  final int maxBytes;

  bool _busy = false;
  static const _channel = MethodChannel('musii/lyric_images');

  static Future<bool> _deliver(
    LyricImageDestination destination,
    String name,
  ) async => await _channel.invokeMethod<bool>(destination.name, name) ?? false;

  Future<Result<bool, AppFailure>> export({
    required LyricImageDestination destination,
    required bool Function() stillAllowed,
    required Future<Uint8List?> Function() render,
  }) async {
    if (_busy) {
      return const Result.failure(
        ValidationFailure('An export is already in progress.'),
      );
    }
    _busy = true;
    File? file;
    File? partial;
    var keepForRecipient = false;
    try {
      if (!stillAllowed()) return const Result.success(false);
      final bytes = await render();
      if (!stillAllowed()) return const Result.success(false);
      if (bytes == null) {
        return const Result.failure(
          ValidationFailure('Couldn’t render the card. Try again.'),
        );
      }
      final dir = Directory(p.join((await cacheRoot()).path, 'lyric_images'));
      await dir.create(recursive: true);
      final timestamp = now();
      final retained = await _clean(dir, timestamp);
      if (retained + bytes.length > maxBytes) {
        return const Result.failure(
          CacheFailure('The lyrics image cache is full. Try again later.'),
        );
      }
      final random = Random.secure();
      final suffix = List.generate(
        12,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      final name = 'Musii-${timestamp.millisecondsSinceEpoch}-$suffix.png';
      partial = File(p.join(dir.path, '$name.partial'));
      await partial.create(exclusive: true);
      await partial.writeAsBytes(bytes, flush: true);
      file = await fileSystem.atomicCommitFile(
        partial,
        File(p.join(dir.path, name)),
      );
      if (!stillAllowed()) return const Result.success(false);

      final completed = await deliver(destination, name);
      // The chooser can report cancellation before a target has read the URI.
      keepForRecipient = destination == LyricImageDestination.share;
      return Result.success(completed);
    } on MissingPluginException {
      return const Result.failure(
        ValidationFailure('Image sharing is unavailable on this device.'),
      );
    } on PlatformException catch (error) {
      return Result.failure(switch (error.code) {
        'PERMISSION' => const AuthorizationFailure(
          'Allow storage access to save the image, then try again.',
        ),
        'NO_SPACE' => const CacheFailure('Free some storage and try again.'),
        'NO_TARGET' => const ValidationFailure(
          'No app is available to share this image. You can save it instead.',
        ),
        'UNAVAILABLE' => const ValidationFailure(
          'Image sharing is temporarily unavailable. Try again.',
        ),
        _ => const CacheFailure('Couldn’t export the image. Try again.'),
      });
    } on FileSystemException catch (error) {
      return Result.failure(
        CacheFailure(
          error.osError?.errorCode == 28
              ? 'Free some storage and try again.'
              : 'Couldn’t write the image. Try again.',
        ),
      );
    } catch (_) {
      return const Result.failure(
        CacheFailure('Couldn’t export the image. Try again.'),
      );
    } finally {
      await _delete(partial);
      if (!keepForRecipient) await _delete(file);
      _busy = false;
    }
  }

  Future<int> _clean(Directory dir, DateTime timestamp) async {
    var retained = 0;
    await for (final entry in dir.list(followLinks: false)) {
      if (entry is! File || !_owned.hasMatch(p.basename(entry.path))) continue;
      final stat = await entry.stat();
      if (timestamp.difference(stat.modified) >= const Duration(hours: 24) &&
          await _delete(entry)) {
        continue;
      }
      retained += stat.size;
    }
    return retained;
  }

  Future<bool> _delete(File? file) async {
    if (file == null) return true;
    try {
      await file.delete();
      return true;
    } on FileSystemException {
      return false;
    }
  }
}
