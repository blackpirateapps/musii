import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/error/failures.dart';
import '../domain/playlist_import.dart';

typedef PlaylistFile = ({String name, Uint8List bytes});

class FilePlaylistSource implements PlaylistImportSource<PlaylistFile> {
  static const maxBytes = 4 * 1024 * 1024;
  static const maxSongs = 5000;
  static const maxPlaylists = 100;

  static Future<PlaylistFile?> pick() async {
    const platform = MethodChannel('musii/playlist_file');
    final file = await platform.invokeMapMethod<String, Object?>('pick');
    if (file == null) return null;
    return (name: file['name'] as String, bytes: file['bytes'] as Uint8List);
  }

  @override
  Future<List<ImportSnapshot>> read(PlaylistFile input) =>
      compute(parse, input);

  static List<ImportSnapshot> parse(PlaylistFile input) {
    if (input.bytes.length > maxBytes) {
      throw const ValidationFailure(
        'Choose a playlist file smaller than 4 MiB.',
      );
    }
    final String decoded;
    try {
      decoded = utf8.decode(input.bytes);
    } on FormatException {
      throw const ValidationFailure(
        'Save the playlist as UTF-8 and try again.',
      );
    }
    final content = decoded.replaceFirst(RegExp(r'^\uFEFF'), '').trim();
    final name = input.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    if (content.isEmpty) throw const ValidationFailure('This file is empty.');
    final extension = input.name.split('.').last.toLowerCase();
    final List<({String name, List<ImportSong> songs})> playlists;
    try {
      playlists = switch (extension) {
        'json' => _spotifyExport(jsonDecode(content)),
        'csv' => _csv(content, name),
        'm3u' || 'm3u8' => [(name: name, songs: _m3u(content))],
        _ => throw const ValidationFailure(
          'Choose a JSON, CSV, M3U or M3U8 file. Extract ZIP exports first.',
        ),
      };
    } on FormatException {
      throw const ValidationFailure('This playlist file is malformed.');
    }
    final populated = playlists
        .where((playlist) => playlist.songs.isNotEmpty)
        .toList();
    if (populated.isEmpty) {
      throw const ValidationFailure('This file contains no playlist entries.');
    }
    if (populated.length > maxPlaylists ||
        populated.fold(0, (sum, p) => sum + p.songs.length) > maxSongs) {
      throw const ValidationFailure(
        'Choose a file with up to 100 playlists and 5,000 entries.',
      );
    }
    return [
      for (final (index, playlist) in populated.indexed)
        ImportSnapshot(
          key:
              'file:${sha256.convert(utf8.encode(jsonEncode([index, playlist.name, for (final song in playlist.songs) song.toJson()])))}',
          name: importText(playlist.name, fallback: 'Imported playlist'),
          songs: playlist.songs,
        ),
    ];
  }

  static List<({String name, List<ImportSong> songs})> _spotifyExport(
    Object? json,
  ) {
    final raw = json is Map ? json['playlists'] : null;
    if (raw is! List) {
      throw const ValidationFailure(
        'Choose a Playlist JSON from your Spotify account export.',
      );
    }
    if (raw.length > maxPlaylists) {
      throw const ValidationFailure('The export contains too many playlists.');
    }
    return [
      for (final playlist in raw)
        if (playlist is Map && playlist['items'] is List)
          (
            name: importText(playlist['name'], fallback: 'Imported playlist'),
            songs: [
              for (final item in playlist['items'] as List) spotifySong(item),
            ],
          )
        else
          throw const FormatException('Invalid playlist'),
    ];
  }

  static List<({String name, List<ImportSong> songs})> _csv(
    String input,
    String name,
  ) {
    final rows = _csvRows(input);
    if (rows.isEmpty) return [];
    const aliases = {
      'title': 'title',
      'track': 'title',
      'track name': 'title',
      'song': 'title',
      'artist': 'artist',
      'artists': 'artist',
      'artist name': 'artist',
      'album': 'album',
      'album name': 'album',
      'duration': 'seconds',
      'duration seconds': 'seconds',
      'duration ms': 'ms',
      'isrc': 'isrc',
      'playlist': 'playlist',
      'playlist name': 'playlist',
      'explicit': 'explicit',
    };
    final headers = rows.first
        .map((field) => aliases[normalizeImportText(field)])
        .toList();
    final hasHeader = headers.contains('title');
    final positions = hasHeader
        ? {for (final (i, field) in headers.indexed) ?field: i}
        : {'title': 0, 'artist': 1, 'album': 2, 'ms': 3, 'isrc': 4};
    String field(List<String> row, String key) {
      final index = positions[key];
      return index == null || index >= row.length ? '' : importText(row[index]);
    }

    final playlists = <String, List<ImportSong>>{};
    for (final row in hasHeader ? rows.skip(1) : rows) {
      final title = field(row, 'title');
      final duration =
          int.tryParse(field(row, 'ms')) ??
          ((double.tryParse(field(row, 'seconds')) ?? 0).clamp(0, 86400) * 1000)
              .round();
      final explicit = field(row, 'explicit').toLowerCase();
      final playlist = field(row, 'playlist');
      (playlists[playlist.isEmpty ? name : playlist] ??= []).add(
        ImportSong(
          title: title.isEmpty ? 'Untitled entry' : title,
          artists: field(row, 'artist'),
          album: field(row, 'album'),
          durationMs: importDuration(duration),
          isrc: importIsrc(field(row, 'isrc')),
          explicit: explicit == 'true'
              ? true
              : explicit == 'false'
              ? false
              : null,
          unsupported: title.isEmpty ? 'Missing song title' : null,
        ),
      );
    }
    return [
      for (final entry in playlists.entries)
        (name: entry.key, songs: entry.value),
    ];
  }

  static List<List<String>> _csvRows(String input) {
    final rows = <List<String>>[];
    var row = <String>[];
    var field = StringBuffer();
    var quoted = false;
    var closed = false;
    void finishField() {
      if (row.length >= 100 || field.length > 16384) {
        throw const FormatException('Oversized CSV field');
      }
      row.add(field.toString());
      field = StringBuffer();
      closed = false;
    }

    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (quoted) {
        if (char == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            field.write(char);
            i++;
          } else {
            quoted = false;
            closed = true;
          }
        } else {
          field.write(char);
        }
      } else if (char == ',' || char == '\r' || char == '\n') {
        finishField();
        if (char == ',') continue;
        if (row.any((value) => value.trim().isNotEmpty)) rows.add(row);
        if (rows.length > maxSongs + 1) {
          throw const ValidationFailure(
            'The file contains more than 5,000 entries.',
          );
        }
        row = [];
        if (char == '\r' && i + 1 < input.length && input[i + 1] == '\n') i++;
      } else if (char == '"' && field.isEmpty && !closed) {
        quoted = true;
      } else {
        if (closed || char == '"') {
          throw const FormatException('Invalid CSV quotes');
        }
        field.write(char);
      }
    }
    if (quoted) throw const FormatException('Unclosed CSV quote');
    finishField();
    if (row.any((value) => value.trim().isNotEmpty)) rows.add(row);
    return rows;
  }

  static List<ImportSong> _m3u(String input) {
    final songs = <ImportSong>[];
    ImportSong? metadata;
    for (final line in const LineSplitter().convert(input)) {
      final value = line.trim();
      if (value.startsWith('#EXT-X-')) {
        throw const ValidationFailure(
          'Choose a music playlist. HLS stream manifests cannot be imported.',
        );
      }
      if (value.startsWith('#EXTINF:')) {
        final comma = value.indexOf(',');
        if (comma < 0) throw const FormatException('Invalid EXTINF');
        if (metadata != null) throw const FormatException('Missing M3U entry');
        final label = importText(value.substring(comma + 1));
        final split = label.indexOf(' - ');
        final duration = double.tryParse(value.substring(8, comma).trim()) ?? 0;
        metadata = ImportSong(
          title: label.isEmpty
              ? 'Untitled entry'
              : split < 0
              ? label
              : label.substring(split + 3),
          artists: split < 0 ? '' : label.substring(0, split),
          durationMs: importDuration((duration.clamp(0, 86400) * 1000).round()),
          unsupported: label.isEmpty ? 'Missing song title' : null,
        );
      } else if (value.isNotEmpty && !value.startsWith('#')) {
        songs.add(
          metadata ??
              const ImportSong(
                title: 'Unidentified entry',
                unsupported: 'No EXTINF song metadata',
              ),
        );
        metadata = null;
        if (songs.length > maxSongs) {
          throw const ValidationFailure(
            'The file contains more than 5,000 entries.',
          );
        }
      }
    }
    if (metadata != null) throw const FormatException('Missing M3U entry');
    return songs;
  }
}

String importText(Object? value, {String fallback = ''}) {
  if (value is! String) return fallback;
  final cleaned = value.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim();
  if (cleaned.isEmpty) return fallback;
  return String.fromCharCodes(cleaned.runes.take(300));
}

int importDuration(Object? value) =>
    value is int && value > 0 && value <= 86400000 ? value : 0;

String importIsrc(Object? value) {
  final code = importText(value).replaceAll('-', '').toUpperCase();
  return RegExp(r'^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$').hasMatch(code) ? code : '';
}

ImportSong spotifySong(Object? wrapper) {
  final item = wrapper is Map ? wrapper : const {};
  final raw = item['item'] ?? item['track'];
  final track = raw is Map ? raw : const {};
  final local = item['localTrack'];
  if (local is Map) {
    final title = importText(local['trackName'] ?? local['name']);
    return ImportSong(
      title: title.isEmpty ? 'Local Spotify entry' : title,
      artists: importText(local['artistName'] ?? local['artist']),
      album: importText(local['albumName']),
      unsupported: title.isEmpty ? 'No usable local song metadata' : null,
    );
  }
  if (item['episode'] != null || track['type'] == 'episode') {
    final episode = item['episode'];
    return ImportSong(
      title: importText(
        episode is Map ? episode['episodeName'] : track['name'],
        fallback: 'Podcast episode',
      ),
      unsupported: 'Podcast episodes cannot be imported as songs',
    );
  }
  final title = importText(track['trackName'] ?? track['name']);
  final artistList = track['artists'];
  final album = track['album'];
  final ids = track['external_ids'];
  return ImportSong(
    title: title.isEmpty ? 'Unavailable source entry' : title,
    artists: artistList is List
        ? importText(
            artistList
                .whereType<Map>()
                .take(20)
                .map((a) => importText(a['name']))
                .where((a) => a.isNotEmpty)
                .join(', '),
          )
        : importText(track['artistName']),
    album: importText(album is Map ? album['name'] : track['albumName']),
    durationMs: importDuration(track['duration_ms']),
    explicit: track['explicit'] is bool ? track['explicit'] as bool : null,
    isrc: importIsrc(ids is Map ? ids['isrc'] : null),
    recordingId: importText(track['id'] ?? track['trackUri']),
    unsupported: title.isEmpty
        ? 'The source no longer provides this song'
        : null,
  );
}
