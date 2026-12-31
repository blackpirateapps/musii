import 'package:flutter/cupertino.dart';

import '../../domain/entities/lyric_image_options.dart';
import 'lyric_card.dart';

const _line = Color(0x26ffffff);
const _foreground = CupertinoColors.white;

class LyricImageControls extends StatelessWidget {
  const LyricImageControls({
    super.key,
    required this.assets,
    required this.options,
    required this.enabled,
    required this.onChanged,
  });

  final LyricCardAssets assets;
  final LyricImageOptions options;
  final bool enabled;
  final ValueChanged<LyricImageOptions> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoTheme.of(context);
    final accent = theme.primaryColor;
    final onAccent = theme.primaryContrastingColor;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 306 ||
            MediaQuery.textScalerOf(context).scale(14) > 18;
        return DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0x18000000),
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(top: BorderSide(color: _line)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _row(
                  'Format',
                  stacked: stacked,
                  child: _segments(
                    current: options.format,
                    choices: LyricImageFormat.values,
                    label: (format) => format.label,
                    icon: stacked ? null : _formatIcon,
                    accent: accent,
                    onAccent: onAccent,
                    onSelected: (format) =>
                        onChanged(options.copyWith(format: format)),
                  ),
                ),
                _row(
                  'Design',
                  stacked: stacked,
                  alignTop: true,
                  child: _designs(accent),
                ),
                if (options.style == LyricImageStyle.minimal)
                  _row(
                    'Appearance',
                    stacked: stacked,
                    child: _segments(
                      current: options.light,
                      choices: const [false, true],
                      label: (light) => light ? 'Light' : 'Dark',
                      accent: accent,
                      onAccent: onAccent,
                      onSelected: (light) =>
                          onChanged(options.copyWith(light: light)),
                    ),
                  )
                else if (options.style != LyricImageStyle.artwork)
                  _row('Palette', stacked: stacked, child: _palettes(accent)),
                _thumbnailSwitch(accent),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row(
    String label, {
    required bool stacked,
    required Widget child,
    bool alignTop = false,
  }) {
    final title = Text(
      label,
      style: const TextStyle(
        color: _foreground,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [title, const SizedBox(height: 5), child],
              )
            : Row(
                crossAxisAlignment: alignTop
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 75,
                    child: Padding(
                      padding: EdgeInsets.only(top: alignTop ? 4 : 0),
                      child: title,
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
      ),
    );
  }

  Widget _segments<T extends Object>({
    required T current,
    required List<T> choices,
    required String Function(T) label,
    Widget Function(T, Color)? icon,
    required Color accent,
    required Color onAccent,
    required ValueChanged<T> onSelected,
  }) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(11),
    ),
    child: CupertinoSlidingSegmentedControl<T>(
      groupValue: current,
      disabledChildren: enabled ? const <Never>{} : choices.toSet(),
      backgroundColor: const Color(0x0cffffff),
      thumbColor: accent,
      proportionalWidth: false,
      padding: const EdgeInsets.all(2),
      onValueChanged: (choice) {
        if (choice != null && choice != current) onSelected(choice);
      },
      children: {
        for (final choice in choices)
          choice: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Center(
                child: Wrap(
                  spacing: 4,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (icon != null)
                      icon(choice, choice == current ? onAccent : _foreground),
                    Text(
                      label(choice),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: choice == current ? onAccent : _foreground,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      },
    ),
  );

  Widget _formatIcon(LyricImageFormat format, Color color) => Container(
    height: 13,
    width: switch (format) {
      LyricImageFormat.story => 8,
      LyricImageFormat.square => 13,
      LyricImageFormat.portrait => 10,
    },
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(2),
      border: Border.all(color: color, width: 1.4),
    ),
  );

  Widget _designs(Color accent) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final style in LyricImageStyle.values)
        Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: style == LyricImageStyle.gradient ? 0 : 6,
            ),
            child: _design(style, accent),
          ),
        ),
    ],
  );

  Widget _design(LyricImageStyle style, Color accent) {
    final selected = options.style == style;
    final artwork = assets.artwork?.image;
    final available = style != LyricImageStyle.artwork || artwork != null;
    final palette = lyricImagePalette(options.palette, assets);
    final gradient = switch (style) {
      LyricImageStyle.gradient => RadialGradient(
        center: const Alignment(0.40, -0.35),
        radius: 0.86,
        colors: [palette.accent, palette.midtone, palette.base],
      ),
      LyricImageStyle.minimal => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff5f4957), Color(0xff382931), Color(0xff9c7c80)],
        stops: [0, 0.59, 0.60],
      ),
      _ => null,
    };
    return Semantics(
      selected: selected,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(44),
        onPressed: enabled && available && !selected
            ? () => onChanged(options.copyWith(style: style))
            : null,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1.13,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? accent : _line,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: gradient == null
                          ? palette.base.withValues(alpha: 0.55)
                          : null,
                      gradient: gradient,
                    ),
                    child: switch (style) {
                      LyricImageStyle.artwork when artwork != null => RawImage(
                        image: artwork,
                        fit: BoxFit.cover,
                      ),
                      LyricImageStyle.artwork => const Center(
                        child: Icon(
                          CupertinoIcons.photo,
                          color: Color(0x77ffffff),
                          size: 20,
                        ),
                      ),
                      LyricImageStyle.nowPlaying => const Center(
                        child: Icon(
                          CupertinoIcons.waveform,
                          color: Color(0xffe3ccd4),
                          size: 23,
                        ),
                      ),
                      _ => null,
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              style == LyricImageStyle.nowPlaying ? 'Playing' : style.label,
              semanticsLabel: style.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: available ? _foreground : const Color(0x88ffffff),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _palettes(Color accent) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    children: [
      for (final choice in LyricImagePalette.values)
        Flexible(child: _palette(choice, accent)),
    ],
  );

  Widget _palette(LyricImagePalette choice, Color accent) {
    final selected = options.palette == choice;
    final palette = lyricImagePalette(choice, assets);
    return Semantics(
      label: choice.label,
      selected: selected,
      child: CupertinoButton(
        padding: const EdgeInsets.all(2),
        minimumSize: const Size.square(44),
        onPressed: enabled && !selected
            ? () => onChanged(options.copyWith(palette: choice))
            : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.accent, palette.midtone, palette.base],
            ),
            border: Border.all(
              color: selected ? accent : const Color(0x54ffffff),
              width: selected ? 2 : 1,
            ),
          ),
          child: const SizedBox.square(dimension: 38),
        ),
      ),
    );
  }

  Widget _thumbnailSwitch(Color accent) => MergeSemantics(
    child: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Album artwork',
              style: TextStyle(color: _foreground, fontSize: 14),
            ),
          ),
          CupertinoSwitch(
            value: options.thumbnail,
            activeTrackColor: accent,
            onChanged: enabled
                ? (thumbnail) =>
                      onChanged(options.copyWith(thumbnail: thumbnail))
                : null,
          ),
        ],
      ),
    ),
  );
}
