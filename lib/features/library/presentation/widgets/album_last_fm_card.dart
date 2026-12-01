import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/url_launcher_service.dart';
import '../../../last_fm/presentation/providers/last_fm_providers.dart';

class AlbumLastFmCard extends ConsumerWidget {
  const AlbumLastFmCard({
    super.key,
    required this.title,
    required this.artist,
    required this.foreground,
    required this.muted,
    required this.stroke,
  });

  final String title;
  final String? artist;
  final Color foreground;
  final Color muted;
  final Color stroke;

  Future<void> _openAlbum(BuildContext context, String artist) async {
    final opened = await const DefaultUrlLauncherService().launch(
      Uri(
        scheme: 'https',
        host: 'www.last.fm',
        pathSegments: ['music', artist, title],
      ),
    );
    if (!opened && context.mounted) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          content: const Text('Could not open Last.fm.'),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artist = this.artist;
    final accountState = artist == null
        ? null
        : ref.watch(lastFmAccountProvider);
    final account = accountState?.value;
    final stats = artist == null || accountState?.isLoading == true
        ? null
        : ref.watch(
            lastFmAlbumStatsProvider((
              artist: artist,
              album: title,
              username: account?.isConnected == true ? account?.username : null,
            )),
          );
    final locale = Localizations.localeOf(context).toLanguageTag();
    final countFormat = NumberFormat.decimalPattern(locale);
    final listenerFormat = NumberFormat.compact(locale: locale);
    final textStyle = CupertinoTheme.of(context).textTheme.textStyle;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stroke, width: 0.8),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 12, 10),
        child: Column(
          children: [
            Row(
              children: [
                Image.asset(
                  'assets/brands/last_fm.png',
                  width: 20,
                  height: 14,
                  color: const Color(0xFFEE3B64),
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Last.fm',
                    style: textStyle.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ),
                if (artist != null)
                  Expanded(
                    flex: 3,
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 30),
                        onPressed: () => _openAlbum(context, artist),
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          children: [
                            Text(
                              'View on Last.fm',
                              style: TextStyle(fontSize: 10, color: muted),
                            ),
                            Icon(
                              CupertinoIcons.arrow_up_right_square,
                              size: 12,
                              color: muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 1),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'Your scrobbles',
                      value: stats?.value?.userScrobbles,
                      format: countFormat,
                      foreground: foreground,
                      muted: muted,
                    ),
                  ),
                  SizedBox(width: 0.8, child: ColoredBox(color: stroke)),
                  const SizedBox(width: 19),
                  Expanded(
                    child: _Stat(
                      label: 'Global listeners',
                      value: stats?.value?.listeners,
                      format: listenerFormat,
                      foreground: foreground,
                      muted: muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.format,
    required this.foreground,
    required this.muted,
  });

  final String label;
  final int? value;
  final NumberFormat format;
  final Color foreground;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final textStyle = CupertinoTheme.of(context).textTheme.textStyle;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final spokenValue = value == null
        ? 'unavailable'
        : NumberFormat.decimalPattern(locale).format(value);
    return Semantics(
      label: '$label, $spokenValue',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value == null ? '—' : format.format(value),
            style: textStyle.copyWith(
              fontSize: 15,
              height: 1.16,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
          Text(label, style: textStyle.copyWith(fontSize: 11, color: muted)),
        ],
      ),
    );
  }
}
