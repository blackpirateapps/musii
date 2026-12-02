import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../../../listenbrainz/data/listenbrainz_api.dart';
import '../../../listenbrainz/presentation/listenbrainz_links.dart';

class AlbumListenBrainzCard extends StatelessWidget {
  const AlbumListenBrainzCard({
    super.key,
    required this.album,
    required this.stats,
    required this.foreground,
    required this.muted,
    required this.stroke,
  });

  final ListenBrainzQuery album;
  final ListenBrainzStats? stats;
  final Color foreground;
  final Color muted;
  final Color stroke;

  @override
  Widget build(BuildContext context) {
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
                const Icon(
                  CupertinoIcons.headphones,
                  size: 16,
                  color: Color(0xFFEE3B64),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'ListenBrainz',
                    style: textStyle.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 30),
                      onPressed: () => openListenBrainzItem(
                        context,
                        album,
                        mbid: stats?.mbid,
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          Text(
                            'View on ListenBrainz',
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
                      label: 'Global listens',
                      value: stats?.listens,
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
                      value: stats?.listeners,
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
