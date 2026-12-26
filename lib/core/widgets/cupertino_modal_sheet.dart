import 'package:flutter/cupertino.dart';

/// Presents existing bottom-aligned content with the Cupertino sheet
/// transition and a tap-to-dismiss barrier.
Future<void> showCupertinoModalSheet({
  required BuildContext context,
  required WidgetBuilder builder,
  Color barrierColor = kCupertinoModalBarrierColor,
  bool semanticsDismissible = false,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  _CupertinoModalSheetRoute(
    scrollableBuilder: (context, _) => DisplayFeatureSubScreen(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Builder(builder: builder),
      ),
    ),
    barrierColor: CupertinoDynamicColor.resolve(barrierColor, context),
    barrierLabel: CupertinoLocalizations.of(context).modalBarrierDismissLabel,
    semanticsDismissible: semanticsDismissible,
  ),
);

class _CupertinoModalSheetRoute extends CupertinoSheetRoute<void> {
  _CupertinoModalSheetRoute({
    required super.scrollableBuilder,
    required this.barrierColor,
    required this.barrierLabel,
    required this.semanticsDismissible,
  }) : super(enableDrag: false);

  @override
  final Color barrierColor;

  @override
  final String barrierLabel;

  @override
  final bool semanticsDismissible;

  @override
  bool get barrierDismissible => true;
}
