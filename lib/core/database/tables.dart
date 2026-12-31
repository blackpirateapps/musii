import 'package:drift/drift.dart';

class Users extends Table {
  TextColumn get id => text()();
  TextColumn get email => text()();
  TextColumn get displayName => text().nullable()();
  TextColumn get photoUrl => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class MusicSources extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()(); // e.g. 'google_drive'
  TextColumn get accountEmail => text()();
  TextColumn get rootFolderId => text().nullable()();
  TextColumn get rootFolderName => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class DriveFolders extends Table {
  TextColumn get id => text()();
  TextColumn get sourceId => text()();
  TextColumn get folderId => text()();
  TextColumn get name => text()();
  TextColumn get parentFolderId => text().nullable()();
  TextColumn get path => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ArtistRow')
class Artists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text()();
  TextColumn get artworkPath => text().nullable()();
  IntColumn get trackCount => integer().withDefault(const Constant(0))();
  IntColumn get albumCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('AlbumRow')
class Albums extends Table {
  TextColumn get id => text()();
  TextColumn get albumKey => text().unique()();
  TextColumn get title => text()();
  TextColumn get normalizedTitle => text()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artistName => text().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get artworkPath => text().nullable()();
  TextColumn get driveArtworkFingerprint => text().nullable()();
  IntColumn get trackCount => integer().withDefault(const Constant(0))();
  IntColumn get totalDurationMs => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('GenreRow')
class Genres extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get normalizedName => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TrackRow')
class Tracks extends Table {
  TextColumn get id => text()();
  TextColumn get driveFileId => text().nullable().unique()();
  TextColumn get youtubeVideoId => text().nullable().unique()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get sourceId => text()();
  TextColumn get title => text()();
  TextColumn get normalizedTitle => text()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artistName => text().nullable()();
  TextColumn get albumId => text().nullable()();
  TextColumn get albumName => text().nullable()();
  TextColumn get albumArtist => text().nullable()();
  TextColumn get genre => text().nullable()();
  IntColumn get trackNumber => integer().nullable()();
  IntColumn get discNumber => integer().nullable()();
  IntColumn get year => integer().nullable()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get bitrate => integer().nullable()();
  IntColumn get sampleRate => integer().nullable()();
  IntColumn get bitDepth => integer().nullable()();
  IntColumn get channels => integer().nullable()();
  TextColumn get format => text().nullable()(); // 'MP3', 'FLAC', etc.
  IntColumn get fileSize => integer().withDefault(const Constant(0))();
  TextColumn get mimeType => text().nullable()();
  DateTimeColumn get driveModifiedAt => dateTime().nullable()();
  TextColumn get driveMd5Checksum => text().nullable()();
  TextColumn get localPath => text().nullable()();
  TextColumn get artworkPath => text().nullable()();
  TextColumn get embeddedArtworkPath => text().nullable()();
  TextColumn get sidecarFingerprint => text().nullable()();
  BoolColumn get isCached => boolean().withDefault(const Constant(false))();
  BoolColumn get isPinnedOffline =>
      boolean().withDefault(const Constant(false))();
  TextColumn get rawMetadataJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK ((drive_file_id IS NULL) <> (youtube_video_id IS NULL))',
  ];
}

class TrackSources extends Table {
  TextColumn get sourceId => text()();
  TextColumn get trackId =>
      text().references(Tracks, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {sourceId, trackId};
}

@DataClassName('PlaylistRow')
class Playlists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get artworkPath => text().nullable()();
  TextColumn get youtubePlaylistId => text().nullable()();
  IntColumn get trackCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class PlaylistTracks extends Table {
  TextColumn get id => text()();
  TextColumn get playlistId => text()();
  TextColumn get trackId => text()();
  IntColumn get sortOrder => integer()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Favorites extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text().unique()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class YouTubeLibraryCollections extends Table {
  TextColumn get category => text()();
  TextColumn get browseId => text()();
  TextColumn get albumPlaylistId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get subtitle => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {category, browseId};
}

@DataClassName('AlbumFavoriteRow')
class AlbumFavorites extends Table {
  TextColumn get source => text()();
  TextColumn get albumId => text()();
  TextColumn get browseId => text()();
  TextColumn get title => text()();
  TextColumn get artist => text().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get artworkPath => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {source, albumId};
}

class RecentlyPlayed extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text()();
  DateTimeColumn get playedAt => dateTime()();
  IntColumn get playbackDurationMs =>
      integer().withDefault(const Constant(0))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class PlaybackQueue extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text()();
  IntColumn get sortOrder => integer()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class CacheEntries extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text().unique()();
  TextColumn get driveFileId => text()();
  TextColumn get localPath => text()();
  IntColumn get fileSize => integer()();
  TextColumn get state =>
      text()(); // 'not_cached', 'downloading', 'cached', 'failed'
  BoolColumn get isPinnedOffline =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get downloadedAt => dateTime().nullable()();
  DateTimeColumn get lastAccessedAt => dateTime()();
  TextColumn get checksum => text().nullable()();
  TextColumn get driveVersion => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SyncRunRow')
class SyncRuns extends Table {
  TextColumn get id => text()();
  TextColumn get sourceId => text()();
  TextColumn get rootFolderId => text().nullable()();
  TextColumn get rootFolderName => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get lastCheckpointAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get status => text()(); // 'running', 'stopping', 'stopped', 'completed', 'failed', 'interrupted'
  TextColumn get phase => text().nullable()(); // 'scanning', 'extractingMetadata', 'updatingDatabase', 'complete', 'failed', 'stopped'
  TextColumn get currentFile => text().nullable()();
  TextColumn get errorMessage => text().nullable()();
  RealColumn get progressPercent => real().withDefault(const Constant(0.0))();
  IntColumn get filesDiscovered => integer().withDefault(const Constant(0))();
  IntColumn get filesProcessed => integer().withDefault(const Constant(0))();
  IntColumn get filesAdded => integer().withDefault(const Constant(0))();
  IntColumn get filesUpdated => integer().withDefault(const Constant(0))();
  IntColumn get filesRemoved => integer().withDefault(const Constant(0))();
  IntColumn get errorsCount => integer().withDefault(const Constant(0))();
  BoolColumn get forceSync => boolean().withDefault(const Constant(false))();
  BoolColumn get discoveryCompleted =>
      boolean().withDefault(const Constant(false))();
  TextColumn get pendingFoldersJson => text().nullable()();
  TextColumn get visitedFoldersJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('DiscoveredFileRow')
class DiscoveredFiles extends Table {
  TextColumn get id => text()(); // '${syncRunId}_${driveFileId}'
  TextColumn get syncRunId => text()();
  TextColumn get driveFileId => text()();
  TextColumn get name => text()();
  TextColumn get mimeType => text()();
  IntColumn get size => integer().withDefault(const Constant(0))();
  DateTimeColumn get modifiedTime => dateTime()();
  TextColumn get md5Checksum => text().nullable()();
  TextColumn get parentFolderId => text().nullable()();
  BoolColumn get isLrc => boolean().withDefault(const Constant(false))();
  BoolColumn get isProcessed => boolean().withDefault(const Constant(false))();
  TextColumn get processStatus =>
      text().nullable()(); // 'added', 'updated', 'unchanged', 'failed'
  DateTimeColumn get processedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class SyncErrors extends Table {
  TextColumn get id => text()();
  TextColumn get syncRunId => text()();
  TextColumn get fileId => text().nullable()();
  TextColumn get fileName => text().nullable()();
  TextColumn get errorMessage => text()();
  TextColumn get errorType => text()();
  DateTimeColumn get occurredAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Artworks extends Table {
  TextColumn get id => text()();
  TextColumn get artworkKey => text().unique()();
  TextColumn get localPath => text()();
  TextColumn get mimeType => text().nullable()();
  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();
  TextColumn get dominantColorHex => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('DownloadedCollectionRow')
class DownloadedCollections extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  BoolColumn get isAlbum => boolean()();
  TextColumn get albumSource => text().nullable()();
  TextColumn get albumId => text().nullable()();
  TextColumn get albumBrowseId => text().nullable()();
  TextColumn get artist => text().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get artworkPath => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get trackIdsJson => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('PendingListenBrainzListenRow')
class PendingListenBrainzListens extends Table {
  TextColumn get username => text()();
  TextColumn get trackId => text()();
  IntColumn get listenedAt => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {username, listenedAt, trackId};
}

class PlaybackStates extends Table {
  TextColumn get id => text()(); // 'current'
  TextColumn get currentTrackId => text().nullable()();
  IntColumn get positionMs => integer().withDefault(const Constant(0))();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  BoolColumn get isPlaying => boolean().withDefault(const Constant(false))();
  BoolColumn get shuffleMode => boolean().withDefault(const Constant(false))();
  TextColumn get repeatMode => text().withDefault(const Constant('off'))();
  IntColumn get queueIndex => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('LyricRow')
class Lyrics extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text().unique()();
  TextColumn get source =>
      text()(); // 'embedded_synced', 'embedded_plain', 'sidecar_lrc', 'none'
  BoolColumn get isSynchronized =>
      boolean().withDefault(const Constant(false))();
  TextColumn get rawText => text().nullable()();
  IntColumn get offsetMs => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('OnlineLyricRow')
class OnlineLyrics extends Table {
  TextColumn get trackId => text()();
  TextColumn get source => text()();
  TextColumn get metadataKey => text()();
  TextColumn get rawText => text()();

  @override
  Set<Column> get primaryKey => {trackId, source, metadataKey};
}

@DataClassName('LyricLineRow')
class LyricLines extends Table {
  TextColumn get id => text()();
  TextColumn get lyricsId => text()();
  IntColumn get timestampMs => integer()();
  TextColumn get content => text().named('text')();
  IntColumn get sequence => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('LyricWordRow')
class LyricWords extends Table {
  TextColumn get id => text()();
  TextColumn get lineId => text()();
  IntColumn get wordIndex => integer()();
  TextColumn get content => text().named('text')();
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('LastFmAccountRow')
class LastFmAccounts extends Table {
  TextColumn get id => text()(); // 'current'
  TextColumn get username => text()();
  TextColumn get realName => text().nullable()();
  TextColumn get avatarUrl => text().nullable()();
  TextColumn get profileUrl => text()();
  IntColumn get scrobbleCount => integer().withDefault(const Constant(0))();
  TextColumn get status =>
      text()(); // 'connected', 'reauth_required', 'disconnected'
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PendingScrobbleRow')
class PendingScrobbles extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text().nullable()();
  TextColumn get trackTitle => text()();
  TextColumn get artistName => text()();
  TextColumn get albumName => text().nullable()();
  TextColumn get albumArtist => text().nullable()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get timestamp => integer()(); // Unix timestamp in seconds
  TextColumn get status =>
      text()(); // 'pending', 'sending', 'failed_retryable', 'failed_reauth'
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastAttemptAt => dateTime().nullable()();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ScrobbleHistoryRow')
class ScrobbleHistory extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text().nullable()();
  TextColumn get trackTitle => text()();
  TextColumn get artistName => text()();
  TextColumn get albumName => text().nullable()();
  IntColumn get timestamp => integer()(); // Unix timestamp in seconds
  DateTimeColumn get scrobbledAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ImportJobRow')
class PlaylistImportJobs extends Table {
  TextColumn get id => text()();
  TextColumn get sourceKey => text()();
  TextColumn get spotifyId => text().nullable()();
  TextColumn get sourceAccount => text().nullable()();
  TextColumn get name => text()();
  TextColumn get status => text()();
  TextColumn get options => text()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get playlistId => text().nullable().references(
    Playlists,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get remotePlaylistId => text().nullable()();
  TextColumn get remoteOperation => text().nullable()();
  TextColumn get remoteSession => text().nullable()();
  IntColumn get added => integer().withDefault(const Constant(0))();
  IntColumn get retained => integer().withDefault(const Constant(0))();
  IntColumn get skipped => integer().withDefault(const Constant(0))();
  IntColumn get duplicates => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ImportEntryRow')
class PlaylistImportEntries extends Table {
  TextColumn get jobId =>
      text().references(PlaylistImportJobs, #id, onDelete: KeyAction.cascade)();
  IntColumn get ordinal => integer()();
  TextColumn get song => text()();
  TextColumn get status => text()();
  TextColumn get candidates => text().withDefault(const Constant('[]'))();
  TextColumn get selected => text().nullable()();
  TextColumn get failure => text().nullable()();

  @override
  Set<Column> get primaryKey => {jobId, ordinal};
}

@DataClassName('UnavailablePlaylistRow')
class PlaylistUnavailableEntries extends Table {
  TextColumn get id => text()();
  TextColumn get playlistId =>
      text().references(Playlists, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer()();
  TextColumn get song => text()();
  TextColumn get reason => text()();
  BoolColumn get spotify => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {playlistId, sortOrder},
  ];
}
