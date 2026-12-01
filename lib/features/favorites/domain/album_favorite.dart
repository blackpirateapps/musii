enum AlbumSource { drive, youtube }

typedef AlbumIdentity = ({AlbumSource source, String id});

typedef AlbumFavorite = ({
  AlbumIdentity identity,
  String browseId,
  String title,
  String? artist,
  int? year,
  String? artworkPath,
  String? artworkUrl,
});
