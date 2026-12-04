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
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    onPressed: onPressed,
    child: Semantics(label: label, excludeSemantics: true, child: child),
  );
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
