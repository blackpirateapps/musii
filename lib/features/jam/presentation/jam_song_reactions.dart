part of 'jam_sheet.dart';

class _JamReactionBar extends StatelessWidget {
  const _JamReactionBar({required this.reactions});

  final JamReactions reactions;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: reactions,
      child: _ReactionFlash(reactions: reactions),
      builder: (context, feedback) {
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 4.0;
                  final scaler = MediaQuery.textScalerOf(context);
                  final minimum = math.max(
                    44.0,
                    scaler.scale(18) * 1.25 + scaler.scale(12) * .7 + 10,
                  );
                  final fits = ((constraints.maxWidth + gap) / (minimum + gap))
                      .floor();
                  final columns = fits >= 6
                      ? 6
                      : math.min(3, math.max(1, fits));
                  final width =
                      (constraints.maxWidth - (columns - 1) * gap) / columns;
                  return Wrap(
                    spacing: gap,
                    children: [
                      for (final reaction in JamReaction.values)
                        SizedBox(
                          width: width,
                          child: _ReactionButton(
                            reaction: reaction,
                            count: reactions.count(reaction),
                            selected: reactions.selected == reaction,
                            onPressed: reactions.enabled
                                ? () => reactions.toggle(reaction)
                                : null,
                          ),
                        ),
                    ],
                  );
                },
              ),
              feedback!,
            ],
          ),
        );
      },
    );
  }
}

class _ReactionButton extends StatefulWidget {
  const _ReactionButton({
    required this.reaction,
    required this.count,
    required this.selected,
    required this.onPressed,
  });

  final JamReaction reaction;
  final int count;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  State<_ReactionButton> createState() => _ReactionButtonState();
}

class _ReactionButtonState extends State<_ReactionButton>
    with SingleTickerProviderStateMixin {
  late final _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  late final _scale = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: .92), weight: 35),
    TweenSequenceItem(
      tween: Tween(
        begin: .92,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 65,
    ),
  ]).animate(_bounce);

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.count;
    final countLabel = switch (count) {
      0 => 'no reactions',
      1 => '1 reaction',
      _ => '$count reactions',
    };
    final onPressed = widget.onPressed;
    return Semantics(
      label: '${widget.reaction.label}, $countLabel',
      selected: widget.selected,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onPressed == null
            ? null
            : () {
                unawaited(HapticFeedback.selectionClick());
                if (!MediaQuery.disableAnimationsOf(context)) {
                  _bounce.forward(from: 0);
                }
                onPressed();
              },
        child: ScaleTransition(
          scale: _scale,
          child: ExcludeSemantics(
            child: Opacity(
              opacity: onPressed == null ? .55 : 1,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 31),
                padding: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: widget.selected
                      ? _accent.withValues(alpha: .17)
                      : const Color(0x12FFF1F4),
                  border: Border.all(
                    color: widget.selected
                        ? _accent.withValues(alpha: .8)
                        : const Color(0x20FFF1F4),
                    width: widget.selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.reaction.emoji,
                      style: const TextStyle(fontSize: 18, height: 1.15),
                    ),
                    if (count > 0) ...[
                      const SizedBox(width: 3),
                      Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 12,
                          color: _foreground,
                          fontWeight: widget.selected
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReactionFlash extends StatefulWidget {
  const _ReactionFlash({required this.reactions, this.memberId});

  final JamReactions reactions;
  final String? memberId;

  @override
  State<_ReactionFlash> createState() => _ReactionFlashState();
}

class _ReactionFlashState extends State<_ReactionFlash> {
  StreamSubscription<JamReactionChange?>? _subscription;
  Timer? _dismiss;
  JamReactionChange? _change;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(_ReactionFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reactions != widget.reactions ||
        oldWidget.memberId != widget.memberId) {
      _dismiss?.cancel();
      unawaited(_subscription?.cancel());
      _visible = false;
      _change = null;
      _subscribe();
    }
  }

  void _subscribe() {
    _subscription = widget.reactions.changes.listen((change) {
      if (change == null) {
        _dismiss?.cancel();
        if (_change != null) {
          setState(() {
            _change = null;
            _visible = false;
          });
        }
        return;
      }
      if (widget.memberId != null && widget.memberId != change.memberId) {
        return;
      }
      if (change.reaction == null) {
        if (_change?.memberId == change.memberId) _hide();
        return;
      }
      _dismiss?.cancel();
      setState(() {
        _change = change;
        _visible = true;
      });
      _dismiss = Timer(const Duration(seconds: 3), _hide);
    });
  }

  void _hide() {
    _dismiss?.cancel();
    if (_visible) setState(() => _visible = false);
  }

  @override
  void dispose() {
    _dismiss?.cancel();
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);
    final change = _change;
    final emoji = change?.reaction?.emoji;
    final badge = widget.memberId != null;
    return IgnorePointer(
      child: ExcludeSemantics(
        excluding: badge || !_visible,
        child: AnimatedOpacity(
          key: ValueKey(
            badge
                ? 'jam-reaction-badge-${widget.memberId}'
                : 'jam-reaction-feedback',
          ),
          duration: duration,
          opacity: _visible ? 1 : 0,
          child: badge
              ? AnimatedScale(
                  duration: duration,
                  scale: _visible || duration == Duration.zero ? 1 : .78,
                  child: Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: emoji == null ? null : const Color(0xFF302429),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      emoji ?? ' ',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 12, height: 1),
                    ),
                  ),
                )
              : Text(
                  emoji == null ? ' ' : '${change!.displayName} reacted $emoji',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _secondary,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
        ),
      ),
    );
  }
}
