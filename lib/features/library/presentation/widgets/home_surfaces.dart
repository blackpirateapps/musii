import 'package:flutter/cupertino.dart';

import '../../../../core/constants/app_constants.dart';

Color homeSecondaryColor(BuildContext context) =>
    CupertinoTheme.brightnessOf(context) == Brightness.dark
    ? const Color(0xFFAEAFB7)
    : const Color(0xFF575761);

Color homeActionColor(BuildContext context) =>
    CupertinoTheme.brightnessOf(context) == Brightness.dark
    ? CupertinoTheme.of(context).primaryColor
    : const Color(0xFFC21D50);

class HomeSurface extends StatelessWidget {
  const HomeSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? const Color(0x1A85899D) : const Color(0xDDF2F2F7),
        borderRadius: AppRadii.artworkRadius,
        border: Border.all(
          color: dark ? const Color(0x28FFFFFF) : const Color(0x19000000),
        ),
      ),
      child: child,
    );
  }
}

class HomeIconButton extends StatelessWidget {
  const HomeIconButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    minimumSize: const Size.square(48),
    padding: EdgeInsets.zero,
    onPressed: onPressed,
    child: Semantics(label: label, excludeSemantics: true, child: child),
  );
}

class HomePlayIcon extends StatelessWidget {
  const HomePlayIcon({super.key, this.playing = false, this.loading = false});

  final bool playing;
  final bool loading;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Color(0xFFCC0B51),
      shape: BoxShape.circle,
    ),
    child: SizedBox.square(
      dimension: 34,
      child: Center(
        child: loading
            ? const CupertinoActivityIndicator(color: CupertinoColors.white)
            : Icon(
                playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                size: 16,
                color: CupertinoColors.white,
              ),
      ),
    ),
  );
}

class HomeActionRow extends StatelessWidget {
  const HomeActionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onPressed,
  });

  final Widget icon;
  final String title;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.xs,
      AppSpacing.lg,
      0,
    ),
    child: HomeSurface(
      child: CupertinoButton(
        minimumSize: const Size.square(48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 6,
        ),
        onPressed: onPressed,
        child: Row(
          children: [
            ExcludeSemantics(child: icon),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? CupertinoIcons.chevron_left
                  : CupertinoIcons.chevron_right,
              size: 16,
              color: homeSecondaryColor(context),
            ),
          ],
        ),
      ),
    ),
  );
}

class HomeBackdrop extends StatelessWidget {
  const HomeBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return RepaintBoundary(
      child: ColoredBox(
        color: dark ? const Color(0xFF121318) : const Color(0xFFFBF8FA),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 520,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topRight,
                    radius: 1.15,
                    colors: dark
                        ? const [Color(0xFF18243D), Color(0x0018243D)]
                        : const [Color(0xFFF0EAFB), Color(0x00F0EAFB)],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 490,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topLeft,
                    radius: 1.2,
                    colors: dark
                        ? const [
                            Color(0xEF54232F),
                            Color(0x803C2039),
                            Color(0x003C2039),
                          ]
                        : const [
                            Color(0xFFFDE1EE),
                            Color(0xFFFBEAF1),
                            Color(0x00FBEAF1),
                          ],
                    stops: const [0, 0.38, 1],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TwilightBackdrop extends StatelessWidget {
  const TwilightBackdrop({super.key, this.light = false});

  final bool light;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: light
          ? const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment(0.9, 0.1),
                  colors: [
                    Color(0xFFF9E5DC),
                    Color(0xFFE7E9F6),
                    Color(0x00FFFFFF),
                  ],
                  stops: [0, 0.36, 0.75],
                ),
              ),
            )
          : const Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 430,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0.94, -0.92),
                        radius: 1.12,
                        colors: [
                          Color(0xE51C2941),
                          Color(0x75192336),
                          Color(0x00192336),
                        ],
                        stops: [0, 0.50, 1],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 400,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(-0.65, -0.76),
                        radius: 0.98,
                        colors: [
                          Color(0xDF49302B),
                          Color(0xAD38262D),
                          Color(0x40322333),
                          Color(0x00322333),
                        ],
                        stops: [0, 0.38, 0.68, 1],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
