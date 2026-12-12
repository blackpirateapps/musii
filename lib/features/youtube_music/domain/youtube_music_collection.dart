enum YouTubeMusicCategory {
  songs('Songs'),
  albums('Albums'),
  artists('Artists'),
  playlists('Playlists');

  const YouTubeMusicCategory(this.label);
  final String label;
}

typedef YouTubeMusicCollection = ({
  String browseId,
  YouTubeMusicCategory category,
  String title,
  String? subtitle,
  String? artworkUrl,
});

typedef SavedYouTubeMusicCollection = ({
  YouTubeMusicCollection collection,
  String? albumPlaylistId,
});

bool matchesSavedYouTubeCollection(
  SavedYouTubeMusicCollection saved,
  YouTubeMusicCollection collection, {
  String? albumPlaylistId,
}) =>
    saved.collection.category == collection.category &&
    (saved.collection.browseId == collection.browseId ||
        (saved.albumPlaylistId != null &&
            (saved.albumPlaylistId == albumPlaylistId ||
                collection.browseId == 'VL${saved.albumPlaylistId}')) ||
        (albumPlaylistId != null &&
            saved.collection.browseId == 'VL$albumPlaylistId'));

const youtubeMusicMixPreviewLimit = 4;

List<YouTubeMusicCollection> youtubeMusicPlaylists(
  Iterable<YouTubeMusicCollection> collections,
) {
  final seen = <String>{};
  return [
    for (final item in collections)
      if (item.category == YouTubeMusicCategory.playlists &&
          seen.add(item.browseId))
        item,
  ];
}
