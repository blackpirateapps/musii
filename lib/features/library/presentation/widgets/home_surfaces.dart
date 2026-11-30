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
