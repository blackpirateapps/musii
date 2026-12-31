import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/lyric_model.dart';

String lyricsSourceName(LyricSource? source) => switch (source) {
  null || LyricSource.none => 'Automatic',
  LyricSource.lrclib => 'LRCLIB',
  LyricSource.youtubeMusic => 'YouTube Music',
  LyricSource.netease => 'NetEase',
  LyricSource.qqMusic => 'QQ Music',
  LyricSource.embeddedSynced || LyricSource.embeddedPlain => 'Embedded lyrics',
  LyricSource.sidecarLrc => 'Sidecar lyrics',
};

class LyricsGlass extends StatelessWidget {
  const LyricsGlass({
    super.key,
    required this.radius,
    required this.child,
    this.menu = false,
    this.blur = true,
  });

  final double radius;
  final Widget child;
  final bool menu;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final opaque =
        MediaQuery.highContrastOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    final border = BorderRadius.circular(radius);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        gradient: opaque
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: menu
                    ? const [Color(0xf0433b5b), Color(0xee252543)]
                    : const [Color(0x6ea9a8c4), Color(0x346c6889)],
              ),
        color: opaque ? const Color(0xff292639) : null,
        borderRadius: border,
        border: Border.all(
          color: opaque ? const Color(0xffc2b9d7) : const Color(0x4dcccae6),
        ),
      ),
      child: child,
    );
    return ClipRRect(
      borderRadius: border,
      child: opaque || !blur
          ? surface
          : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 13, sigmaY: 13),
              child: surface,
            ),
    );
  }
}

class LyricsSourcePicker extends StatefulWidget {
  const LyricsSourcePicker({
    super.key,
    required this.sources,
    required this.selected,
    required this.onSelected,
  });

  final List<LyricSource> sources;
  final LyricSource? selected;
  final ValueChanged<LyricSource?> onSelected;

  @override
  State<LyricsSourcePicker> createState() => _LyricsSourcePickerState();
}

typedef _Choice = ({LyricSource? source});

class _LyricsSourcePickerState extends State<LyricsSourcePicker> {
  final _focus = FocusNode(debugLabel: 'Lyrics source');
  RawDialogRoute<_Choice>? _route;

  @override
  void dispose() {
    final route = _route;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    _focus.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_route != null) return;
    final navigator = Navigator.of(context);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final button = context.findRenderObject()! as RenderBox;
    final anchor =
        button.localToGlobal(Offset.zero, ancestor: overlay) & button.size;
    final selected = widget.selected;
    final sources = [null, ...widget.sources];
    final trailingOnRight = Directionality.of(context) == TextDirection.ltr;
    final route = RawDialogRoute<_Choice>(
      barrierDismissible: true,
      barrierLabel: CupertinoLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: const Color(0x00000000),
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 150),
      transitionBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (context, _, _) {
        final safe = MediaQuery.paddingOf(context);
        final size = MediaQuery.sizeOf(context);
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final width = math.min(
          218.0 * math.max(1.0, scale),
          size.width - safe.horizontal - 24,
        );
        final left = (trailingOnRight ? anchor.right - width : anchor.left)
            .clamp(safe.left + 12, size.width - safe.right - width - 12);
        final top = (anchor.bottom + 4).clamp(
          safe.top + 8,
          size.height - safe.bottom - 90,
        );
        final maxHeight = size.height - safe.bottom - top - 10;

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).pop(),
          },
          child: Stack(
            children: [
              Positioned(
                top: top,
                left: left,
                width: width,
                child: LyricsGlass(
                  radius: 20,
                  menu: true,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxHeight),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                            child: Semantics(
                              header: true,
                              child: const Text(
                                'Lyrics Source',
                                style: TextStyle(
                                  color: Color(0xffded6ee),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          for (final source in sources) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: SizedBox(
                                height: 1,
                                child: ColoredBox(color: Color(0x32ffffff)),
                              ),
                            ),
                            Semantics(
                              selected: source == selected,
                              child: CupertinoButton(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                minimumSize: const Size(44, 44),
                                onPressed: () =>
                                    Navigator.of(context).pop((source: source)),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        lyricsSourceName(source),
                                        style: const TextStyle(
                                          color: CupertinoColors.white,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    if (source == selected)
                                      const Icon(
                                        CupertinoIcons.checkmark_alt,
                                        color: Color(0xffdeb5ff),
                                        size: 20,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    setState(() => _route = route);
    final choice = await navigator.push(route);
    if (!mounted) return;
    setState(() => _route = null);
    if (choice != null) widget.onSelected(choice.source);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final label = lyricsSourceName(widget.selected);
    return Semantics(
      label: 'Lyrics source, $label',
      expanded: _route != null,
      child: CupertinoButton(
        key: const ValueKey('lyrics-source-button'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        focusNode: _focus,
        onPressed: _open,
        child: LyricsGlass(
          radius: 26,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: CupertinoColors.white,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    CupertinoIcons.chevron_down,
                    size: 12,
                    color: CupertinoColors.white,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
