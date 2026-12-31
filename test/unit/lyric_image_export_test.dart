import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/core/filesystem/app_file_system.dart';
import 'package:musii/features/lyrics/data/lyric_image_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late Directory cache;
  final bytes = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);

  setUp(() async {
    root = await Directory.systemTemp.createTemp('lyric_image_test_');
    cache = await Directory('${root.path}/lyric_images').create();
  });
  tearDown(() => root.delete(recursive: true));

  test('share atomically publishes a neutral name and retains even on chooser cancellation', () async {
    late File staged;
    final service = LyricImageExporter(
      fileSystem: AppFileSystem.instance,
      cacheRoot: () async => root,
      deliver: (destination, name) async {
        expect(destination, LyricImageDestination.share);
        expect(name, matches(RegExp(r'^Musii-\d+-[0-9a-f]{24}\.png$')));
        staged = File('${cache.path}/$name');
        expect(await staged.readAsBytes(), bytes);
        expect(await File('${staged.path}.partial').exists(), isFalse);
        return false;
      },
    );
    final outcome = await service.export(
      destination: LyricImageDestination.share,
      stillAllowed: () => true,
      render: () async => bytes,
    );
    expect(outcome.isSuccess, isTrue);
    expect(outcome.dataOrNull, isFalse);
    expect(await staged.exists(), isTrue);
  });

  test(
    'save keeps durable copy, cleans old owned files and bounds recent shares',
    () async {
      final clock = DateTime.now();
      final old = File('${cache.path}/Musii-1-000000000000000000000000.png');
      final partial = File('${old.path}.partial');
      final retained = File(
        '${cache.path}/Musii-2-000000000000000000000000.png',
      );
      final unrelated = File('${cache.path}/other.png');
      final saved = File('${root.path}/saved.png');
      for (final file in [old, partial, unrelated, retained]) {
        await file.writeAsBytes(bytes);
        if (file != retained) {
          await file.setLastModified(clock.subtract(const Duration(hours: 25)));
        }
      }
      var calls = 0;
      final service = LyricImageExporter(
        fileSystem: AppFileSystem.instance,
        cacheRoot: () async => root,
        now: () => clock,
        maxBytes: 16,
        deliver: (destination, name) async {
          calls++;
          final current = File('${cache.path}/$name');
          if (destination == LyricImageDestination.save) {
            await current.copy(saved.path);
          }
          return true;
        },
      );
      Future<bool> export(LyricImageDestination destination) async =>
          (await service.export(
            destination: destination,
            stillAllowed: () => true,
            render: () async => bytes,
          )).isSuccess;
      expect(await export(LyricImageDestination.save), isTrue);
      expect(await saved.readAsBytes(), bytes);
      expect(await cache.list().length, 2);
      expect(await old.exists(), isFalse);
      expect(await partial.exists(), isFalse);
      expect(await unrelated.exists(), isTrue);
      expect(await retained.exists(), isTrue);
      expect(await export(LyricImageDestination.share), isTrue);
      expect(await export(LyricImageDestination.share), isFalse);
      expect(calls, 2);
    },
  );

  test(
    'denial and missing native methods are recoverable, with no stale files',
    () async {
      for (final error in [
        PlatformException(code: 'PERMISSION'),
        MissingPluginException(),
      ]) {
        final service = LyricImageExporter(
          fileSystem: AppFileSystem.instance,
          cacheRoot: () async => root,
          deliver: (_, _) async => throw error,
        );
        final outcome = await service.export(
          destination: LyricImageDestination.save,
          stillAllowed: () => true,
          render: () async => bytes,
        );
        expect(
          outcome.failureOrNull,
          error is PlatformException
              ? isA<AuthorizationFailure>()
              : isA<ValidationFailure>(),
        );
        expect(await cache.list().length, 0);
      }
    },
  );

  test('in-flight export blocks another and revalidates before handing off the file', () async {
    final pending = Completer<Uint8List>();
    var allowed = true;
    var deliveries = 0;
    final service = LyricImageExporter(
      fileSystem: AppFileSystem.instance,
      cacheRoot: () async => root,
      deliver: (_, _) async {
        deliveries++;
        return true;
      },
    );
    final first = service.export(
      destination: LyricImageDestination.share,
      stillAllowed: () => allowed,
      render: () => pending.future,
    );
    final duplicate = await service.export(
      destination: LyricImageDestination.save,
      stillAllowed: () => true,
      render: () async => bytes,
    );
    expect(duplicate.failureOrNull, isA<ValidationFailure>());
    allowed = false;
    pending.complete(bytes);
    expect((await first).dataOrNull, isFalse);
    expect(deliveries, 0);
    expect(await cache.list().length, 0);
    expect(
      (await service.export(
        destination: LyricImageDestination.share,
        stillAllowed: () => true,
        render: () async => bytes,
      )).isSuccess,
      isTrue,
    );
    expect(deliveries, 1);
  });

  test(
    'Android adapter invokes only the destination and neutral file name',
    () async {
      const channel = MethodChannel('musii/lyric_images');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final service = LyricImageExporter(
        fileSystem: AppFileSystem.instance,
        cacheRoot: () async => root,
      );
      for (final destination in LyricImageDestination.values) {
        expect(
          (await service.export(
            destination: destination,
            stillAllowed: () => true,
            render: () async => bytes,
          )).dataOrNull,
          isTrue,
        );
      }
      expect(calls.map((call) => call.method), ['share', 'save']);
      expect(
        calls.every(
          (call) =>
              call.arguments is String &&
              (call.arguments as String).startsWith('Musii-'),
        ),
        isTrue,
      );
    },
  );
}
