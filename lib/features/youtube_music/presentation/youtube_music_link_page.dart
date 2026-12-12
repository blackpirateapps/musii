import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/error/failures.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../library/presentation/widgets/album_artwork.dart';
import '../../cache/presentation/track_title.dart';

enum _PlaybackAction { play, playNext, queue }

final _sharedSongProvider = FutureProvider.autoDispose.family<Track, String>(
  (ref, videoId) => ref.watch(youtubeMusicRepositoryProvider).loadSong(videoId),
  retry: (_, _) => null,
);

class YouTubeMusicLinkPage extends ConsumerStatefulWidget {
  const YouTubeMusicLinkPage({super.key}) : sharedVideoId = null;

  const YouTubeMusicLinkPage.shared({super.key, required String videoId})
    : sharedVideoId = videoId;

  final String? sharedVideoId;

  @override
  ConsumerState<YouTubeMusicLinkPage> createState() =>
      _YouTubeMusicLinkPageState();
}

class _YouTubeMusicLinkPageState extends ConsumerState<YouTubeMusicLinkPage> {
  final _link = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || _loading) return;
    _link.text = clipboard?.text?.trim() ?? '';
    setState(() => _error = null);
  }

  Future<void> _submit(_PlaybackAction action, [Track? sharedTrack]) async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final repository = ref.read(youtubeMusicRepositoryProvider);
    try {
      final Track track;
      if (sharedTrack != null) {
        await repository.saveTracks([sharedTrack], preserveExisting: true);
        track = sharedTrack;
      } else {
        final result = await repository.importLink(_link.text);
        if (result.failureOrNull case final failure?) throw failure;
        track = result.dataOrNull!;
      }
      if (!mounted) return;
      final playback = ref.read(playbackRepositoryProvider);
      switch (action) {
        case _PlaybackAction.play:
          await playback.playTrack(track, queue: [track]);
        case _PlaybackAction.playNext:
          await playback.playNext(track);
        case _PlaybackAction.queue:
          await playback.playLast(track);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is AppFailure
            ? error.message
            : 'Could not open this song. Try again.';
      });
    }
  }

  Widget _sharedSong(AsyncValue<Track> song, VoidCallback retry) => song.when(
    loading: () => const Center(child: CupertinoActivityIndicator()),
    error: (error, _) => Column(
      children: [
        Text(
          error is AppFailure ? error.message : 'Could not load this song.',
          textAlign: TextAlign.center,
        ),
        CupertinoButton(onPressed: retry, child: const Text('Retry')),
      ],
    ),
    data: (track) => Column(
      children: [
        AlbumArtwork(
          artworkUrl: track.artworkUrl,
          title: track.title,
          artist: track.artistName,
          size: 184,
          borderRadius: AppRadii.card,
        ),
        const SizedBox(height: AppSpacing.md),
        TrackTitle(
          track: track,
          style: CupertinoTheme.of(context).textTheme.navTitleTextStyle,
          textAlign: TextAlign.center,
        ),
        if (track.artistName case final artist?)
          Text(artist, textAlign: TextAlign.center),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final videoId = widget.sharedVideoId;
    final provider = videoId == null ? null : _sharedSongProvider(videoId);
    final shared = provider == null ? null : ref.watch(provider);
    final track = shared?.asData?.value;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(videoId == null ? 'YouTube Music' : 'Shared Song'),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            if (shared != null)
              _sharedSong(shared, () => ref.invalidate(provider!))
            else
              Row(
                children: [
                  Expanded(
                    child: CupertinoTextField(
                      controller: _link,
                      enabled: !_loading,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      enableSuggestions: false,
                      clearButtonMode: OverlayVisibilityMode.editing,
                      placeholder: 'Song link',
                      onSubmitted: (_) => _submit(_PlaybackAction.play),
                    ),
                  ),
                  CupertinoButton(
                    onPressed: _loading ? null : _paste,
                    child: const Text('Paste'),
                  ),
                ],
              ),
            if (error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(
                    color: CupertinoColors.systemRed.resolveFrom(context),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            if (_loading)
              const Center(child: CupertinoActivityIndicator())
            else if (shared == null || track != null) ...[
              CupertinoButton.filled(
                onPressed: () => _submit(_PlaybackAction.play, track),
                child: const Text('Play Now'),
              ),
              CupertinoButton(
                onPressed: () => _submit(_PlaybackAction.playNext, track),
                child: const Text('Play Next'),
              ),
              CupertinoButton(
                onPressed: () => _submit(_PlaybackAction.queue, track),
                child: const Text('Add to Queue'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
