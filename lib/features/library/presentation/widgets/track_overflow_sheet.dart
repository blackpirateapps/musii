import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/cupertino_modal_sheet.dart';
import '../../../jam/domain/jam_protocol.dart';
import '../../../jam/presentation/jam_providers.dart';
import '../../../jam/presentation/jam_moment_sheet.dart';
import '../../../jam/presentation/jam_sheet.dart';
import '../../../listenbrainz/data/listenbrainz_api.dart';
import '../../../listenbrainz/presentation/listenbrainz_links.dart';
import '../../../listenbrainz/presentation/listenbrainz_providers.dart';
import '../../../listenbrainz/presentation/listenbrainz_settings_page.dart';
import '../../../lyrics/presentation/pages/lyrics_sheet.dart';
import '../../../playlists/domain/entities/playlist.dart';
import '../../../playlists/presentation/new_playlist_form.dart';
import '../../../youtube_music/domain/youtube_music_collection.dart';
import '../../../youtube_music/domain/youtube_music_link.dart';
import '../../../youtube_music/presentation/youtube_music_catalog_widgets.dart';
import '../../../youtube_music/presentation/youtube_music_search_sliver.dart';
import '../../../youtube_music/presentation/youtube_music_song_sharing.dart';
import '../../domain/entities/music_entities.dart';
import '../pages/album_detail_page.dart';
import '../pages/artist_detail_page.dart';
import 'album_artwork.dart';
import 'audio_info_sheet.dart';
import '../../../cache/presentation/track_title.dart';

part 'track_overflow_sheet_layout.dart';
part 'track_playlist_picker.dart';

enum TrackActionContext {
  queue,
  nowPlaying,
  library,
  album,
  artist,
  playlist,
  search,
  favorites,
}

const _primary = Color(0xFFF9F6F9);
const _secondary = Color(0xFFB7AEB8);
const _accent = Color(0xFFEE3B64);
const _stroke = Color(0x30F5DCE1);
const _fill = Color(0x10FFF4F8);

Future<void> showTrackActionSheet({
  required BuildContext context,
  required Track track,
  required WidgetRef ref,
  TrackActionContext trackContext = TrackActionContext.library,
  String? queueItemId,
  int? queueIndex,
  VoidCallback? onPlay,
  VoidCallback? onRemovedFromQueue,
  VoidCallback? onRemoveFromPlaylist,
}) async {
  if (!context.mounted) return;
  final container = ProviderScope.containerOf(ref.context, listen: false);
  final showSheet = trackContext == TrackActionContext.nowPlaying
      ? showCupertinoModalSheet
      : showCupertinoModalPopup<void>;
  await showSheet(
    context: context,
    barrierColor: const Color(0x440B0710),
    semanticsDismissible: true,
    builder: (_) => UncontrolledProviderScope(
      container: container,
      child: TrackOverflowSheet(
        track: track,
        trackContext: trackContext,
        queueItemId: queueItemId,
        queueIndex: queueIndex,
        onPlay: onPlay,
        onRemovedFromQueue: onRemovedFromQueue,
        onRemoveFromPlaylist: onRemoveFromPlaylist,
        origin: context,
      ),
    ),
  );
}

Future<bool> showTracksPlaylistPicker(
  BuildContext context,
  List<Track> tracks,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  return await showCupertinoModalPopup<bool>(
        context: context,
        barrierColor: const Color(0x440B0710),
        semanticsDismissible: true,
        builder: (_) => UncontrolledProviderScope(
          container: container,
          child: TrackOverflowSheet(
            track: tracks.first,
            trackContext: TrackActionContext.library,
            origin: context,
            tracksForPlaylist: tracks,
          ),
        ),
      ) ??
      false;
}

class TrackOverflowSheet extends ConsumerStatefulWidget {
  const TrackOverflowSheet({
    super.key,
    required this.track,
    required this.trackContext,
    required this.origin,
    this.queueItemId,
    this.queueIndex,
    this.onPlay,
    this.onRemovedFromQueue,
    this.onRemoveFromPlaylist,
    this.tracksForPlaylist,
  });

  final Track track;
  final TrackActionContext trackContext;
  final BuildContext origin;
  final String? queueItemId;
  final int? queueIndex;
  final VoidCallback? onPlay;
  final VoidCallback? onRemovedFromQueue;
  final VoidCallback? onRemoveFromPlaylist;
  final List<Track>? tracksForPlaylist;

  @override
  ConsumerState<TrackOverflowSheet> createState() => _TrackOverflowSheetState();
}

final _offlineStatusProvider = FutureProvider.autoDispose.family<bool?, String>(
  (ref, trackId) async {
    final db = ref.watch(appDatabaseProvider);
    final row = await (db.select(
      db.tracks,
    )..where((row) => row.id.equals(trackId))).getSingleOrNull();
    return row == null ? null : row.isPinnedOffline && row.isCached;
  },
  retry: (_, _) => null,
);

class _TrackOverflowSheetState extends ConsumerState<TrackOverflowSheet> {
  late bool _pickingPlaylist = _playlistOnly;
  double? _downloadProgress;
  YouTubeMusicCategory? _openingCollection;

  Track get _track => widget.track;
  bool get _inQueue => widget.trackContext == TrackActionContext.queue;
  bool get _nowPlaying => widget.trackContext == TrackActionContext.nowPlaying;
  bool get _playlistOnly => widget.tracksForPlaylist != null;

  void _close({bool? added}) => Navigator.of(context).pop(added);

  void _run(VoidCallback action) {
    _close();
    unawaited(HapticFeedback.lightImpact());
    action();
  }

  void _play() {
    if (widget.onPlay case final play? when !_inQueue) {
      _run(play);
      return;
    }
    final playback = ref.read(playbackRepositoryProvider);
    final queueItemId = widget.queueItemId;
    final queueIndex = widget.queueIndex;
    if (_inQueue && queueItemId != null) {
      _run(() => playback.skipToQueueItemById(queueItemId));
    } else if (_inQueue && queueIndex != null) {
      _run(() => playback.skipToQueueItem(queueIndex));
    } else {
      _run(() => playback.playTrack(_track));
    }
  }

  void _removeFromQueue() {
    final playback = ref.read(playbackRepositoryProvider);
    _close();
    unawaited(HapticFeedback.mediumImpact());
    if (widget.queueItemId case final id?) {
      unawaited(playback.removeQueueItem(id));
    } else if (widget.queueIndex case final index?) {
      unawaited(playback.removeFromQueue(index));
    }
    widget.onRemovedFromQueue?.call();
  }

  Future<void> _toggleDownload(bool downloaded) async {
    final repository = ref.read(cacheRepositoryProvider);
    final origin = widget.origin;
    final track = _track;
    if (track.youtubeVideoId != null && !downloaded) {
      final catalog = ref.read(youtubeMusicRepositoryProvider);
      setState(() => _downloadProgress = 0);
      unawaited(HapticFeedback.lightImpact());
      AppFailure? failure;
      try {
        await catalog.saveTracks([track], preserveExisting: true);
        final result = await repository.getOrDownloadTrack(
          track,
          onProgress: (progress) {
            if (mounted) setState(() => _downloadProgress = progress);
          },
        );
        failure = result.failureOrNull;
      } on AppFailure catch (error) {
        failure = error;
      }
      if (mounted) {
        ref.invalidate(_offlineStatusProvider(track.id));
        setState(() => _downloadProgress = null);
      }
      if (failure != null && origin.mounted) {
        await _showError(origin, 'Could Not Download Song', failure.message);
      }
      return;
    }
    _close();
    unawaited(HapticFeedback.lightImpact());
    final result = downloaded
        ? await repository.unpinTrackOffline(track.id)
        : await repository.pinTrackOffline(track.id);
    if (result.failureOrNull case final failure? when origin.mounted) {
      await _showError(
        origin,
        'Could Not Update Offline Download',
        failure.message,
      );
    }
  }

  void _openListenBrainz() {
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => const ListenBrainzSettingsPage(),
      ),
    );
  }

  Future<void> _openCollection(YouTubeMusicCategory category) async {
    final album = category == YouTubeMusicCategory.albums;
    final origin = widget.origin;
    final track = _track;
    final videoId = track.youtubeVideoId;
    if (videoId == null) {
      _run(() {
        Navigator.of(origin).push(
          CupertinoPageRoute<void>(
            builder: (_) => album
                ? AlbumDetailPage(albumId: track.albumId!)
                : ArtistDetailPage(artistId: track.artistId!),
          ),
        );
      });
      return;
    }

    if (_openingCollection != null) return;
    unawaited(HapticFeedback.lightImpact());
    setState(() => _openingCollection = category);
    YouTubeMusicCollection? collection;
    try {
      final links = await ref
          .read(youtubeMusicClientProvider)
          .getTrackCollections(videoId);
      collection = links.where((link) => link.category == category).firstOrNull;
    } on AppFailure {
      // The public catalog search can still find the release or artist.
    }
    if (!mounted ||
        !origin.mounted ||
        _pickingPlaylist ||
        ModalRoute.isCurrentOf(context) != true) {
      if (mounted) setState(() => _openingCollection = null);
      return;
    }
    final query = [
      if (album) (track.albumName ?? track.title),
      ?track.artistName,
    ].join(' ').trim();
    _close();
    if (collection != null) {
      openYouTubeMusicCollection(origin, collection);
    } else {
      Navigator.of(origin).push(
        CupertinoPageRoute<void>(
          builder: (_) => CupertinoPageScaffold(
            navigationBar: CupertinoNavigationBar(
              middle: Text(
                album ? 'YouTube Music Albums' : 'YouTube Music Artists',
              ),
            ),
            child: SafeArea(
              child: CustomScrollView(
                slivers: [
                  YouTubeMusicSearchSliver(
                    initialQuery: query.isEmpty ? track.title : query,
                    initialCategory: category,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
  }

  Widget _favoriteAction() {
    final favorite = ref.watch(isTrackFavoriteProvider(_track.id));
    final selected = favorite.value;
    return _ActionTile(
      label: switch (selected) {
        true => 'Favorited',
        false => 'Favorite',
        null => favorite.hasError ? 'Unavailable' : 'Checking favorite…',
      },
      icon: Icon(
        selected == true ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
        size: 26,
      ),
      highlighted: selected == true,
      onPressed: selected == null
          ? null
          : () {
              final repository = ref.read(favoriteRepositoryProvider);
              _run(() => repository.setFavorite(_track.id, !selected));
            },
    );
  }

  Widget _collectionRow(YouTubeMusicCategory category) {
    final album = category == YouTubeMusicCategory.albums;
    return _SheetRow(
      title: album ? 'Go to Album' : 'Go to Artist',
      subtitle: album ? _track.albumName : _track.artistName,
      leading: Icon(
        album ? Icons.album_outlined : CupertinoIcons.person,
        size: 23,
      ),
      busy: _openingCollection == category,
      onPressed: _openingCollection == null
          ? () => _openCollection(category)
          : null,
    );
  }

  Widget _menu() {
    final youtube = _track.youtubeVideoId != null;
    final jam = ref.watch(jamControlsProvider).value;
    final inJam = jam?.joined == true;
    final inAlbum = widget.trackContext == TrackActionContext.album;
    final inArtist = widget.trackContext == TrackActionContext.artist;
    final stored = youtube
        ? ref.watch(_offlineStatusProvider(_track.id)).value
        : null;
    final downloaded = stored ?? (_track.isPinnedOffline && _track.isCached);
    final progress = _downloadProgress;
    return Column(
      children: [
        _TrackHeader(track: _track, showSource: true),
        const SizedBox(height: 15),
        _ListenBrainzRow(track: _track, onConnect: _openListenBrainz),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!inJam)
              Expanded(
                child: _ActionTile(
                  icon: const CustomPaint(
                    size: Size(26, 19),
                    painter: _PlayNextIcon(),
                  ),
                  label: 'Play Next',
                  onPressed: () {
                    final playback = ref.read(playbackRepositoryProvider);
                    if (_inQueue) {
                      if (widget.queueItemId case final id?) {
                        _run(() => playback.moveQueueItemNext(id));
                      }
                    } else {
                      _run(() => playback.playNext(_track));
                    }
                  },
                ),
              ),
            if (!inJam) const SizedBox(width: 8),
            if (!inJam || youtube)
              Expanded(
                child: _ActionTile(
                  icon: const Icon(Icons.playlist_add, size: 28),
                  label: inJam ? 'Add to Jam' : 'Add to Queue',
                  onPressed: () {
                    final playback = ref.read(playbackRepositoryProvider);
                    _run(() => playback.playLast(_track));
                  },
                ),
              ),
            const SizedBox(width: 8),
            Expanded(child: _favoriteAction()),
          ],
        ),
        const SizedBox(height: 15),
        if (_nowPlaying && youtube && jamBaseUrl != null)
          _SheetRow(
            title: inJam ? 'Jam' : 'Start a Jam',
            leading: const Icon(CupertinoIcons.person_2, size: 22),
            onPressed: () {
              final jam = ref.read(jamControllerProvider);
              if (jam != null) {
                _run(
                  () => showJamSheet(
                    widget.origin,
                    jam,
                    create: !inJam,
                    fromNowPlaying: true,
                  ),
                );
              }
            },
          ),
        if (!_nowPlaying && (!inJam || (youtube && jam?.transport == true)))
          _SheetRow(
            title: _inQueue || inJam ? 'Play Now' : 'Play',
            leading: const Icon(CupertinoIcons.play, size: 22),
            onPressed: _play,
          ),
        if (_inQueue && !inJam)
          _SheetRow(
            title: 'Remove from Queue',
            leading: const Icon(CupertinoIcons.text_badge_minus, size: 23),
            onPressed: _removeFromQueue,
          ),
        if (!inAlbum && (youtube || _track.albumId != null))
          _collectionRow(YouTubeMusicCategory.albums),
        if (!inArtist && (youtube || _track.artistId != null))
          _collectionRow(YouTubeMusicCategory.artists),
        const SizedBox(height: 5),
        const _SheetDivider(),
        _SheetRow(
          title: 'Add to Playlist',
          leading: const Icon(Icons.playlist_add, size: 24),
          onPressed: () {
            unawaited(HapticFeedback.lightImpact());
            setState(() => _pickingPlaylist = true);
          },
        ),
        if (widget.onRemoveFromPlaylist case final remove?) ...[
          const _SheetDivider(),
          _SheetRow(
            title: 'Remove from Playlist',
            leading: const Icon(CupertinoIcons.text_badge_minus, size: 23),
            onPressed: () => _run(remove),
          ),
        ],
        if (musiiSongLink(_track.youtubeVideoId) case final link?) ...[
          const _SheetDivider(),
          _SheetRow(
            title: 'Share Song',
            leading: const Icon(CupertinoIcons.share, size: 22),
            onPressed: () =>
                _run(() => showYouTubeSongShare(widget.origin, link)),
          ),
        ],
        if (_nowPlaying &&
            youtube &&
            ref.read(jamControllerProvider)?.chat.supportsMoments == true) ...[
          const _SheetDivider(),
          _SheetRow(
            title: 'Share Moment',
            leading: const Icon(CupertinoIcons.clock, size: 22),
            onPressed: () {
              final controller = ref.read(jamControllerProvider);
              if (controller == null ||
                  !controller.chat.canShareMoment ||
                  controller.currentMomentTrack?.youtubeVideoId !=
                      _track.youtubeVideoId) {
                return;
              }
              _run(
                () => showJamMomentComposer(
                  widget.origin,
                  controller,
                  track: _track,
                ),
              );
            },
          ),
        ],
        const _SheetDivider(),
        _SheetRow(
          title: 'Lyrics',
          leading: const Icon(Icons.format_quote_outlined, size: 24),
          onPressed: () => _run(() {
            showLyricsSheet(widget.origin, _track, followPlayback: _nowPlaying);
          }),
        ),
        const _SheetDivider(),
        _SheetRow(
          title: 'Audio Information',
          leading: const Icon(CupertinoIcons.info_circle, size: 21),
          onPressed: () =>
              _run(() => showAudioInfoSheet(widget.origin, _track)),
        ),
        if (_track.driveFileId != null || youtube) ...[
          const _SheetDivider(),
          _SheetRow(
            title: progress != null
                ? 'Downloading… ${(progress * 100).floor()}%'
                : downloaded
                ? 'Remove Offline Download'
                : 'Download for Offline',
            leading: Icon(
              downloaded ? CupertinoIcons.trash : CupertinoIcons.cloud_download,
              size: 22,
            ),
            onPressed: progress == null
                ? () => _toggleDownload(downloaded)
                : null,
          ),
        ],
      ],
    );
  }

  void _back() => setState(() => _pickingPlaylist = false);

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(27);
    return PopScope(
      canPop: !_pickingPlaylist || _playlistOnly,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop &&
            _pickingPlaylist &&
            !_playlistOnly &&
            ModalRoute.isCurrentOf(context) == true) {
          _back();
        }
      },
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(3, 10, 3, _pickingPlaylist ? 11 : 7),
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                  child: Container(
                    foregroundDecoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: const Color(0x57B493A5),
                        width: 0.8,
                      ),
                    ),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xB44A363A),
                          Color(0xDB281F2C),
                          Color(0xCF3B2536),
                        ],
                        stops: [0, 0.58, 1],
                      ),
                    ),
                    child: DefaultTextStyle(
                      style: CupertinoTheme.of(context).textTheme.textStyle
                          .copyWith(color: _primary, fontSize: 15),
                      child: Stack(
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              15,
                              _pickingPlaylist ? 21 : 37,
                              15,
                              0,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_pickingPlaylist)
                                  Row(
                                    children: [
                                      if (_playlistOnly)
                                        const SizedBox(width: 44)
                                      else
                                        _RoundButton(
                                          icon: CupertinoIcons.chevron_left,
                                          label: 'Back to track actions',
                                          onPressed: _back,
                                        ),
                                      const Expanded(
                                        child: Text(
                                          'Add to Playlist',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      _RoundButton(
                                        icon: CupertinoIcons.xmark,
                                        label: 'Close',
                                        onPressed: _close,
                                      ),
                                    ],
                                  ),
                                Flexible(
                                  child: CustomScrollView(
                                    key: ValueKey(_pickingPlaylist),
                                    primary: false,
                                    shrinkWrap: true,
                                    slivers: [
                                      if (_pickingPlaylist)
                                        _PlaylistChoices(
                                          tracks:
                                              widget.tracksForPlaylist ??
                                              [_track],
                                          onAdded: () {
                                            if (_pickingPlaylist &&
                                                ModalRoute.isCurrentOf(
                                                      context,
                                                    ) ==
                                                    true) {
                                              _close(
                                                added: _playlistOnly
                                                    ? true
                                                    : null,
                                              );
                                            }
                                          },
                                        )
                                      else
                                        SliverToBoxAdapter(child: _menu()),
                                      SliverToBoxAdapter(
                                        child: SizedBox(
                                          height: _pickingPlaylist ? 27 : 19,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            top: 12,
                            left: 0,
                            right: 0,
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  width: 34,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: const Color(0x65F6EFF6),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (!_pickingPlaylist)
                            Positioned(
                              top: 6,
                              right: 8,
                              child: _RoundButton(
                                icon: CupertinoIcons.xmark,
                                label: 'Close',
                                onPressed: _close,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
