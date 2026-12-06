part of 'jam_sheet.dart';

Future<void> _showRoomChat(BuildContext context, JamController jam) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: CupertinoLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: const Color(0x70000000),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 250),
    transitionBuilder: (context, animation, secondaryAnimation, child) =>
        SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
    pageBuilder: (context, animation, secondaryAnimation) =>
        _RoomChatSheet(jam: jam),
  );
}

class _ChatDot extends StatelessWidget {
  const _ChatDot();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: _accent, shape: BoxShape.circle),
    child: SizedBox.square(dimension: 8),
  );
}

class _RoomChatSheet extends StatefulWidget {
  const _RoomChatSheet({required this.jam});

  final JamController jam;

  @override
  State<_RoomChatSheet> createState() => _RoomChatSheetState();
}

class _RoomChatSheetState extends State<_RoomChatSheet>
    with WidgetsBindingObserver {
  static const _center = ValueKey('jam-chat-history-center');
  final _scroll = ScrollController(keepScrollOffset: false);
  late final _draft = TextEditingController(text: chat.draft);
  late final _updates = Listenable.merge([widget.jam, chat]);
  late int _anchorCount;
  late int _lastCount;
  JamChatPending? _lastPending;
  int _scrollKey = 0;
  double _drag = 0;
  bool _nearLatest = true;
  bool _jumpScheduled = false;
  bool _readScheduled = false;

  JamChat get chat => widget.jam.chat;

  @override
  void initState() {
    super.initState();
    _anchorCount = _lastCount = chat.messageCount;
    _lastPending = chat.pending;
    WidgetsBinding.instance.addObserver(this);
    chat.addListener(_chatChanged);
    _scroll.addListener(_scrollChanged);
    _readAfterLayout(jump: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    chat.removeListener(_chatChanged);
    _scroll.dispose();
    _draft.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _readAfterLayout();
  }

  void _chatChanged() {
    if (!chat.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop();
        }
      });
      return;
    }
    final newRows =
        _lastCount != chat.messageCount || _lastPending != chat.pending;
    _lastCount = chat.messageCount;
    _lastPending = chat.pending;
    if (newRows && _nearLatest) {
      _jump();
    } else {
      _readAfterLayout();
    }
  }

  bool get _atBottom {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) {
      return true;
    }
    return _scroll.position.maxScrollExtent - _scroll.offset <= 36;
  }

  void _scrollChanged() {
    final near = _atBottom;
    if (near != _nearLatest) setState(() => _nearLatest = near);
    if (near && !_jumpScheduled) _readAfterLayout();
  }

  void _readAfterLayout({bool jump = false}) {
    if (jump) _jumpScheduled = true;
    if (_readScheduled) return;
    _readScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final follow = _jumpScheduled;
      _readScheduled = _jumpScheduled = false;
      if (!mounted) return;
      if (follow &&
          chat.pending != null &&
          _scroll.hasClients &&
          _scroll.position.hasContentDimensions) {
        final target = _scroll.position.maxScrollExtent;
        if (target != _scroll.offset) _scroll.jumpTo(target);
      }
      if (_atBottom &&
          ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        chat.markRead();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _jump() {
    setState(() {
      _anchorCount = chat.messageCount;
      _scrollKey++;
      _nearLatest = true;
    });
    _readAfterLayout(jump: true);
  }

  void _send() {
    if (chat.submit()) {
      _draft.clear();
      if (!_nearLatest) _jump();
    }
  }

  Widget _header(int count) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onVerticalDragStart: (_) => _drag = 0,
    onVerticalDragUpdate: (details) => _drag += details.delta.dy,
    onVerticalDragEnd: (details) {
      if (_drag > 48 || (details.primaryVelocity ?? 0) > 500) {
        Navigator.of(context).pop();
      }
    },
    child: Column(
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 8, bottom: 3),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xBBA69899),
              borderRadius: BorderRadius.all(Radius.circular(5)),
            ),
            child: SizedBox(width: 34, height: 5),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: const Text(
                      'Room chat',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '$count ${count == 1 ? 'participant' : 'participants'}',
                    style: const TextStyle(fontSize: 14, color: _secondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x26E0C7CF),
              ),
              child: _JamIconButton(
                label: 'Close chat',
                icon: CupertinoIcons.xmark,
                size: 17,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _status(String label) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, color: _secondary),
      ),
    ),
  );

  Widget _message(int index) {
    final message = chat.messageAt(index);
    final previous = index == 0 ? null : chat.messageAt(index - 1);
    final showTime =
        previous == null ||
        message.acceptedAt.difference(previous.acceptedAt).inMinutes >= 5;
    final groupStart = showTime || previous.senderId != message.senderId;
    final own = chat.isOwn(message);
    final time = showTime ? _localTime(message.acceptedAt) : '';
    return Padding(
      padding: EdgeInsets.only(top: groupStart ? 9 : 3, bottom: 2),
      child: Column(
        crossAxisAlignment: own
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (groupStart)
            Padding(
              padding: EdgeInsets.only(left: own ? 0 : 34, bottom: 3),
              child: Text(
                [
                  own ? 'You' : message.senderName,
                  if (showTime) time,
                ].join(' · '),
                style: const TextStyle(fontSize: 12, color: _secondary),
              ),
            ),
          Row(
            mainAxisAlignment: own
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!own)
                if (groupStart)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _Avatar(
                      name: message.senderName,
                      size: 28,
                      color: const Color(0xFF755466),
                    ),
                  )
                else
                  const SizedBox(width: 34),
              Flexible(child: _bubble(message.body, own: own)),
              if (!own) const SizedBox(width: 15),
            ],
          ),
        ],
      ),
    );
  }

  String _localTime(DateTime time) {
    final strings = CupertinoLocalizations.of(context);
    final twentyFour = MediaQuery.alwaysUse24HourFormatOf(context);
    final hour = strings.datePickerHour(
      twentyFour ? time.hour : (time.hour + 11) % 12 + 1,
    );
    final minute = strings.datePickerMinute(time.minute);
    if (twentyFour) return '$hour:$minute';
    final period = time.hour < 12
        ? strings.anteMeridiemAbbreviation
        : strings.postMeridiemAbbreviation;
    return '$hour:$minute $period';
  }

  Widget _bubble(String text, {required bool own}) => DecoratedBox(
    decoration: BoxDecoration(
      color: own ? const Color(0xFF832649) : const Color(0xFF40373B),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Text(text),
    ),
  );

  Widget _pendingMessage(JamChatPending pending) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Opacity(opacity: .72, child: _bubble(pending.body, own: true)),
        if (chat.feedback case final message?) _status(message),
        if (!pending.sending)
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              if (chat.showRetry)
                CupertinoButton(
                  onPressed: chat.canRetry ? chat.retry : null,
                  child: const Text('Retry send'),
                ),
              CupertinoButton(
                onPressed: chat.dismiss,
                child: const Text('Dismiss'),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _history() {
    final empty = chat.messageCount == 0 && chat.pending == null;
    return Stack(
      alignment: Alignment.center,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (notification) {
            if (_nearLatest && chat.pending != null) {
              _readAfterLayout(jump: true);
            }
            return false;
          },
          child: CustomScrollView(
            key: ValueKey(_scrollKey),
            controller: _scroll,
            center: _center,
            anchor: 1,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              // Messages above the anchor grow upward. New arrivals below it
              // preserve the reader's position until they return to the end.
              SliverList.builder(
                itemCount: _anchorCount,
                itemBuilder: (context, index) =>
                    _message(_anchorCount - index - 1),
              ),
              SliverList.builder(
                key: _center,
                itemCount: chat.messageCount - _anchorCount,
                itemBuilder: (context, index) => _message(_anchorCount + index),
              ),
              if (chat.pending case final pending?)
                SliverToBoxAdapter(child: _pendingMessage(pending)),
            ],
          ),
        ),
        if (empty && chat.state == JamChatState.ready)
          IgnorePointer(child: _status('No messages yet')),
        if (chat.unread && !_nearLatest)
          Align(
            alignment: Alignment.bottomCenter,
            child: CupertinoButton(
              color: const Color(0xFF472C38),
              borderRadius: BorderRadius.circular(22),
              minimumSize: const Size(44, 44),
              onPressed: _jump,
              child: const Text('New messages'),
            ),
          ),
      ],
    );
  }

  Widget _content(double height) {
    final room = widget.jam.snapshot;
    final current = room?.current;
    final status = switch (chat.state) {
      JamChatState.loading => 'Loading chat…',
      JamChatState.reconnecting => 'Reconnecting…',
      JamChatState.unavailable => 'Chat unavailable',
      JamChatState.ready =>
        chat.expiredGap ? 'Some earlier messages expired' : null,
    };
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(room?.members.length ?? 0),
          const SizedBox(height: 5),
          if (current == null)
            const Text(
              'Nothing playing',
              style: TextStyle(color: _secondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          else
            _JamTrackDetails(entry: current, current: true, compact: true),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 4),
            child: ColoredBox(color: _queueDivider, child: SizedBox(height: 1)),
          ),
          Expanded(child: _history()),
          if (status != null || (chat.pending == null && chat.feedback != null))
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(24.0, height * .18),
              ),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (status != null) _status(status),
                    if (chat.canResync)
                      CupertinoButton(
                        onPressed: chat.reconnect,
                        child: const Text('Retry chat'),
                      ),
                    if (chat.feedback case final feedback?
                        when chat.pending == null)
                      _status(feedback),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(44.0, height * .34),
                  ),
                  child: CupertinoTextField(
                    controller: _draft,
                    enableIMEPersonalizedLearning: false,
                    placeholder: 'Message the room…',
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    minLines: 1,
                    maxLines: 4,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    style: _bodyStyle,
                    decoration: BoxDecoration(
                      color: const Color(0x20FFFFFF),
                      border: Border.all(color: const Color(0x568C7A81)),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    onChanged: chat.setDraft,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _JamIconButton(
                label: 'Send',
                icon: CupertinoIcons.arrow_up,
                prominent: true,
                onPressed: chat.canSend ? _send : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return CupertinoTheme(
      data: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: _accent,
        textTheme: CupertinoTextThemeData(textStyle: _bodyStyle),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: LayoutBuilder(
            builder: (context, bounds) {
              final height = math.min(
                media.size.height * .70,
                math.max(0.0, bounds.maxHeight - media.padding.top),
              );
              return SizedBox(
                height: height,
                width: math.min(560, bounds.maxWidth),
                child: _JamSurface(
                  child: ListenableBuilder(
                    listenable: _updates,
                    builder: (context, _) => chat.active
                        ? _content(height)
                        : const SizedBox.shrink(),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
