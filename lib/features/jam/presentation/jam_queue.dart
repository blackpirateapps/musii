part of 'jam_sheet.dart';

const _queueDivider = Color(0x32FFF1F4);

class _JamRoom extends StatefulWidget {
  const _JamRoom({
    super.key,
    required this.jam,
    required this.room,
    required this.editable,
    required this.incomingInvite,
    required this.onLeave,
    required this.onRemoveGuest,
  });

  final JamController jam;
  final JamSnapshot? room;
  final bool editable;
  final bool incomingInvite;
  final VoidCallback onLeave;
  final ValueChanged<JamMember> onRemoveGuest;

  @override
  State<_JamRoom> createState() => _JamRoomState();
}

class _JamRoomState extends State<_JamRoom>
    with WidgetsBindingObserver, _JamSongTurnFlow {
  final _listKey = GlobalKey<SliverReorderableListState>();
  final _scrollKey = GlobalKey();
  final _chatFocus = FocusNode(debugLabel: 'Jam Chat');
  List<JamEntry>? _dragOrder;
  int? _dragIndex;
  String? _swiped;
  String? _notice;
  Timer? _noticeTimer;
  bool _pending = false;
  bool _popupOpen = false;

  @override
  JamController get jam => widget.jam;
  List<JamEntry> get _queue => widget.room?.queue ?? const [];

  @override
  void didUpdateWidget(_JamRoom oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleTurnUi();
    if (!widget.editable || !_queue.any((entry) => entry.id == _swiped)) {
      _swiped = null;
    }
    final dragging = _dragIndex;
    if (dragging != null &&
        (!widget.editable ||
            !_queue.any((entry) => entry.id == _dragOrder![dragging].id))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cancelDrag();
      });
    }
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    _chatFocus.dispose();
    super.dispose();
  }

  Future<void> _openChat() async {
    await showJamChat(context, jam);
    if (mounted && jam.chat.active) _chatFocus.requestFocus();
  }

  @override
  void _showNotice(String? message, {bool brief = false}) {
    _noticeTimer?.cancel();
    setState(() => _notice = message);
    if (brief) {
      _noticeTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _notice = null);
      });
    }
  }

  void _setSwiped(String? id) {
    if (_swiped != id) setState(() => _swiped = id);
  }

  Future<String?> _runCommand(JamAction action, {JamJson? data}) async {
    if (_pending) return 'COMMAND_PENDING';
    _showNotice(null);
    setState(() {
      _pending = true;
      _swiped = null;
    });
    try {
      return await jam.roomCommand(action, data: data);
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _submit(JamAction action, {JamJson? data}) async {
    final error = await _runCommand(action, data: data);
    if (mounted && error != null) _showNotice(jamStatusMessage(error));
  }

  Future<String?> _submitFromMenu(JamAction action, JamJson data) async {
    final error = await _runCommand(action, data: data);
    return error == null ? null : jamStatusMessage(error);
  }

  void _startDrag(int index) {
    setState(() {
      _swiped = null;
      _dragIndex = index;
      _dragOrder = _queue;
    });
  }

  void _finishDrag() {
    if (_dragOrder == null) return;
    setState(() {
      _dragOrder = null;
      _dragIndex = null;
    });
  }

  void _cancelDrag() {
    _listKey.currentState?.cancelReorder();
    _finishDrag();
  }

  void _checkDrop(PointerUpEvent event) {
    final box = _scrollKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null ||
        !(Offset.zero & box.size).contains(box.globalToLocal(event.position))) {
      _cancelDrag();
    }
  }

  void _reorder(int from, int to) {
    final order = _dragOrder ?? _queue;
    _finishDrag();
    if (!widget.editable || _pending || from == to) return;
    final moved = order[from].id;
    final target = order[to].id;
    final latest = _queue.map((entry) => entry.id).toSet();
    if (!latest.contains(moved) || !latest.contains(target)) return;
    unawaited(
      _submit(
        JamAction.moveEntry,
        data: {
          'entryId': moved,
          'neighborId': target,
          'placement': from < to ? 'after' : 'before',
        },
      ),
    );
  }

  Future<void> _openActions({
    Widget? header,
    String? Function()? explanation,
    required List<_JamSheetAction> Function() actions,
  }) async {
    if (_popupOpen) return;
    _setSwiped(null);
    _popupOpen = true;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = CupertinoModalPopupRoute<void>(
      barrierColor: const Color(0x80000000),
      semanticsDismissible: true,
      builder: (_) => _JamActionsSheet(
        jam: jam,
        header: header,
        explanation: explanation,
        actions: actions,
      ),
    );
    try {
      await navigator.push(route);
      await route.completed;
    } finally {
      _popupOpen = false;
    }
  }

  Future<void> _showTrackActions(JamEntry entry) => _openActions(
    header: _JamTrackDetails(entry: entry),
    explanation: () {
      if (jam.connection != JamConnection.connected) {
        return 'Reconnecting to the Jam.';
      }
      if (!jam.host && !jam.guestControls) {
        return 'The host has turned off guest controls.';
      }
      if (jam.snapshot?.supportsQueueEdits != true) {
        return 'Queue editing is unavailable on this Jam service.';
      }
      if (jam.locallySuspended) {
        return 'Resume on this device to use Jam controls.';
      }
      if (jam.snapshot?.entry(entry.id) == null) {
        return 'This song has left the queue.';
      }
      return null;
    },
    actions: () {
      final room = jam.snapshot;
      final index = room?.queue.indexWhere((song) => song.id == entry.id) ?? -1;
      final editable =
          jam.controlsPlayback &&
          room?.supportsQueueEdits == true &&
          index >= 0;
      final data = {'entryId': entry.id};
      return [
        _JamSheetAction(
          'Play now',
          CupertinoIcons.play,
          editable ? () => _submitFromMenu(JamAction.playNow, data) : null,
        ),
        _JamSheetAction(
          'Play next',
          CupertinoIcons.text_badge_plus,
          editable && index > 0
              ? () => _submitFromMenu(JamAction.playNext, data)
              : null,
        ),
        _JamSheetAction(
          'Remove from queue',
          CupertinoIcons.trash,
          editable ? () => _submitFromMenu(JamAction.removeEntry, data) : null,
          destructive: true,
        ),
      ];
    },
  );

  Future<void> _showInvite() async {
    if (_popupOpen) return;
    _setSwiped(null);
    _popupOpen = true;
    final route = CupertinoModalPopupRoute<void>(
      barrierColor: const Color(0x80000000),
      semanticsDismissible: true,
      builder: (_) => _JamInviteSheet(jam: jam),
    );
    try {
      await Navigator.of(context, rootNavigator: true).push(route);
      await route.completed;
    } finally {
      _popupOpen = false;
    }
  }

  Widget _header(List<JamMember> members) {
    final canManage =
        jam.host && !jam.busy && jam.connection == JamConnection.connected;
    final status = switch (jam.connection) {
      JamConnection.connecting => 'Connecting',
      JamConnection.connected when members.length == jamMaxMembers =>
        'Room full',
      JamConnection.connected when jam.host && members.length == 1 =>
        'Waiting for a guest',
      JamConnection.connected => 'Connected',
      JamConnection.reconnecting => 'Reconnecting',
      JamConnection.offline => 'Offline',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(status, style: const TextStyle(color: _secondary)),
              ),
            ),
            _JamIconButton(
              label: 'Done',
              icon: CupertinoIcons.xmark,
              size: 16,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        if (widget.incomingInvite)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text('Leave this Jam before joining the new invite.'),
          ),
        if (members.isNotEmpty)
          _ParticipantsCard(
            jam: widget.jam,
            members: members,
            reactions: widget.room?.supportsReactions == true
                ? jam.reactions
                : null,
            isHost: jam.host,
            guestControls: jam.guestControls,
            onGuestControlsChanged: canManage ? jam.setGuestControls : null,
            onRemoveGuest: canManage ? widget.onRemoveGuest : null,
            turnHolder: widget.room?.songTurn?.memberId,
            songTurnAction: jam.host && widget.room?.supportsSongTurn == true
                ? CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    onPressed: canManage ? _openHostTurn : null,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.headphones, size: 18),
                        SizedBox(width: 5),
                        Text('Song Turn', style: TextStyle(fontSize: 14)),
                      ],
                    ),
                  )
                : null,
          ),
      ],
    );
  }

  Widget _queueHeader() {
    final room = widget.room;
    final canControl = jam.controlsPlayback && !_pending;
    final supportsModes = room?.supportsPlaybackModes == true;
    final canChangeModes =
        supportsModes && canControl && jam.canChangePlaybackModes;
    final shuffle = room?.shuffleMode ?? false;
    final repeat = room?.repeatMode ?? AudioRepeatMode.off;
    final playing = room?.playing == true;
    final current = room?.current;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.music_note_2,
                size: 20,
                color: _secondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Semantics(
                  header: true,
                  child: const Text(
                    'Queue',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          const _QueueHeading('Now playing'),
          if (current == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Text(
                'Nothing playing',
                style: TextStyle(color: _secondary),
              ),
            )
          else
            _JamQueueRow(
              key: ValueKey(current.id),
              entry: current,
              current: true,
              showMenu: _showTrackActions,
            ),
          Row(
            key: const ValueKey('jam-transport'),
            mainAxisAlignment: supportsModes
                ? MainAxisAlignment.spaceEvenly
                : MainAxisAlignment.center,
            children: [
              if (supportsModes)
                _JamIconButton(
                  label: shuffle ? 'Shuffle on' : 'Shuffle off',
                  icon: CupertinoIcons.shuffle,
                  selected: shuffle,
                  onPressed: canChangeModes
                      ? () => _submit(
                          JamAction.setShuffle,
                          data: {'enabled': !shuffle},
                        )
                      : null,
                ),
              _JamIconButton(
                label: 'Previous',
                icon: CupertinoIcons.backward_end_fill,
                onPressed: canControl && room?.canGoPrevious == true
                    ? () => _submit(JamAction.previous)
                    : null,
              ),
              if (!supportsModes) const SizedBox(width: AppSpacing.lg),
              _JamIconButton(
                label: playing ? 'Pause' : 'Play',
                icon: playing
                    ? CupertinoIcons.pause_fill
                    : CupertinoIcons.play_fill,
                prominent: true,
                onPressed:
                    canControl &&
                        (playing || room?.canPlay == true) &&
                        !jam.playbackPending(JamAction.play) &&
                        room?.changingPlayState != true
                    ? () => _submit(playing ? JamAction.pause : JamAction.play)
                    : null,
              ),
              if (!supportsModes) const SizedBox(width: AppSpacing.lg),
              _JamIconButton(
                label: 'Next',
                icon: CupertinoIcons.forward_end_fill,
                onPressed: canControl && room?.canAdvance == true
                    ? () => _submit(JamAction.next)
                    : null,
              ),
              if (supportsModes)
                _JamIconButton(
                  label: switch (repeat) {
                    AudioRepeatMode.off => 'Repeat off',
                    AudioRepeatMode.all => 'Repeat all',
                    AudioRepeatMode.one => 'Repeat one',
                  },
                  icon: repeat == AudioRepeatMode.one
                      ? CupertinoIcons.repeat_1
                      : CupertinoIcons.repeat,
                  selected: repeat != AudioRepeatMode.off,
                  onPressed: canChangeModes
                      ? () => _submit(
                          JamAction.setRepeat,
                          data: {'mode': repeat.next.value},
                        )
                      : null,
                ),
            ],
          ),
          if (room?.supportsReactions == true)
            _JamReactionBar(reactions: jam.reactions),
          if (jam.playerMessage case final message?) ...[
            Text(message),
            if (jam.canRetryLocalPlayback)
              CupertinoButton(
                onPressed: jam.retryLocalPlayback,
                child: const Text('Retry audio'),
              ),
          ],
          if (jam.guestDiagnostic case final diagnostic?) Text(diagnostic),
          if (jam.locallySuspended)
            CupertinoButton(
              onPressed: jam.resumeLocally,
              child: const Text('Resume on this device'),
            ),
          const SizedBox(height: AppSpacing.sm),
          const ColoredBox(color: _queueDivider, child: SizedBox(height: 1)),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const _QueueHeading('Up next'),
              if (widget.editable &&
                  room?.supportsClearUpNext == true &&
                  room!.queue.isNotEmpty)
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  onPressed: _pending
                      ? null
                      : () => _submit(JamAction.clearUpNext),
                  child: const Text('Clear Up Next'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _upcomingRow(JamEntry entry, int index, int length) {
    final grip = widget.editable
        ? Listener(
            onPointerUp: _checkDrop,
            onPointerCancel: (_) => _cancelDrag(),
            child: ReorderableDragStartListener(
              key: ValueKey('jam-grip-${entry.id}'),
              index: index,
              enabled: !_pending,
              child: const ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 44,
                  child: Icon(
                    CupertinoIcons.line_horizontal_3,
                    size: 21,
                    color: _secondary,
                  ),
                ),
              ),
            ),
          )
        : null;
    return _SwipeQueueRow(
      key: ValueKey(entry.id),
      open: _swiped == entry.id,
      enabled: widget.editable && _dragOrder == null && !_pending,
      onOpen: () => _setSwiped(entry.id),
      onClose: () {
        if (_swiped == entry.id) _setSwiped(null);
      },
      onRemove: () =>
          _submit(JamAction.removeEntry, data: {'entryId': entry.id}),
      child: _JamQueueRow(
        entry: entry,
        showMenu: _showTrackActions,
        grip: grip,
        divider: index + 1 < length,
      ),
    );
  }

  Widget _entries() {
    final order = _dragOrder ?? _queue;
    if (order.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Text('No songs up next', style: TextStyle(color: _secondary)),
        ),
      );
    }
    Widget row(BuildContext context, int index) =>
        _upcomingRow(order[index], index, order.length);
    int? findIndex(Key key) {
      final rowKey = key is GlobalObjectKey ? key.value : key;
      final index = order.indexWhere((entry) => ValueKey(entry.id) == rowKey);
      return index < 0 ? null : index;
    }

    if (!widget.editable && _dragOrder == null) {
      return SliverList.builder(
        itemCount: order.length,
        itemBuilder: row,
        findChildIndexCallback: findIndex,
      );
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SliverReorderableList(
      key: _listKey,
      itemCount: order.length,
      itemBuilder: row,
      findChildIndexCallback: findIndex,
      onReorderStart: _startDrag,
      onReorderEnd: (index) {
        final from = _dragIndex;
        if (from != null && (index == from || index == from + 1)) {
          _finishDrag();
        }
      },
      onReorderItem: _reorder,
      proxyDecorator: (child, index, animation) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF383133),
          borderRadius: AppRadii.smallRadius,
          border: Border.all(color: const Color(0x44FFF1F4)),
          boxShadow: [
            if (!reduceMotion)
              const BoxShadow(
                color: Color(0x80000000),
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
            const BoxShadow(
              color: _accent,
              blurRadius: 4,
              spreadRadius: -1,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, AppSpacing.xs),
      child: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              key: _scrollKey,
              slivers: [
                SliverToBoxAdapter(
                  child: _header(widget.room?.members ?? const []),
                ),
                if (widget.room?.sleepTimers.isNotEmpty == true)
                  SliverToBoxAdapter(child: JamSleepCountdowns(jam: jam)),
                if (widget.room?.songTurn != null)
                  SliverToBoxAdapter(child: _turnReminder()),
                SliverToBoxAdapter(child: _queueHeader()),
                _entries(),
                SliverToBoxAdapter(
                  child: Align(
                    child: CupertinoButton(
                      foregroundColor: _destructive,
                      onPressed: jam.busy ? null : widget.onLeave,
                      child: Text(
                        jam.host ? 'End Jam' : 'Leave Jam',
                        style: _actionStyle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if ((_notice ?? jam.message) case final message?)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Semantics(
                liveRegion: true,
                child: Text(message, style: const TextStyle(color: _secondary)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: _JamPill(
                    label: 'Invite',
                    icon: CupertinoIcons.person_badge_plus,
                    primary: true,
                    onPressed:
                        jam.busy ||
                            jam.connection != JamConnection.connected ||
                            (!jam.seatFree &&
                                jam.snapshot?.permanentInviteVersion == null)
                        ? null
                        : _showInvite,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ListenableBuilder(
                    listenable: jam.chat,
                    builder: (context, _) => _JamPill(
                      label: 'Chat',
                      icon: CupertinoIcons.chat_bubble,
                      focusNode: _chatFocus,
                      unread: jam.chat.unread,
                      onPressed: jam.chat.active ? _openChat : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueHeading extends StatelessWidget {
  const _QueueHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      label,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
  );
}

class _JamIconButton extends StatelessWidget {
  const _JamIconButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.focusNode,
    this.prominent = false,
    this.selected,
    this.size = 22,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool prominent;
  final bool? selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      selected: selected,
      child: CupertinoButton(
        onPressed: onPressed,
        focusNode: focusNode,
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(44),
        child: Container(
          width: 44,
          height: 44,
          decoration: prominent
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  color: onPressed == null
                      ? const Color(0x449A5067)
                      : const Color(0xFFD03265),
                )
              : null,
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: size,
            color: selected == true
                ? _accent
                : onPressed == null
                ? const Color(0xFF9A8F93)
                : _foreground,
          ),
        ),
      ),
    );
  }
}

class _JamTrackDetails extends StatelessWidget {
  const _JamTrackDetails({
    required this.entry,
    this.current = false,
    this.compact = false,
  });

  final JamEntry entry;
  final bool current;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final titleLines =
        !compact && MediaQuery.textScalerOf(context).scale(16) > 20 ? 2 : 1;
    return Row(
      children: [
        ExcludeSemantics(
          child: AlbumArtwork(
            artworkUrl: entry.thumbnailUrl,
            title: entry.title,
            artist: entry.artist,
            size: current ? 50 : 46,
            borderRadius: AppSpacing.xs,
            showPlaceholderWhileLoading: true,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TrackTitle(
                title: entry.title,
                trackId: 'youtube_${entry.videoId}',
                semanticsLabel: entry.title,
                maxLines: titleLines,
                cachedColor: _secondary,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                entry.artist ?? 'Unknown artist',
                maxLines: titleLines,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: _secondary),
              ),
              if (!compact)
                for (final credit in entry.credits)
                  Text(
                    credit,
                    style: const TextStyle(fontSize: 13, color: _secondary),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _JamQueueRow extends StatefulWidget {
  const _JamQueueRow({
    super.key,
    required this.entry,
    required this.showMenu,
    this.grip,
    this.current = false,
    this.divider = false,
  });

  final JamEntry entry;
  final Future<void> Function(JamEntry) showMenu;
  final Widget? grip;
  final bool current;
  final bool divider;

  @override
  State<_JamQueueRow> createState() => _JamQueueRowState();
}

class _JamQueueRowState extends State<_JamQueueRow> {
  final _menuFocus = FocusNode();

  @override
  void dispose() {
    _menuFocus.dispose();
    super.dispose();
  }

  Future<void> _showMenu() async {
    await widget.showMenu(widget.entry);
    if (mounted) _menuFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: widget.divider
            ? const Border(bottom: BorderSide(color: _queueDivider))
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: _JamTrackDetails(
                entry: widget.entry,
                current: widget.current,
              ),
            ),
            _JamIconButton(
              label: 'Actions for ${widget.entry.title}',
              icon: CupertinoIcons.ellipsis,
              size: 20,
              onPressed: _showMenu,
              focusNode: _menuFocus,
            ),
            ?widget.grip,
          ],
        ),
      ),
    );
  }
}

class _SwipeQueueRow extends StatefulWidget {
  const _SwipeQueueRow({
    super.key,
    required this.open,
    required this.enabled,
    required this.onOpen,
    required this.onClose,
    required this.onRemove,
    required this.child,
  });

  final bool open;
  final bool enabled;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final VoidCallback onRemove;
  final Widget child;

  @override
  State<_SwipeQueueRow> createState() => _SwipeQueueRowState();
}

class _SwipeQueueRowState extends State<_SwipeQueueRow> {
  double? _drag;

  @override
  void didUpdateWidget(_SwipeQueueRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _drag = null;
  }

  @override
  Widget build(BuildContext context) {
    final motion = !MediaQuery.disableAnimationsOf(context);
    return TapRegion(
      onTapOutside: widget.open ? (_) => widget.onClose() : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            MediaQuery.textScalerOf(context).scale(57) + 44,
            constraints.maxWidth * .55,
          );
          final target = widget.enabled
              ? _drag ?? (widget.open ? width : 0.0)
              : 0.0;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: widget.enabled
                ? (_) {
                    setState(() => _drag = widget.open ? width : 0);
                  }
                : null,
            onHorizontalDragUpdate: widget.enabled
                ? (details) {
                    if (_drag case final distance?) {
                      setState(
                        () => _drag = (distance - details.delta.dx).clamp(
                          0,
                          width,
                        ),
                      );
                    }
                  }
                : null,
            onHorizontalDragEnd: widget.enabled
                ? (details) {
                    final distance = _drag ?? 0;
                    final speed = details.primaryVelocity ?? 0;
                    setState(() => _drag = null);
                    if (speed < -350 ||
                        (speed < 350 && distance >= width * .48)) {
                      widget.onOpen();
                    } else {
                      widget.onClose();
                    }
                  }
                : null,
            onHorizontalDragCancel: () => setState(() => _drag = null),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: target),
              duration: motion && _drag == null
                  ? const Duration(milliseconds: 170)
                  : Duration.zero,
              curve: Curves.easeOut,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.open ? widget.onClose : null,
                child: widget.child,
              ),
              builder: (context, offset, row) => ClipRect(
                child: Stack(
                  children: [
                    // Keep the title visible as the leading artwork slides
                    // partly offscreen to make space for Remove.
                    Padding(
                      padding: EdgeInsets.only(right: offset * .7),
                      child: Transform.translate(
                        offset: Offset(-offset * .3, 0),
                        child: row,
                      ),
                    ),
                    if (offset > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: ClipRect(
                          child: Align(
                            alignment: Alignment.centerRight,
                            widthFactor: offset / width,
                            child: ExcludeSemantics(
                              excluding: !widget.open,
                              child: SizedBox(
                                width: width,
                                height: double.infinity,
                                child: CupertinoButton(
                                  color: const Color(0xFFB8232A),
                                  borderRadius: AppRadii.smallRadius,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  onPressed: widget.open
                                      ? widget.onRemove
                                      : null,
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        CupertinoIcons.trash,
                                        size: 19,
                                        color: _foreground,
                                      ),
                                      SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          'Remove',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: _foreground,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _JamSheetAction {
  const _JamSheetAction(
    this.label,
    this.icon,
    this.run, {
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final Future<String?> Function()? run;
  final bool destructive;
}

class _JamActionsSheet extends StatefulWidget {
  const _JamActionsSheet({
    required this.jam,
    required this.header,
    required this.explanation,
    required this.actions,
  });

  final JamController jam;
  final Widget? header;
  final String? Function()? explanation;
  final List<_JamSheetAction> Function() actions;

  @override
  State<_JamActionsSheet> createState() => _JamActionsSheetState();
}

class _JamActionsSheetState extends State<_JamActionsSheet> {
  bool _pending = false;
  String? _error;

  Future<void> _run(Future<String?> Function() action) async {
    if (_pending) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    final error = await action();
    if (!mounted) return;
    if (error == null) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } else {
      setState(() {
        _pending = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * .75,
        ),
        child: CupertinoTheme(
          data: const CupertinoThemeData(
            brightness: Brightness.dark,
            primaryColor: _accent,
            textTheme: CupertinoTextThemeData(textStyle: _bodyStyle),
          ),
          child: _JamSurface(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 12),
                child: ListenableBuilder(
                  listenable: widget.jam,
                  builder: (context, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _secondary,
                            borderRadius: BorderRadius.all(Radius.circular(3)),
                          ),
                          child: SizedBox(width: 34, height: 4),
                        ),
                      ),
                      if (widget.header case final header?)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: Semantics(header: true, child: header),
                        ),
                      if ((_error ?? widget.explanation?.call())
                          case final message?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              message,
                              style: const TextStyle(color: _secondary),
                            ),
                          ),
                        ),
                      for (final action in widget.actions()) ...[
                        const ColoredBox(
                          color: _queueDivider,
                          child: SizedBox(height: 1),
                        ),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xs,
                          ),
                          minimumSize: const Size(44, 44),
                          onPressed: _pending || action.run == null
                              ? null
                              : () => _run(action.run!),
                          child: Row(
                            children: [
                              Icon(
                                action.icon,
                                size: 21,
                                color: _pending || action.run == null
                                    ? _secondary
                                    : action.destructive
                                    ? _accent
                                    : _foreground,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  action.label,
                                  style: TextStyle(
                                    color: _pending || action.run == null
                                        ? _secondary
                                        : action.destructive
                                        ? _accent
                                        : _foreground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const ColoredBox(
                        color: _queueDivider,
                        child: SizedBox(height: 1),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      CupertinoButton(
                        minimumSize: const Size(44, 44),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            color: _foreground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
