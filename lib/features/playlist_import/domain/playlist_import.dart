import 'dart:convert';

import 'package:unorm_dart/unorm_dart.dart' as unicode;

import '../../library/domain/entities/music_entities.dart';

enum ImportState { settings, matching, paused, review, committing, completed }

enum ImportSource { youtube, preferDrive, best }

enum MatchState {
  pending,
  matched,
  review,
  missing,
  unsupported,
  failed,
  manual,
  skipped,
}

class ImportOptions {
  const ImportOptions({
    this.source = ImportSource.youtube,
    this.preserveOrder = true,
    this.deduplicate = false,
    this.keepUnavailable = true,
    this.sync = false,
  });

  factory ImportOptions.decode(String value) {
    final json = jsonDecode(value) as Map;
    return ImportOptions(
      source: ImportSource.values.byName(json['source'] as String),
      preserveOrder: json['order'] as bool,
      deduplicate: json['dedup'] as bool,
      keepUnavailable: json['keep'] as bool,
      sync: json['sync'] as bool,
    );
  }

  final ImportSource source;
  final bool preserveOrder;
  final bool deduplicate;
  final bool keepUnavailable;
  final bool sync;

  String encode() => jsonEncode({
    'source': source.name,
    'order': preserveOrder,
    'dedup': deduplicate,
    'keep': keepUnavailable,
    'sync': sync,
  });

  ImportOptions copyWith({
    ImportSource? source,
    bool? preserveOrder,
    bool? deduplicate,
    bool? keepUnavailable,
    bool? sync,
  }) => ImportOptions(
    source: source ?? this.source,
    preserveOrder: preserveOrder ?? this.preserveOrder,
    deduplicate: deduplicate ?? this.deduplicate,
    keepUnavailable: keepUnavailable ?? this.keepUnavailable,
    sync: sync ?? this.sync,
  );
}

class ImportSong {
  const ImportSong({
    required this.title,
    this.artists = '',
    this.album = '',
    this.durationMs = 0,
    this.isrc = '',
    this.recordingId = '',
    this.explicit,
    this.unsupported,
  });

  factory ImportSong.fromJson(Map json) => ImportSong(
    title: json['title'] as String,
    artists: json['artists'] as String,
    album: json['album'] as String,
    durationMs: json['duration'] as int,
    isrc: json['isrc'] as String? ?? '',
    recordingId: json['recording'] as String? ?? '',
    explicit: json['explicit'] as bool?,
    unsupported: json['unsupported'] as String?,
  );

  final String title;
  final String artists;
  final String album;
  final int durationMs;
  final String isrc;
  final String recordingId;
  final bool? explicit;
  final String? unsupported;

  String get query =>
      [title, artists].where((part) => part.isNotEmpty).join(' ');
  String get lookupKey => jsonEncode([
    normalizeImportText(title),
    normalizeImportText(artists),
    normalizeImportText(album),
    durationMs,
    isrc,
    recordingId,
    explicit,
    unsupported,
  ]);

  Map<String, Object?> toJson() => {
    'title': title,
    'artists': artists,
    'album': album,
    'duration': durationMs,
    'isrc': isrc,
    'recording': recordingId,
    'explicit': explicit,
    'unsupported': unsupported,
  };
}

class ImportSnapshot {
  const ImportSnapshot({
    required this.key,
    required this.name,
    required this.songs,
    this.spotifyId,
    this.owner,
  });

  final String key;
  final String name;
  final List<ImportSong> songs;
  final String? spotifyId;
  final String? owner;
}

abstract interface class PlaylistImportSource<T> {
  Future<List<ImportSnapshot>> read(T input);
}

typedef ImportLookup = Future<List<Track>> Function(
  ImportSong song,
  String query,
);

class ImportCandidate {
  const ImportCandidate(this.track, {this.isrc = '', this.explicit});

  final Track track;
  final String isrc;
  final bool? explicit;
}

typedef MatchResult = ({
  MatchState state,
  List<Track> candidates,
  Track? selected,
});

final _nonWords = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
final _version = RegExp(
  r'\b(live|acoustic|remix|mix|radio edit|remaster(?:ed)?|demo|instrumental|karaoke|cover|sped up|slowed|clean|explicit|mono|stereo|unplugged|version)\b',
);

String normalizeImportText(String value) =>
    unicode.nfc(value.toLowerCase()).replaceAll(_nonWords, ' ').trim();

Set<String> _credits(String value) => value
    .toLowerCase()
    .split(RegExp(r'\s+(?:feat\.?|ft\.?|featuring|with)\s+|\s*[,&;]\s*'))
    .map(normalizeImportText)
    .where((credit) => credit.isNotEmpty)
    .toSet();

Set<String> _versions(String value) =>
    _version.allMatches(normalizeImportText(value)).map((m) => m[1]!).toSet();

bool _sameSet(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);

MatchResult rankImportCandidates(
  ImportSong song,
  Iterable<ImportCandidate> candidates,
) {
  final title = normalizeImportText(song.title);
  final artists = _credits(song.artists);
  final versions = _versions(song.title);
  final album = normalizeImportText(song.album);
  final seen = <String>{};
  final ranked = <({Track track, int score, bool strong})>[];
  for (final candidate in candidates) {
    final track = candidate.track;
    if (!seen.add(track.id)) continue;
    final candidateTitle = normalizeImportText(track.title);
    final candidateArtists = _credits(track.artistName ?? '');
    final sameTitle = title.isNotEmpty && title == candidateTitle;
    final sameArtist =
        artists.isNotEmpty && _sameSet(artists, candidateArtists);
    final overlap = artists.intersection(candidateArtists).isNotEmpty;
    final sameVersion = _sameSet(versions, _versions(track.title));
    final tolerance = (song.durationMs * .02).round().clamp(3000, 5000);
    final hasDuration = song.durationMs > 0 && track.durationMs > 0;
    final durationDiff = (song.durationMs - track.durationMs).abs();
    final closeDuration = hasDuration && durationDiff <= tolerance;
    final sameIsrc = song.isrc.isNotEmpty && song.isrc == candidate.isrc;
    final differentIsrc =
        song.isrc.isNotEmpty && candidate.isrc.isNotEmpty && !sameIsrc;
    final explicit = candidate.explicit ?? track.explicit;
    final sameExplicit =
        song.explicit == null || explicit == null || song.explicit == explicit;
    final sameAlbum =
        album.isNotEmpty && album == normalizeImportText(track.albumName ?? '');
    final titleVariant =
        title.length >= 3 &&
        (candidateTitle.startsWith('$title ') ||
            title.startsWith('$candidateTitle '));
    if (!sameTitle && !sameIsrc && !(overlap && titleVariant)) continue;

    final strong =
        sameTitle &&
        sameArtist &&
        sameVersion &&
        sameExplicit &&
        !differentIsrc &&
        (closeDuration || (sameIsrc && !hasDuration));
    final score =
        (sameTitle ? 40 : 12) +
        (sameArtist
            ? 30
            : overlap
            ? 12
            : 0) +
        (sameVersion ? 10 : 0) +
        (closeDuration ? 15 : 0) +
        (sameAlbum ? 4 : 0) +
        (sameIsrc ? 28 : 0) -
        (sameExplicit ? 0 : 12) -
        (differentIsrc ? 18 : 0);
    ranked.add((track: track, score: score, strong: strong));
  }
  ranked.sort((a, b) {
    final score = b.score.compareTo(a.score);
    if (score != 0) return score;
    if ((a.track.youtubeVideoId != null) != (b.track.youtubeVideoId != null)) {
      return a.track.youtubeVideoId != null ? -1 : 1;
    }
    return a.track.id.compareTo(b.track.id);
  });
  final best = ranked.firstOrNull;
  if (best == null) {
    return (state: MatchState.missing, candidates: [], selected: null);
  }
  final close = ranked.skip(1).where((other) => best.score - other.score < 8);
  // Equal evidence across providers can identify the same recording. A
  // competing result from the same provider still needs a human decision.
  final unambiguous =
      close.isEmpty ||
      (close.length == 1 &&
          close.single.strong &&
          (close.single.track.youtubeVideoId != null) !=
              (best.track.youtubeVideoId != null) &&
          (best.track.durationMs - close.single.track.durationMs).abs() <=
              1000 &&
          normalizeImportText(best.track.albumName ?? '').isNotEmpty &&
          normalizeImportText(best.track.albumName ?? '') ==
              normalizeImportText(close.single.track.albumName ?? ''));
  final selected = best.strong && unambiguous ? best.track : null;
  return (
    state: selected == null ? MatchState.review : MatchState.matched,
    candidates: ranked.take(8).map((result) => result.track).toList(),
    selected: selected,
  );
}
