import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/playlist_import/data/file_playlist_source.dart';
import 'package:musii/features/playlist_import/data/spotify_playlist_source.dart';
import 'package:musii/features/playlist_import/domain/playlist_import.dart';

PlaylistFile file(String name, String content) =>
    (name: name, bytes: Uint8List.fromList(utf8.encode(content)));

Track track(
  String title, {
  String artist = 'Asha Ray',
  int duration = 202000,
  String id = 'studio',
}) => Track(
  id: id,
  sourceId: 'youtube',
  title: title,
  normalizedTitle: title,
  artistName: artist,
  durationMs: duration,
  albumName: 'Circles',
);

void main() {
  test('parses the exact supported Spotify URI and URL resources', () {
    const id = '0abcdefghijklmnopqrstu';
    expect(spotifyPlaylistId('  spotify:playlist:$id  '), id);
    expect(
      spotifyPlaylistId('https://open.spotify.com/playlist/$id?si=tracking'),
      id,
    );
    for (final invalid in [
      'https://open.spotify.com.example/playlist/$id',
      'https://open.spotify.com@evil.example/playlist/$id',
      'https://user@open.spotify.com/playlist/$id',
      'https://open.spotify.com:8443/playlist/$id',
      'https://open.spotify.com/track/$id',
      'https://open.spotify.com/playlist/$id/another',
      'https://open.spotify.com/playlist/$id#fragment',
      'https://spotify.link/abc',
      'http://open.spotify.com/playlist/$id',
      'spotify:album:$id',
    ]) {
      expect(spotifyPlaylistId(invalid), isNull, reason: invalid);
    }
  });

  test(
    'CSV handles BOM, CRLF, Unicode, quotes, repeats and playlist grouping',
    () {
      final playlists = FilePlaylistSource.parse(
        file(
          'export.csv',
          '\uFEFFPlaylist Name,Track Name,Artist,Album,Duration Ms,ISRC\r\n'
              'Evening,"নদী, ""Light""",Asha,"Circles\r\nII",202000,ZZABC2600001\r\n'
              'Morning,Sun,Asha,,,\r\n'
              'Evening,"নদী, ""Light""",Asha,Circles,202000,ZZABC2600001',
        ),
      );
      expect(playlists.map((playlist) => playlist.name), [
        'Evening',
        'Morning',
      ]);
      expect(playlists.first.songs.map((song) => song.title), [
        'নদী, "Light"',
        'নদী, "Light"',
      ]);
      expect(playlists.first.songs.first.album, 'Circles  II');
      expect(playlists.first.songs.first.isrc, 'ZZABC2600001');
      expect(playlists.first.songs.first.durationMs, 202000);
      expect(
        FilePlaylistSource.parse(
          file('untitled.csv', 'Light,Asha,Circles,202000'),
        ).single.songs.single.title,
        'Light',
      );
    },
  );

  test('Spotify export keeps occurrence order and unsupported items without unrelated data', () {
    final parsed = FilePlaylistSource.parse(
      file('Playlist1.json', '''
      {"playlists":[
        {"name":"Evening","description":"ignore this",
        "items":[
          {"track":{"trackName":"Light","artistName":"Asha","albumName":"Circles","trackUri":"spotify:track:fixture"}},
          {"episode":{"episodeName":"Episode"}},
          {"track":null},
          {"localTrack":{"trackName":"Original","artistName":"Jaya"}},
          {"track":{"trackName":"Light","artistName":"Asha","albumName":"Circles","trackUri":"spotify:track:fixture"}}
        ]},
        {"name":"Morning","items":[{"track":{"trackName":"Sun","artistName":"Asha"}}]}
      ],"address":"never stored"}
    '''),
    );
    expect(parsed.map((p) => p.name), ['Evening', 'Morning']);
    final songs = parsed.first.songs;
    expect(songs.map((s) => s.title), [
      'Light',
      'Episode',
      'Unavailable source entry',
      'Original',
      'Light',
    ]);
    expect(songs[1].unsupported, contains('Podcast'));
    expect(songs[2].unsupported, isNotNull);
    expect(songs[3].unsupported, isNull);
    expect(songs.first.lookupKey, songs.last.lookupKey);
    expect(parsed.first.owner, isNull);
    expect(
      parsed.first.songs.first.toJson().toString(),
      isNot(contains('ignore this')),
    );
  });

  test(
    'M3U only consumes EXTINF labels and never treats locations as songs',
    () {
      final playlist = FilePlaylistSource.parse(
        file(
          'songs.m3u8',
          '#EXTM3U\n#EXTINF:202,Asha - Light\nhttps://example.invalid/secret.mp3\n'
              '/private/unnamed.mp3\n#EXTINF:-1,Sun\nfile:///other/path',
        ),
      ).single;
      expect(playlist.songs.map((song) => song.title), [
        'Light',
        'Unidentified entry',
        'Sun',
      ]);
      expect(playlist.songs.first.artists, 'Asha');
      expect(playlist.songs.first.durationMs, 202000);
      expect(playlist.songs[1].unsupported, isNotNull);
      expect(
        jsonEncode(playlist.songs.map((s) => s.toJson()).toList()),
        isNot(contains('private')),
      );
    },
  );

  test(
    'rejects truncated CSV, invalid UTF-8, oversized files, ZIP and HLS',
    () {
      for (final invalid in [
        file('list.csv', 'title,artist\n"unsafely truncated,Example'),
        (name: 'list.csv', bytes: Uint8List.fromList([255, 254])),
        (name: 'list.csv', bytes: Uint8List(FilePlaylistSource.maxBytes + 1)),
        file('raw.zip', 'binary'),
        file(
          'stream.m3u8',
          '#EXTM3U\n#EXT-X-VERSION:3\n#EXTINF:4,\nsegment.ts',
        ),
        file('list.json', '{"playlists":[]}'),
      ]) {
        expect(
          () => FilePlaylistSource.parse(invalid),
          throwsA(isA<ValidationFailure>()),
        );
      }
    },
  );

  const song = ImportSong(
    title: 'Lighț নদী',
    artists: 'Asha Ray',
    durationMs: 200000,
    album: 'Circles',
  );

  MatchResult rank(List<Track> tracks) =>
      rankImportCandidates(song, tracks.map(ImportCandidate.new));

  test('matches Unicode composition and small timing variance', () {
    final result = rank([track('Light\u0326 নদী')]);
    expect(result.state, MatchState.matched);
    expect(result.selected?.id, 'studio');
  });

  test('requires confirmation for different artist, versions, length and missing duration', () {
    for (final candidate in [
      track('Lighț নদী', artist: 'Another artist'),
      track('Lighț নদী (Live)'),
      track('Lighț নদী (Acoustic)'),
      track('Lighț নদী', duration: 238000),
      track('Lighț নদী', duration: 0),
    ]) {
      expect(rank([candidate]).selected, isNull, reason: candidate.title);
    }
    expect(rank([track('Noise')]).state, MatchState.missing);
  });

  test('close alternatives, wrong explicitness and contradictory ISRC require review', () {
    expect(
      rank([track('Lighț নদী'), track('Lighț নদী', id: 'other')]).state,
      MatchState.review,
    );
    final source = ImportSong(
      title: song.title,
      artists: song.artists,
      explicit: true,
      isrc: 'ZZABC2600001',
    );
    final exact = track(song.title, duration: 0);
    expect(
      rankImportCandidates(source, [
        ImportCandidate(exact, isrc: source.isrc),
      ]).state,
      MatchState.matched,
    );
    expect(
      rankImportCandidates(source, [
        ImportCandidate(exact, isrc: source.isrc, explicit: false),
      ]).state,
      MatchState.review,
    );
    expect(
      rankImportCandidates(source, [
        ImportCandidate(exact, isrc: 'ZZABC2600002'),
      ]).selected,
      isNull,
    );
  });
}
