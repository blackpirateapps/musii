import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/failures.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../library/presentation/widgets/album_artwork.dart';

Color importAccent(BuildContext context) => CupertinoDynamicColor.resolve(
  const CupertinoDynamicColor.withBrightness(
    color: Color(0xFFC90048),
    darkColor: Color(0xFFFA417C),
  ),
  context,
);

class ImportFrame extends StatelessWidget {
  const ImportFrame({
    super.key,
    required this.title,
    this.trailing,
    required this.body,
    this.actions = const [],
  });

  final String title;
  final Widget? trailing;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoTheme.of(context);
    final background = CupertinoDynamicColor.resolve(
      theme.scaffoldBackgroundColor,
      context,
    );
    return CupertinoPageScaffold(
      backgroundColor: background,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(
                importAccent(context).withValues(alpha: .095),
                background,
              ),
              background,
            ],
            stops: const [0, .78],
          ),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CupertinoButton(
                        padding: const EdgeInsets.only(right: 8),
                        onPressed: () => Navigator.maybePop(context),
                        child: const Icon(
                          CupertinoIcons.back,
                          semanticLabel: 'Back',
                        ),
                      ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: theme.textTheme.navLargeTitleTextStyle
                                .copyWith(fontSize: 30, letterSpacing: -.9),
                          ),
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Expanded(child: body),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    ...actions,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ImportGroup extends StatelessWidget {
  const ImportGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final line = CupertinoDynamicColor.resolve(
      CupertinoColors.separator,
      context,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CupertinoDynamicColor.resolve(
          CupertinoColors.tertiarySystemFill,
          context,
        ).withValues(alpha: .10),
        border: Border.all(color: line.withValues(alpha: .32)),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index != 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: ColoredBox(
                  color: line.withValues(alpha: .28),
                  child: const SizedBox(height: .7, width: double.infinity),
                ),
              ),
            child,
          ],
        ],
      ),
    );
  }
}

class ImportLabel extends StatelessWidget {
  const ImportLabel(this.value, {super.key});
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
    child: Semantics(
      header: true,
      child: Text(
        value,
        style: const TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -.5,
        ),
      ),
    ),
  );
}

class ImportTile extends StatelessWidget {
  const ImportTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.leading,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = iconColor ?? importAccent(context);
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          if (leading != null || icon != null) ...[
            leading ??
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(AppRadii.artwork),
                  ),
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(icon, color: accent, size: 21),
                  ),
                ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null || onTap != null) ...[
            const SizedBox(width: AppSpacing.sm),
            trailing ??
                Icon(
                  CupertinoIcons.chevron_right,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  size: 15,
                ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: DefaultTextStyle(
        style: CupertinoTheme.of(context).textTheme.textStyle
            .copyWith(color: CupertinoColors.label.resolveFrom(context)),
        child: content,
      ),
    );
  }
}

class ImportButton extends StatelessWidget {
  const ImportButton(
    this.label, {
    super.key,
    this.onPressed,
    this.primary = false,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool busy;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.center,
    child: SizedBox(
      width: double.infinity,
      child: CupertinoButton(
        color: primary ? importAccent(context) : null,
        borderRadius: BorderRadius.circular(AppRadii.card),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        onPressed: busy ? null : onPressed,
        child: busy
            ? const CupertinoActivityIndicator()
            : Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: onPressed == null
                      ? CupertinoColors.secondaryLabel.resolveFrom(context)
                      : primary
                      ? CupertinoColors.white
                      : importAccent(context),
                ),
              ),
      ),
    ),
  );
}

class ImportCover extends StatelessWidget {
  const ImportCover({super.key, this.track, this.size = 56});
  final Track? track;
  final double size;

  @override
  Widget build(BuildContext context) {
    final track = this.track;
    if (track != null &&
        (track.artworkUrl != null || track.artworkPath != null)) {
      return AlbumArtwork(
        artworkPath: track.artworkPath,
        artworkUrl: track.artworkUrl,
        size: size,
        borderRadius: AppRadii.artwork,
      );
    }
    final accent = importAccent(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: .82),
            Color.alphaBlend(
              accent.withValues(alpha: .38),
              const Color(0xFF282044),
            ),
          ],
        ),
        borderRadius: BorderRadius.circular(
          size > 100 ? AppRadii.card : AppRadii.artwork,
        ),
      ),
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(
          CupertinoIcons.music_note_list,
          size: size * .42,
          color: CupertinoColors.white,
        ),
      ),
    );
  }
}

Widget importPreview(String name, int count, {Track? cover, String? source}) =>
    ImportGroup(
      children: [
        ImportTile(
          title: name,
          subtitle: '$count songs${source == null ? '' : ' · $source'}',
          leading: ImportCover(track: cover, size: 70),
        ),
      ],
    );

String importError(Object error) => switch (error) {
  AppFailure(:final message) => message,
  PlatformException(:final message) =>
    message ?? 'The file picker could not open.',
  MissingPluginException() =>
    'Playlist file selection is available on Android.',
  _ => 'This action could not finish. Try again.',
};

Future<bool> confirmImportAction(
  BuildContext context,
  String title,
  String message,
  String action, {
  bool destructive = false,
}) async =>
    await showCupertinoDialog<bool>(
      context: context,
      builder: (dialog) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: !destructive,
            isDestructiveAction: destructive,
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<void> showImportError(BuildContext context, Object error) =>
    showCupertinoDialog<void>(
      context: context,
      builder: (dialog) => CupertinoAlertDialog(
        title: const Text('Playlist import'),
        content: Text(importError(error)),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('OK'),
          ),
        ],
      ),
    );

String importDurationLabel(int milliseconds) {
  if (milliseconds <= 0) return '';
  final seconds = milliseconds ~/ 1000;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String importTrackDetails(Track track) => [
  track.artistName,
  if (track.explicit == true) 'Explicit',
  importDurationLabel(track.durationMs),
  track.driveFileId == null ? 'YouTube Music' : 'Google Drive',
].whereType<String>().where((part) => part.isNotEmpty).join(' · ');
