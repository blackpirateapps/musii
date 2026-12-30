part of 'jam_sheet.dart';

Future<void> showJamChat(
  BuildContext context,
  JamController jam, {
  String? activeRoomId,
}) async {
  final roomId = activeRoomId ?? jam.activeRoomId;
  if (roomId == null || jam.activeRoomId != roomId) return;
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  final photoLight = CupertinoTheme.brightnessOf(context) == Brightness.light;
  final photoAccent = CupertinoDynamicColor.resolve(
    CupertinoTheme.of(context).primaryColor,
    context,
  );
  await showGeneralDialog<void>(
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
    pageBuilder: (context, animation, secondaryAnimation) => _RoomChatSheet(
      jam: jam,
      activeRoomId: roomId,
      photoAccent: photoAccent,
      photoLight: photoLight,
    ),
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

class _RoomChatSheet extends ConsumerStatefulWidget {
  const _RoomChatSheet({
    required this.jam,
    required this.activeRoomId,
    required this.photoAccent,
    required this.photoLight,
  });

  final JamController jam;
  final String activeRoomId;
  final Color photoAccent;
  final bool photoLight;

  @override
  ConsumerState<_RoomChatSheet> createState() => _RoomChatSheetState();
}

class _RoomChatSheetState extends ConsumerState<_RoomChatSheet>
    with WidgetsBindingObserver {
  static const _center = ValueKey('jam-chat-history-center');
  final _scroll = ScrollController(keepScrollOffset: false);
  final _composerFocus = FocusNode();
  final _attachmentAnchor = GlobalKey();
  bool _selectingAttachment = false;
  bool _playingSharedSong = false;
  String? _actionNotice;
  CupertinoModalPopupRoute<void>? _songPicker;
  late final _draft = TextEditingController(text: chat.draft);
  late final _updates = Listenable.merge([widget.jam, chat]);
  late int _anchorOrder;
  int get _anchorCount => chat.countThrough(_anchorOrder);
  late int _lastCount;
  JamChatPending? _lastPending;
  int _scrollKey = 0;
  double _drag = 0;
  bool _nearLatest = true;
  bool _jumpScheduled = false;
  bool _readScheduled = false;

  JamChat get chat => widget.jam.chat;
  bool get _inRoom =>
      chat.active && widget.jam.activeRoomId == widget.activeRoomId;

  @override
  void initState() {
    super.initState();
    _anchorOrder = chat.lastOrder;
    _lastCount = chat.messageCount;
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
    if (_inRoom) chat.stopTyping();
    _scroll.dispose();
    _composerFocus.dispose();
    _draft.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _readAfterLayout();
    } else if (_inRoom) {
      chat.stopTyping();
    }
  }

  void _chatChanged() {
    if (!_inRoom) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_songPicker case final picker? when picker.isActive) {
          picker.navigator?.removeRoute(picker);
        }
        final route = ModalRoute.of(context);
        if (route?.isCurrent == true) {
          Navigator.of(context).pop();
        } else if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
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
      if (!mounted || !_inRoom) return;
      if (follow &&
          (chat.pending != null || widget.jam.photos.pending != null) &&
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
      _anchorOrder = chat.lastOrder;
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

  bool get _canShareMoment =>
      chat.canShareMoment && widget.jam.currentMomentTrack != null;

  Future<void> _attach() async {
    final media = widget.jam.photos;
    final owner = media.access;
    final photos = media.canAttach && owner != null;
    final songs = chat.canShareSong;
    final moments = _canShareMoment;
    if (_selectingAttachment || (!photos && !songs && !moments)) return;
    setState(() {
      _selectingAttachment = true;
      _actionNotice = null;
    });
    try {
      final camera = photos && await jamCameraAvailable();
      if (!mounted || !_inRoom) return;
      final source = await _attachmentMenu(
        context,
        _attachmentAnchor,
        photos: photos,
        camera: camera,
        songs: songs,
        moments: moments,
        light: widget.photoLight,
      );
      if (source == null || !mounted || !_inRoom) return;
      if (source == _ChatAttachment.song) {
        await _shareSong();
      } else if (source == _ChatAttachment.moment) {
        await showJamMomentComposer(context, widget.jam, reply: chat.quote);
      } else if (owner != null && media.access == owner && media.canAttach) {
        await _attachPhoto(source, owner);
      }
    } finally {
      if (mounted) setState(() => _selectingAttachment = false);
    }
  }

  Future<void> _attachPhoto(
    _ChatAttachment source,
    JamMediaAccess owner,
  ) async {
    final media = widget.jam.photos;
    final quote = chat.quote;
    try {
      setState(() => _actionNotice = 'Preparing photo…');
      final photo = await pickJamPhoto(
        camera: source == _ChatAttachment.camera,
      );
      if (!mounted || !_inRoom || media.access != owner) return;
      setState(() => _actionNotice = null);
      if (photo == null) return;
      await _showPhotoPreview(
        context: context,
        chat: chat,
        media: media,
        owner: owner,
        photo: photo,
        quote: quote,
        accent: widget.photoAccent,
        light: widget.photoLight,
      );
      if (mounted && _inRoom && media.pending != null) _jump();
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _actionNotice = error.message ?? 'Could not open this photo.',
        );
      }
    } on Exception {
      if (mounted) setState(() => _actionNotice = 'Could not open this photo.');
    }
  }

  Future<void> _shareSong() async {
    if (!chat.canShareSong) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    late final CupertinoModalPopupRoute<void> route;
    route = CupertinoModalPopupRoute<void>(
      semanticsDismissible: true,
      builder: (_) => ListenableBuilder(
        listenable: _updates,
        builder: (_, _) => _JamSongPicker(
          sharing: true,
          online: _inRoom && chat.canShareSong,
          pick: (track) async {
            final song = await widget.jam.prepareChatSong(track);
            if (!mounted || !_inRoom || !route.isCurrent) return 'ROOM_ENDED';
            if (song == null) return 'INVALID_TRACK';
            if (!chat.submitSong(song)) return 'RECONNECTING';
            navigator.pop();
            _jump();
            return null;
          },
        ),
      ),
    );
    _songPicker = route;
    await navigator.push(route);
    _songPicker = null;
  }

  Future<void> _playSharedSong(Track song, {required bool next}) async {
    if (!_inRoom || _playingSharedSong) return;
    setState(() {
      _playingSharedSong = true;
      _actionNotice = null;
    });
    final error = await widget.jam.playChatSong(song, next: next);
    if (!mounted) return;
    setState(() {
      _playingSharedSong = false;
      if (error != null) _actionNotice = jamStatusMessage(error);
    });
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
    final entry = chat.messageAt(index);
    if (entry is JamChatActivity) return _activity(entry);
    final message = entry as JamChatMessage;
    final previous = index == 0 ? null : chat.messageAt(index - 1);
    final showTime =
        previous == null ||
        message.acceptedAt.difference(previous.acceptedAt).inMinutes >= 5;
    final groupStart =
        showTime ||
        previous is! JamChatMessage ||
        previous.senderId != message.senderId;
    final own = chat.isOwn(message);
    final time = showTime ? _localTime(message.acceptedAt) : '';
    final row = Padding(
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
                    child: JamMemberAvatar(
                      jam: widget.jam,
                      memberId: message.senderId,
                      name: message.senderName,
                      size: 28,
                      color: const Color(0xFF755466),
                    ),
                  )
                else
                  const SizedBox(width: 34),
              Flexible(
                child: switch ((message.song, message.image, message.moment)) {
                  (_, _, final moment?) => _momentCard(
                    moment,
                    message.body,
                    own: own,
                    quote: message.quote,
                    onOpen: () {
                      if (_inRoom) {
                        unawaited(
                          showJamMomentActions(context, widget.jam, message),
                        );
                      }
                    },
                  ),
                  (final song?, _, _) => _songCard(
                    song,
                    message.body,
                    quote: message.quote,
                  ),
                  (_, final image?, _) => _photoBubble(
                    caption: message.body,
                    own: own,
                    quote: message.quote,
                    thumb: _ChatPhotoThumb(
                      key: ValueKey(image.id),
                      jam: widget.jam,
                      message: message,
                    ),
                    detail: _PhotoCountdown(
                      media: widget.jam.photos,
                      expiry: image.expiresAt,
                    ),
                  ),
                  _ => _bubble(message.body, own: own, quote: message.quote),
                },
              ),
              if (!own) const SizedBox(width: 15),
            ],
          ),
        ],
      ),
    );
    if (!chat.canQuote) {
      return KeyedSubtree(key: ValueKey(message.sequence), child: row);
    }
    return _SwipeToQuote(
      key: ValueKey(message.sequence),
      onQuote: () {
        chat.quoteMessage(message);
        _composerFocus.requestFocus();
      },
      child: row,
    );
  }

  Widget _activity(JamChatActivity activity) {
    final icon = switch (activity.kind) {
      'presence' => CupertinoIcons.person_2,
      'sleepTimer' => CupertinoIcons.moon,
      'settings' => CupertinoIcons.gear,
      'songTurn' => CupertinoIcons.arrow_right_arrow_left,
      'track' => CupertinoIcons.music_note,
      'queue' => CupertinoIcons.music_note_list,
      _ => CupertinoIcons.info_circle,
    };
    return Padding(
      key: ValueKey('activity-${activity.sequence}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 13, color: _secondary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              activity.body,
              style: const TextStyle(fontSize: 13, color: _secondary),
            ),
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

  Widget _bubble(String text, {required bool own, JamChatQuote? quote}) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: own ? const Color(0xFF832649) : const Color(0xFF40373B),
          borderRadius: BorderRadius.circular(17),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (quote != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _QuotePreview(quote: quote, media: widget.jam.photos),
                ),
              Text(text),
            ],
          ),
        ),
      );

  Widget _pendingMessage(JamChatPending pending) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Opacity(
          opacity: .72,
          child: switch ((pending.song, pending.moment)) {
            (_, final moment?) => _momentCard(
              moment,
              pending.body,
              own: true,
              quote: pending.quote,
            ),
            (final song?, _) => _songCard(
              JamEntry.trackFromPayload(song),
              pending.body,
              quote: pending.quote,
              confirmed: false,
            ),
            _ => _bubble(pending.body, own: true, quote: pending.quote),
          },
        ),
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
              if (chat.canSendWithoutQuote)
                CupertinoButton(
                  onPressed: chat.sendWithoutQuote,
                  child: const Text('Send without quote'),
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

  Widget _momentCard(
    JamMoment moment,
    String caption, {
    required bool own,
    JamChatQuote? quote,
    VoidCallback? onOpen,
  }) => GestureDetector(
    onTap: onOpen,
    excludeFromSemantics: true,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      decoration: BoxDecoration(
        color: own
            ? CupertinoTheme.of(context).primaryColor.withValues(alpha: .28)
            : const Color(0xFF40373B),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (quote != null) ...[
            _QuotePreview(quote: quote, media: widget.jam.photos),
            const SizedBox(height: 6),
          ],
          JamMomentTrackHeader(
            moment.track,
            detail:
                moment.startMs != null && moment.lyrics?.synchronized == true
                ? '${moment.label} · Lyrics'
                : moment.label,
          ),
          if (moment.lyrics case final lyrics?) JamMomentExcerpt(lyrics),
          if (caption.isNotEmpty) Text(caption, style: _bodyStyle),
          if (onOpen != null)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 8),
              onPressed: onOpen,
              child: const Row(
                children: [
                  Expanded(child: Text('Open Moment')),
                  Icon(CupertinoIcons.chevron_forward, size: 14),
                ],
              ),
            ),
        ],
      ),
    ),
  );

  Widget _songCard(
    Track song,
    String caption, {
    JamChatQuote? quote,
    bool confirmed = true,
  }) {
    final jam = widget.jam;
    final enabled =
        confirmed && _inRoom && jam.controlsPlayback && !_playingSharedSong;
    return _ChatSongCard(
      song: song,
      caption: caption,
      quote: quote == null
          ? null
          : _QuotePreview(quote: quote, media: jam.photos),
      onMenu: confirmed
          ? () => showTrackActionSheet(context: context, track: song, ref: ref)
          : null,
      onPlayNext: enabled && jam.snapshot?.supportsEnqueueNext == true
          ? () => _playSharedSong(song, next: true)
          : null,
      onPlayNow: enabled ? () => _playSharedSong(song, next: false) : null,
    );
  }

  Widget _photoBubble({
    required String caption,
    required bool own,
    required Widget thumb,
    required Widget detail,
    JamChatQuote? quote,
  }) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: math.min(238, MediaQuery.sizeOf(context).width * .62),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: own
            ? Color.alphaBlend(
                widget.photoAccent.withValues(alpha: .45),
                const Color(0xFF30232A),
              )
            : const Color(0xFF40373B),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (quote != null)
              _QuotePreview(quote: quote, media: widget.jam.photos),
            thumb,
            if (caption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 5, 6, 0),
                child: Text(caption, softWrap: true),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 5, 6, 3),
              child: detail,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _pendingPhoto() {
    final media = widget.jam.photos;
    return ListenableBuilder(
      listenable: media,
      builder: (context, _) {
        final pending = media.pending;
        if (pending == null) return const SizedBox.shrink();
        final photo = pending.photo;
        final phase = pending.phase;
        return Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _photoBubble(
              caption: pending.caption,
              own: true,
              thumb: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: AspectRatio(
                  aspectRatio: math.max(.75, photo.width / photo.height),
                  child: _PhotoPixels(
                    bytes: photo.bytes,
                    width: photo.width,
                    height: photo.height,
                  ),
                ),
              ),
              detail: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      pending.feedback,
                      style: const TextStyle(color: _secondary, fontSize: 13),
                    ),
                  ),
                  if (phase == JamPhotoPhase.uploading) ...[
                    const SizedBox(height: 5),
                    Semantics(
                      label: 'Upload progress',
                      value: pending.progress == null
                          ? null
                          : '${(pending.progress! * 100).round()}%',
                      child: LinearProgressIndicator(
                        value: pending.progress,
                        minHeight: 3,
                        color: _foreground,
                        backgroundColor: const Color(0x30FFFFFF),
                      ),
                    ),
                    CupertinoButton(
                      onPressed: media.discard,
                      child: const Text('Cancel upload'),
                    ),
                  ],
                  if (phase == JamPhotoPhase.failed ||
                      (phase == JamPhotoPhase.confirming && media.ready))
                    Wrap(
                      children: [
                        CupertinoButton(
                          onPressed: media.ready ? media.retry : null,
                          child: const Text('Retry upload'),
                        ),
                        if (pending.error == 'CHAT_QUOTE_UNAVAILABLE')
                          CupertinoButton(
                            onPressed: media.ready
                                ? () => media.retry(withoutQuote: true)
                                : null,
                            child: const Text('Send without quote'),
                          ),
                        CupertinoButton(
                          onPressed: media.discard,
                          child: const Text('Discard photo'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _history() {
    final empty =
        chat.messageCount == 0 &&
        chat.pending == null &&
        widget.jam.photos.pending == null;
    return Stack(
      alignment: Alignment.center,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (notification) {
            if (_nearLatest &&
                (chat.pending != null || widget.jam.photos.pending != null)) {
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
              SliverToBoxAdapter(child: _pendingPhoto()),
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
          if (_nearLatest && room != null)
            ValueListenableBuilder(
              valueListenable: chat.typingMembers,
              builder: (context, ids, _) {
                final typers = room.members
                    .where(
                      (member) => member.connected && ids.contains(member.id),
                    )
                    .toList();
                return typers.isEmpty
                    ? const SizedBox.shrink()
                    : _ChatTypingIndicator(jam: widget.jam, typers: typers);
              },
            ),
          if (status != null ||
              _actionNotice != null ||
              (chat.pending == null && chat.feedback != null))
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(24.0, height * .18),
              ),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (status != null) _status(status),
                    if (_actionNotice case final notice?) _status(notice),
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
          if (chat.quote case final quote?)
            Row(
              children: [
                Expanded(
                  child: _QuotePreview(
                    quote: quote,
                    composing: true,
                    media: widget.jam.photos,
                  ),
                ),
                _JamIconButton(
                  label: 'Cancel quote',
                  icon: CupertinoIcons.xmark,
                  size: 16,
                  onPressed: chat.cancelQuote,
                ),
              ],
            ),
          Row(
            // Keep the text input mounted when the quote preview is added or removed.
            key: const ValueKey('jam-chat-composer'),
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ListenableBuilder(
                listenable: widget.jam.photos,
                builder: (context, _) =>
                    widget.jam.photos.supported ||
                        chat.supportsSongs ||
                        chat.supportsMoments
                    ? Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: KeyedSubtree(
                          key: _attachmentAnchor,
                          child: _PhotoCircle(
                            label: chat.supportsSongs || chat.supportsMoments
                                ? 'Add attachment'
                                : 'Attach photo',
                            icon: CupertinoIcons.add,
                            onPressed:
                                !_selectingAttachment &&
                                    (widget.jam.photos.canAttach ||
                                        chat.canShareSong ||
                                        _canShareMoment)
                                ? _attach
                                : null,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Expanded(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(44.0, height * .34),
                  ),
                  child: CupertinoTextField(
                    controller: _draft,
                    focusNode: _composerFocus,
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
                    onChanged: (value) => chat.setDraft(
                      value,
                      announceTyping:
                          ModalRoute.of(context)?.isCurrent == true &&
                          WidgetsBinding.instance.lifecycleState ==
                              AppLifecycleState.resumed,
                    ),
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
      key: const ValueKey('jam-room-chat'),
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
                  child: PopScope<void>(
                    onPopInvokedWithResult: (didPop, _) {
                      if (didPop && _inRoom) chat.stopTyping();
                    },
                    child: ListenableBuilder(
                      listenable: _updates,
                      builder: (context, _) =>
                          _inRoom ? _content(height) : const SizedBox.shrink(),
                    ),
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

class _ChatSongCard extends StatelessWidget {
  const _ChatSongCard({
    required this.song,
    required this.caption,
    required this.quote,
    required this.onMenu,
    required this.onPlayNext,
    required this.onPlayNow,
  });

  final Track song;
  final String caption;
  final Widget? quote;
  final VoidCallback? onMenu;
  final VoidCallback? onPlayNext;
  final VoidCallback? onPlayNow;

  Widget _button(
    String label,
    IconData icon,
    VoidCallback? action, {
    bool primary = false,
  }) => CupertinoButton(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    onPressed: action,
    minimumSize: const Size(0, 44),
    child: Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: primary && action != null ? const Color(0xFF832649) : null,
        border: Border.all(color: _queueDivider),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: Icon(
              icon,
              size: 16,
              color: action == null ? _secondary : _foreground,
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: action == null ? _secondary : _foreground,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 330),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onMenu,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF362A2E),
          border: Border.all(color: _queueDivider),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 9, 9, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ?quote,
              Row(
                children: [
                  ExcludeSemantics(
                    child: AlbumArtwork(
                      artworkUrl: song.artworkUrl,
                      title: song.title,
                      artist: song.artistName,
                      size: 64,
                      borderRadius: 8,
                      showPlaceholderWhileLoading: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _actionStyle,
                        ),
                        if (song.artistName case final artist?)
                          Text(
                            artist,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _secondary,
                              fontSize: 13,
                            ),
                          ),
                        if (caption.isNotEmpty) Text(caption),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: _button(
                      'Play Next',
                      CupertinoIcons.music_note_list,
                      onPlayNext,
                    ),
                  ),
                  Expanded(
                    child: _button(
                      'Play Now',
                      CupertinoIcons.play,
                      onPlayNow,
                      primary: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ChatTypingIndicator extends StatefulWidget {
  const _ChatTypingIndicator({required this.jam, required this.typers});

  final JamController jam;
  final List<JamMember> typers;

  @override
  State<_ChatTypingIndicator> createState() => _ChatTypingIndicatorState();
}

class _ChatTypingIndicatorState extends State<_ChatTypingIndicator>
    with SingleTickerProviderStateMixin {
  static const _bubble = Color(0xFF493A44);
  static const _avatarSize = 24.0;
  static const _avatarStep = 16.0;
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave.reset();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typers = widget.typers;
    final names = typers.map((member) => member.name).toList();
    final label = names.length == 1
        ? '${names.single} is typing'
        : '${names.take(names.length - 1).join(', ')} and ${names.last} are typing';
    return Semantics(
      key: const ValueKey('jam-chat-typing'),
      label: label,
      liveRegion: true,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 3, bottom: 3),
        child: Row(
          children: [
            SizedBox(
              width: _avatarSize + _avatarStep * (typers.length - 1),
              height: _avatarSize,
              child: Stack(
                children: [
                  for (final (index, member) in typers.indexed)
                    PositionedDirectional(
                      key: ValueKey(member.id),
                      start: index * _avatarStep,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          color: Color(0xFF33262F),
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(1),
                          child: JamMemberAvatar(
                            jam: widget.jam,
                            memberId: member.id,
                            name: member.name,
                            size: _avatarSize - 2,
                            color: const Color(0xFF755466),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                PositionedDirectional(
                  start: -3,
                  bottom: 2,
                  child: _circle(7, _bubble),
                ),
                PositionedDirectional(
                  start: -7,
                  bottom: 0,
                  child: _circle(4, _bubble),
                ),
                DecoratedBox(
                  decoration: const BoxDecoration(
                    color: _bubble,
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                  child: SizedBox(
                    width: 48,
                    height: 25,
                    child: AnimatedBuilder(
                      animation: _wave,
                      builder: (context, _) => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 4,
                        children: [
                          for (var index = 0; index < 3; index++) _dot(index),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(int index) {
    final phase = (_wave.value - index * .12) % 1;
    final lift = phase < .42 ? math.sin(math.pi * phase / .42) : 0.0;
    return Transform.translate(
      offset: Offset(0, -3 * lift),
      child: _circle(
        5,
        Color.lerp(const Color(0xFFA995A2), const Color(0xFFF3DAE7), lift)!,
      ),
    );
  }

  Widget _circle(double size, Color color) => DecoratedBox(
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: SizedBox.square(dimension: size),
  );
}

class _QuotePreview extends StatelessWidget {
  const _QuotePreview({
    required this.quote,
    this.composing = false,
    this.media,
  });

  final JamChatQuote quote;
  final bool composing;
  final JamMedia? media;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Color(0x29000000),
      border: Border(left: BorderSide(color: _accent, width: 3)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            composing ? 'Replying to ${quote.senderName}' : quote.senderName,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (quote.photoExpiresAt != null && media != null)
            ValueListenableBuilder(
              valueListenable: media!.clock,
              builder: (context, now, _) => _excerpt(quote.labelAt(now)),
            )
          else
            _excerpt(quote.body),
        ],
      ),
    ),
  );
  Widget _excerpt(String text) => Text(
    text,
    style: const TextStyle(fontSize: 13, color: _secondary),
    maxLines: composing ? 1 : 2,
    overflow: TextOverflow.ellipsis,
  );
}

class _SwipeToQuote extends StatefulWidget {
  const _SwipeToQuote({super.key, required this.onQuote, required this.child});

  final VoidCallback onQuote;
  final Widget child;

  @override
  State<_SwipeToQuote> createState() => _SwipeToQuoteState();
}

class _SwipeToQuoteState extends State<_SwipeToQuote> {
  static const _threshold = 48.0;
  double _offset = 0;

  void _reset() => setState(() => _offset = 0);

  @override
  Widget build(BuildContext context) => Semantics(
    customSemanticsActions: {
      const CustomSemanticsAction(label: 'Reply'): widget.onQuote,
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onLongPress: widget.onQuote,
      onHorizontalDragUpdate: (details) => setState(() {
        _offset = (_offset + details.delta.dx).clamp(0, 64);
      }),
      onHorizontalDragEnd: (_) {
        final quote = _offset >= _threshold;
        _reset();
        if (quote) {
          unawaited(HapticFeedback.selectionClick());
          widget.onQuote();
        }
      },
      onHorizontalDragCancel: _reset,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        alignment: Alignment.centerLeft,
        children: [
          if (_offset > 0)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Icon(
                CupertinoIcons.reply,
                color: _offset >= _threshold ? _accent : _secondary,
                size: 22,
              ),
            ),
          AnimatedContainer(
            duration: _offset == 0 && !MediaQuery.disableAnimationsOf(context)
                ? const Duration(milliseconds: 160)
                : Duration.zero,
            transform: Matrix4.translationValues(_offset, 0, 0),
            child: widget.child,
          ),
        ],
      ),
    ),
  );
}
