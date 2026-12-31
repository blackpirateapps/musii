import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/error/failures.dart';
import '../../youtube_music/data/youtube_music_client.dart';

final _contentRange = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$');
const _chunkSize = 1024 * 1024;
const _timeout = Duration(seconds: 20);
const _incomplete = CacheFailure(
  'YouTube returned incomplete audio. Try again.',
);

Future<int> downloadYouTubeAudio(
  YouTubeAudioStream audio,
  File destination,
  void Function(double) onProgress, {
  bool Function()? stillNeeded,
}) async {
  final transport = http.Client();
  try {
    final output = await destination.open(mode: FileMode.write);
    try {
      var received = 0;
      var total = audio.fileSize;
      do {
        if (stillNeeded?.call() == false) {
          throw const CacheFailure('Audio download cancelled.');
        }
        final end = received + _chunkSize - 1;
        final request = http.Request('GET', audio.uri)
          ..headers['Range'] = 'bytes=$received-$end'
          ..headers['Accept-Encoding'] = 'identity';
        final response = await transport.send(request).timeout(_timeout);
        final contentType = response.headers['content-type']?.split(';').first;
        if (contentType != null &&
            !contentType.startsWith('audio/') &&
            !contentType.startsWith('video/') &&
            contentType != 'application/octet-stream') {
          throw _incomplete;
        }

        final int? responseEnd;
        if (response.statusCode == HttpStatus.partialContent) {
          final range = _contentRange.firstMatch(
            response.headers['content-range'] ?? '',
          );
          if (range == null) throw _incomplete;
          final start = int.parse(range[1]!);
          final last = int.parse(range[2]!);
          final length = int.parse(range[3]!);
          if (start != received ||
              last < start ||
              last > end ||
              last >= length ||
              (total != null && total != length)) {
            throw _incomplete;
          }
          total = length;
          responseEnd = last + 1;
        } else if (response.statusCode == HttpStatus.ok && received == 0) {
          total ??= response.contentLength;
          responseEnd = total;
        } else {
          throw const CacheFailure(
            'YouTube audio is unavailable for download. Try again.',
          );
        }

        await for (final bytes in response.stream.timeout(_timeout)) {
          if (stillNeeded?.call() == false) {
            throw const CacheFailure('Audio download cancelled.');
          }
          received += bytes.length;
          if (responseEnd != null && received > responseEnd) throw _incomplete;
          await output.writeFrom(bytes);
          if (total != null && total > 0 && received < total) {
            onProgress(received / total);
          }
        }
        if (responseEnd != null && received != responseEnd) throw _incomplete;
      } while (total != null && received < total);
      if (received == 0) throw _incomplete;
      return received;
    } finally {
      await output.close();
    }
  } finally {
    transport.close();
  }
}
