import 'package:flutter/foundation.dart';

import '../../../library/domain/entities/music_entities.dart';

@immutable
class Playlist {
  final String id;
  final String name;
  final String? description;
  final String? artworkPath;
  final String? youtubePlaylistId;
  final int trackCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Playlist({
    required this.id,
    required this.name,
    this.description,
    this.artworkPath,
    this.youtubePlaylistId,
    this.trackCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  Playlist copyWith({
    String? id,
    String? name,
    String? description,
    String? artworkPath,
    int? trackCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Playlist(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      artworkPath: artworkPath ?? this.artworkPath,
      youtubePlaylistId: youtubePlaylistId,
      trackCount: trackCount ?? this.trackCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Playlist && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

@immutable
class PlaylistEntry {
  final String id;
  final Track track;

  const PlaylistEntry({required this.id, required this.track});
}
