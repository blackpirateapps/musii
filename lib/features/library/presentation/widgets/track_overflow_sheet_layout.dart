part of 'track_overflow_sheet.dart';

class _TrackHeader extends StatelessWidget {
  const _TrackHeader({required this.track, this.showSource = false});

  final Track track;
  final bool showSource;

  @override
  Widget build(BuildContext context) {
    final youtube = track.youtubeVideoId != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          AlbumArtwork(
            artworkPath: track.artworkPath,
            artworkUrl: track.artworkUrl,
            title: track.title,
            artist: track.artistName,
            size: showSource ? 75 : 72,
            borderRadius: 11,
          ),
          const SizedBox(width: 17),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  track.artistName ?? 'Unknown Artist',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _secondary, fontSize: 15),
                ),
                if (showSource && (youtube || track.driveFileId != null)) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      if (youtube)
                        Image.asset(
                          'assets/brands/youtube_music.png',
                          width: 17,
                          height: 17,
                        )
                      else
                        const Icon(
                          CupertinoIcons.cloud,
                          size: 17,
                          color: _secondary,
                        ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          youtube ? 'YouTube Music' : 'Google Drive',
                          style: const TextStyle(
                            color: _secondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LastFmRow extends ConsumerWidget {
  const _LastFmRow({required this.track, required this.onConnect});

  final Track track;
  final VoidCallback onConnect;

  Future<void> _openTrackHistory(
    BuildContext context,
    String username,
    String artist,
    String title,
  ) async {
    final opened = await const DefaultUrlLauncherService().launch(
      Uri(
        scheme: 'https',
        host: 'www.last.fm',
        pathSegments: [
          'user',
          username,
          'library',
          'music',
          artist,
          '_',
          title,
        ],
      ),
    );
    if (!opened && context.mounted) {
      await _showError(context, 'Could Not Open Last.fm', 'Try again.');
    }
  }

  Widget _action(String label, VoidCallback onPressed) => CupertinoButton(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    minimumSize: const Size(44, 32),
    onPressed: onPressed,
    child: Text(
      label,
      textAlign: TextAlign.end,
      style: const TextStyle(
        color: Color(0xFFFF859F),
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(lastFmAccountProvider);
    final artist = track.artistName?.trim();
    final title = track.title.trim();
    final status = account.when(
      loading: () => const Text('Loading…'),
      error: (_, _) =>
          _action('Retry', () => ref.invalidate(lastFmAccountProvider)),
      data: (account) {
        if (account == null || !account.isConnected) {
          return _action(
            account?.requiresReauth == true ? 'Reconnect' : 'Connect',
            onConnect,
          );
        }
        if (artist == null || artist.isEmpty || title.isEmpty) {
          return const Text('Unavailable');
        }
        final provider = lastFmTrackScrobbleCountProvider((
          username: account.username,
          artist: artist,
          title: title,
        ));
        return ref
            .watch(provider)
            .when(
              loading: () => const Text('Loading…'),
              error: (error, _) {
                if (error is LastFmNetworkFailure ||
                    error is LastFmRateLimitFailure) {
                  return _action('Retry', () => ref.invalidate(provider));
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (error case LastFmApiFailure(errorCode: 33))
                      const Padding(
                        padding: EdgeInsets.only(top: 5, right: 6),
                        child: Text(
                          'API key needs Pro',
                          textAlign: TextAlign.end,
                          style: TextStyle(color: _secondary, fontSize: 12),
                        ),
                      ),
                    _action(
                      'View on Last.fm',
                      () => _openTrackHistory(
                        context,
                        account.username,
                        artist,
                        title,
                      ),
                    ),
                  ],
                );
              },
              data: (count) => Text(
                '${NumberFormat.decimalPattern().format(count)} ${count == 1 ? 'scrobble' : 'scrobbles'}',
                textAlign: TextAlign.end,
              ),
            );
      },
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      constraints: const BoxConstraints(minHeight: 31),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: _fill,
        border: Border.all(color: _stroke, width: 0.7),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/brands/last_fm.png',
            width: 20,
            height: 20,
            color: _accent,
          ),
          const SizedBox(width: 9),
          const Expanded(
            child: Text('Last.fm', style: TextStyle(color: _secondary)),
          ),
          Expanded(
            child: Align(alignment: Alignment.centerRight, child: status),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size.square(44),
    onPressed: onPressed,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0x27FFF6FA),
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(
        dimension: 28,
        child: Icon(icon, size: 15, color: _primary, semanticLabel: label),
      ),
    ),
  );
}

class _PlayNextIcon extends CustomPainter {
  const _PlayNextIcon();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final triangle = Path()
      ..moveTo(2, 3)
      ..lineTo(13, 9.5)
      ..lineTo(2, 16)
      ..close();
    canvas.drawPath(triangle, paint);

    paint.color = _secondary;
    for (final (start, y) in [
      (12.0, 3.0),
      (16.0, 7.3),
      (16.0, 11.7),
      (12.0, 16.0),
    ]) {
      canvas.drawLine(Offset(start, y), Offset(25, y), paint);
    }
  }

  @override
  bool shouldRepaint(_PlayNextIcon oldDelegate) => false;
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.highlighted = false,
  });

  final Widget icon;
  final String label;
  final VoidCallback? onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: Size.zero,
    onPressed: onPressed,
    child: Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 63),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _stroke, width: 0.75),
        color: highlighted ? const Color(0x25AB566A) : _fill,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 26,
            child: Center(
              child: IconTheme(
                data: IconThemeData(
                  size: 24,
                  color: highlighted ? _accent : _primary,
                ),
                child: icon,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: onPressed == null ? _secondary : _primary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}

class _SheetDivider extends StatelessWidget {
  const _SheetDivider({this.inset = 2});

  final double inset;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: inset),
    child: const SizedBox(
      height: 0.65,
      width: double.infinity,
      child: ColoredBox(color: _stroke),
    ),
  );
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.title,
    required this.leading,
    required this.onPressed,
    this.subtitle,
    this.largeLeading = false,
    this.minimumHeight,
    this.busy = false,
  });

  final String title;
  final Widget leading;
  final VoidCallback? onPressed;
  final String? subtitle;
  final bool largeLeading;
  final double? minimumHeight;
  final bool busy;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    minimumSize: Size.zero,
    padding: EdgeInsets.zero,
    onPressed: onPressed,
    child: Container(
      constraints: BoxConstraints(
        minHeight:
            minimumHeight ?? (largeLeading ? 63 : (subtitle == null ? 46 : 53)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: largeLeading ? 8 : 6,
      ),
      child: Row(
        children: [
          SizedBox(
            width: largeLeading ? 48 : 29,
            child: Align(
              alignment: Alignment.centerLeft,
              child: IconTheme(
                data: const IconThemeData(color: _primary),
                child: leading,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _primary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle case final subtitle?) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _secondary, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (busy)
            const CupertinoActivityIndicator(radius: 7, color: _primary)
          else
            const Icon(CupertinoIcons.chevron_right, size: 13, color: _primary),
        ],
      ),
    ),
  );
}
