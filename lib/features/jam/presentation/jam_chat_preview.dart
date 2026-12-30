part of 'jam_sheet.dart';

class JamChatPreview extends ConsumerStatefulWidget {
  const JamChatPreview({super.key, required this.jam});

  final JamController jam;

  @override
  ConsumerState<JamChatPreview> createState() => _JamChatPreviewState();
}

class _JamChatPreviewState extends ConsumerState<JamChatPreview> {
  Timer? _tipTimer;
  bool _showTip = false;

  @override
  void dispose() {
    _tipTimer?.cancel();
    super.dispose();
  }

  Future<void> _dismiss(JamChatMessage message) async {
    final chat = widget.jam.chat;
    chat.dismissPreview(message);
    try {
      final showTip = await ref
          .read(settingsRepositoryProvider)
          .claimJamChatPreviewTip();
      if (!mounted || !chat.active || !showTip) return;
      setState(() => _showTip = true);
      _tipTimer = Timer(const Duration(seconds: 6), () {
        setState(() => _showTip = false);
      });
    } catch (error, stack) {
      AppLogger.warning(
        LogCategory.ui,
        'Could not save Jam preview tip',
        error,
        stack,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(jamChatPreviewEnabledProvider).value != true) {
      return const SizedBox.shrink();
    }
    final chat = widget.jam.chat;
    return ListenableBuilder(
      listenable: chat,
      builder: (context, _) {
        final message = chat.preview;
        return Padding(
          padding: AppSpacing.horizontalLg,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (message != null)
                Dismissible(
                  key: ObjectKey(message),
                  direction: DismissDirection.horizontal,
                  resizeDuration: null,
                  onDismissed: (_) => unawaited(_dismiss(message)),
                  child: _ChatPreviewPill(
                    jam: widget.jam,
                    message: message,
                    onOpen: () => unawaited(showJamChat(context, widget.jam)),
                    onDismiss: () => unawaited(_dismiss(message)),
                  ),
                ),
              if (_showTip && chat.active)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Semantics(
                    liveRegion: true,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xF0362D32),
                        borderRadius: AppRadii.smallRadius,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Text(
                          'You can turn off chat previews in Settings → Jam.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: _foreground),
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
  }
}

class _ChatPreviewPill extends StatelessWidget {
  const _ChatPreviewPill({
    required this.jam,
    required this.message,
    required this.onOpen,
    required this.onDismiss,
  });

  final JamController jam;
  final JamChatMessage message;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final body = message.previewBody.replaceAll('\n', ' ');
    final textStyle = _bodyStyle.copyWith(fontSize: 13);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x24000000),
        border: Border.all(color: const Color(0x4DFFFFFF)),
        borderRadius: BorderRadius.circular(AppRadii.circular),
      ),
      child: Row(
        children: [
          Expanded(
            child: CupertinoButton(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 0, 6),
              onPressed: onOpen,
              child: Semantics(
                label: 'Open room chat. ${message.senderName} says $body',
                excludeSemantics: true,
                child: Row(
                  children: [
                    DefaultTextStyle(
                      style: _bodyStyle,
                      child: JamMemberAvatar(
                        jam: jam,
                        memberId: message.senderId,
                        name: message.senderName,
                        color: const Color(0xFF80696D),
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) => Row(
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * .4,
                              ),
                              child: Text(
                                message.senderName,
                                style: textStyle.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                body,
                                style: textStyle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      CupertinoIcons.chevron_forward,
                      color: _foreground,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(44),
            onPressed: onDismiss,
            child: const Icon(
              CupertinoIcons.xmark,
              color: _secondary,
              size: 14,
              semanticLabel: 'Dismiss chat preview',
            ),
          ),
        ],
      ),
    );
  }
}
