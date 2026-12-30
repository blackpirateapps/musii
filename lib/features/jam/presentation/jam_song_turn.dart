part of 'jam_sheet.dart';

enum _TurnChoice { choose, pass, reassign, end }

mixin _JamSongTurnFlow on State<_JamRoom>, WidgetsBindingObserver {
  JamController get jam;
  void _showNotice(String? message, {bool brief = false});

  ModalRoute<dynamic>? _roomRoute;
  Route<dynamic>? _turnRoute;
  bool Function()? _turnRouteValid;
  bool _turnCheckScheduled = false;

  bool get _online => jam.connection == JamConnection.connected;
  bool get _foregrounded =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  bool get _surfaceAvailable =>
      mounted && _roomRoute?.isCurrent == true && _turnRoute == null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_roomRoute != route) {
      _roomRoute?.secondaryAnimation?.removeStatusListener(_routeTransition);
      _roomRoute = route;
      route?.secondaryAnimation?.addStatusListener(_routeTransition);
    }
    _scheduleTurnUi();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _scheduleTurnUi();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _roomRoute?.secondaryAnimation?.removeStatusListener(_routeTransition);
    final turnRoute = _turnRoute;
    if (turnRoute != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (turnRoute.isActive) turnRoute.navigator?.removeRoute(turnRoute);
      });
    }
    super.dispose();
  }

  void _routeTransition(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) _scheduleTurnUi();
  }

  void _scheduleTurnUi() {
    if (_turnCheckScheduled) return;
    _turnCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _turnCheckScheduled = false;
      if (!mounted) return;
      final route = _turnRoute;
      if (route != null && route.isActive && _turnRouteValid?.call() == false) {
        route.navigator?.removeRoute(route);
        return;
      }
      final turn = jam.myTurn;
      if (_surfaceAvailable &&
          _roomRoute?.secondaryAnimation?.isDismissed != false &&
          _foregrounded &&
          _online &&
          jam.guestControls &&
          turn != null &&
          jam.claimTurnPrompt(turn.id)) {
        unawaited(_showTurnPrompt(turn));
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<T?> _openTurnRoute<T>(
    PopupRoute<T> route,
    bool Function() valid,
  ) async {
    if (!_surfaceAvailable || !valid()) return null;
    _turnRoute = route;
    _turnRouteValid = valid;
    try {
      final choice = await Navigator.of(
        context,
        rootNavigator: true,
      ).push(route);
      await route.completed;
      return choice;
    } finally {
      _turnRoute = null;
      _turnRouteValid = null;
      if (mounted) _scheduleTurnUi();
    }
  }

  Future<T?> _turnDialog<T>({
    required Widget title,
    required Widget content,
    required List<Widget> actions,
    required bool Function() valid,
  }) => _openTurnRoute(
    CupertinoDialogRoute<T>(
      context: context,
      barrierDismissible: true,
      builder: (_) => CupertinoTheme(
        data: const CupertinoThemeData(
          brightness: Brightness.dark,
          primaryColor: _accent,
        ),
        child: CupertinoAlertDialog(
          title: title,
          content: content,
          actions: actions,
        ),
      ),
    ),
    valid,
  );

  Widget _dialogAction<T>(
    String label,
    T? result, {
    bool destructive = false,
  }) => Builder(
    builder: (context) => CupertinoDialogAction(
      isDestructiveAction: destructive,
      onPressed: () => Navigator.of(context).pop(result),
      child: Text(label),
    ),
  );

  Widget _turnTitle(String message) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(CupertinoIcons.headphones, color: _accent, size: 30),
      const SizedBox(height: 6),
      Text(message),
    ],
  );

  bool _sameTurn(String? id) =>
      mounted &&
      jam.joined &&
      jam.guestControls &&
      jam.snapshot?.songTurn?.id == id;

  Future<void> _showTurnPrompt(JamSongTurn turn) async {
    final action = await _openTurnRoute(
      CupertinoDialogRoute<_TurnChoice>(
        context: context,
        barrierDismissible: true,
        builder: (context) => SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: _JamSurface(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          CupertinoIcons.headphones,
                          size: 34,
                          color: _accent,
                        ),
                        const SizedBox(height: 8),
                        Semantics(
                          header: true,
                          child: const Text(
                            'You’re up!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Choose one song to play next.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        _JamPill(
                          label: 'Choose a song',
                          icon: CupertinoIcons.music_note,
                          primary: true,
                          onPressed: () =>
                              Navigator.of(context).pop(_TurnChoice.choose),
                        ),
                        const SizedBox(height: 5),
                        _JamPill(
                          label: 'Pass my turn',
                          icon: CupertinoIcons.headphones,
                          onPressed: () =>
                              Navigator.of(context).pop(_TurnChoice.pass),
                        ),
                        CupertinoButton(
                          foregroundColor: _foreground,
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Not now'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      () => _sameTurn(turn.id),
    );
    if (!mounted || !_sameTurn(turn.id)) return;
    if (action == _TurnChoice.choose) await _openTurnPicker(turn.id);
    if (action == _TurnChoice.pass) {
      await _chooseTurnTarget(turn.id, passing: true);
    }
  }

  Future<void> _openHostTurn() async {
    if (!_surfaceAvailable || !_online || jam.busy) return;
    if (!jam.guestControls) {
      final confirm = await _turnDialog<bool>(
        title: const Text('Turn on guest playback control?'),
        content: const Text(
          'Song Turn requires Let guests control playback. Turning it on also lets guests use the room’s playback controls.',
        ),
        actions: [
          _dialogAction('Cancel', false),
          _dialogAction('Turn on', true),
        ],
        valid: () => mounted && jam.host && !jam.guestControls,
      );
      if (!mounted || confirm != true) return;
      await jam.setGuestControls(true);
      if (!mounted || !_online || !jam.guestControls) return;
    }
    final turn = jam.snapshot?.songTurn;
    if (turn == null) {
      await _chooseTurnTarget(null);
      return;
    }

    final action = await _turnDialog(
      title: _turnTitle('Song Turn'),
      content: Text(_holderStatus(turn)),
      actions: [
        _dialogAction('Give to someone else', _TurnChoice.reassign),
        _dialogAction('End turn', _TurnChoice.end, destructive: true),
        _dialogAction('Cancel', null),
      ],
      valid: () => _sameTurn(turn.id),
    );
    if (!mounted || !_sameTurn(turn.id)) return;
    if (action == _TurnChoice.reassign) await _chooseTurnTarget(turn.id);
    if (action == _TurnChoice.end &&
        await _confirmTurnChange(
          turn.id,
          'End turn?',
          'The current Song Turn will end.',
          'End turn',
          destructive: true,
        )) {
      final error = await jam.songTurnCommand(
        JamAction.endTurn,
        assignmentId: turn.id,
      );
      if (_sameTurn(turn.id) && error != null) {
        _showNotice(jamStatusMessage(error), brief: true);
      }
    }
  }

  String _holderStatus(JamSongTurn turn) {
    final holder = jam.snapshot?.members
        .where((member) => member.id == turn.memberId)
        .firstOrNull;
    return holder == null ? 'Song Turn' : '${holder.name}’s turn to pick';
  }

  Future<bool> _confirmTurnChange(
    String id,
    String title,
    String detail,
    String action, {
    bool destructive = false,
  }) async =>
      await _turnDialog<bool>(
            title: Text(title),
            content: Text(detail),
            actions: [
              _dialogAction('Cancel', false),
              _dialogAction(action, true, destructive: destructive),
            ],
            valid: () => _sameTurn(id),
          ) ==
          true &&
      _sameTurn(id);

  List<JamMember> _turnTargets() {
    final members =
        jam.snapshot?.members.where(
          (member) =>
              member.id != jam.memberId &&
              member.connected &&
              member.supportsSongTurn,
        ) ??
        const <JamMember>[];
    return [
      ...members.where((member) => member.host),
      ...members.where((member) => !member.host),
    ];
  }

  Future<void> _chooseTurnTarget(String? id, {bool passing = false}) async {
    final revision = id == null ? jam.snapshot?.songTurnRevision : null;
    bool valid() =>
        _sameTurn(id) &&
        (id != null || jam.snapshot?.songTurnRevision == revision);

    final target = await _openTurnRoute(
      CupertinoModalPopupRoute<JamMember>(
        semanticsDismissible: true,
        builder: (context) => _TurnPanel(
          title: passing ? 'Pass my turn' : 'Give a turn',
          child: ListenableBuilder(
            listenable: Listenable.merge([jam, jam.profiles]),
            builder: (context, _) {
              final candidates = _turnTargets();
              return ListView(
                padding: const EdgeInsets.only(bottom: 12),
                shrinkWrap: true,
                children: [
                  const Text(
                    'Who should pick the next song?',
                    style: TextStyle(color: _secondary),
                  ),
                  const SizedBox(height: 8),
                  if (candidates.isEmpty)
                    const Text(
                      'No one else is available',
                      style: TextStyle(color: _secondary),
                    ),
                  for (final member in candidates)
                    _TurnOption(
                      key: ValueKey(member.id),
                      title: jam.profiles.value[member.id]?.name ?? member.name,
                      subtitle: member.host ? 'Host' : 'Guest',
                      leading: JamMemberAvatar(
                        jam: jam,
                        memberId: member.id,
                        name: member.name,
                        color: const Color(0xFF6B4056),
                        size: 34,
                      ),
                      onPressed: !_online
                          ? null
                          : () => Navigator.of(context).pop(member),
                    ),
                ],
              );
            },
          ),
        ),
      ),
      valid,
    );
    if (target == null || !valid()) return;
    if (!passing && id != null) {
      if (target.id == jam.snapshot?.songTurn?.memberId) return;
      if (!await _confirmTurnChange(
        id,
        'Replace the current turn?',
        '${target.name} will pick the next song.',
        'Give a turn',
      )) {
        return;
      }
    }
    final error = await jam.songTurnCommand(
      passing ? JamAction.passTurn : JamAction.giveTurn,
      assignmentId: id,
      expectedTurnRevision: revision,
      targetId: target.id,
    );
    if (valid() && error != null) {
      _showNotice(jamStatusMessage(error), brief: true);
    }
  }

  Future<void> _openTurnPicker(String id) async {
    if (jam.myTurn?.id != id) return;
    await _openTurnRoute(
      CupertinoModalPopupRoute<void>(
        semanticsDismissible: true,
        builder: (_) => ListenableBuilder(
          listenable: jam,
          builder: (_, _) => _JamSongPicker(
            online: _online,
            pick: (track) async {
              final revision = jam.snapshot?.songTurnRevision;
              final error = await jam.songTurnCommand(
                JamAction.pickTurn,
                assignmentId: id,
                track: track,
              );
              if (mounted &&
                  error == null &&
                  revision != null &&
                  jam.snapshot?.songTurnRevision == revision + 1 &&
                  jam.guestControls &&
                  jam.snapshot?.songTurn == null) {
                _showNotice('${track.title} will play next', brief: true);
              }
              return error;
            },
          ),
        ),
      ),
      () => _sameTurn(id) && jam.myTurn?.id == id,
    );
  }

  Widget _turnReminder() {
    final turn = widget.room!.songTurn!;
    final own = turn.memberId == jam.memberId;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x3DD44975),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: Icon(CupertinoIcons.headphones, color: _accent, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(own ? 'Your turn to pick' : _holderStatus(turn)),
                ),
                if (own) ...[
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _online ? () => _openTurnPicker(turn.id) : null,
                    child: const Text(
                      'Choose a song',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _online
                        ? () => _chooseTurnTarget(turn.id, passing: true)
                        : null,
                    child: const Text(
                      'Pass my turn',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TurnPanel extends StatelessWidget {
  const _TurnPanel({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * .78,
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
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _secondary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const SizedBox(width: 34, height: 4),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        _JamIconButton(
                          label: 'Close $title',
                          icon: CupertinoIcons.xmark,
                          size: 16,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ],
                    ),
                    Flexible(child: child),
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

class _TurnOption extends StatelessWidget {
  const _TurnOption({
    super.key,
    required this.title,
    required this.subtitle,
    required this.leading,
    required this.onPressed,
    this.track,
  });

  final String title;
  final String subtitle;
  final Widget leading;
  final VoidCallback? onPressed;
  final Track? track;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: _queueDivider)),
    ),
    child: CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 6),
      onPressed: onPressed,
      child: Row(
        children: [
          ExcludeSemantics(child: leading),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (track == null)
                  Text(title, style: const TextStyle(color: _foreground))
                else
                  TrackTitle(
                    track: track,
                    title: title,
                    cachedColor: _secondary,
                    style: const TextStyle(color: _foreground),
                  ),
                Text(
                  subtitle,
                  style: const TextStyle(color: _secondary, fontSize: 13),
                ),
              ],
            ),
          ),
          const ExcludeSemantics(
            child: Icon(
              CupertinoIcons.chevron_right,
              size: 15,
              color: _secondary,
            ),
          ),
        ],
      ),
    ),
  );
}

class _JamSongPicker extends ConsumerStatefulWidget {
  const _JamSongPicker({
    required this.online,
    required this.pick,
    this.sharing = false,
  });

  final bool online;
  final Future<String?> Function(Track) pick;
  final bool sharing;

  @override
  ConsumerState<_JamSongPicker> createState() => _JamSongPickerState();
}

class _JamSongPickerState extends ConsumerState<_JamSongPicker> {
  final _searchFocus = FocusNode();
  Timer? _debounce;
  String _input = '';
  String _query = '';
  String? _pendingTrack;
  String? _error;
  bool _focusedEmptyHistory = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocus.dispose();
    super.dispose();
  }

  void _search(String text) {
    _debounce?.cancel();
    setState(() {
      _input = text.trim();
      if (_input.isEmpty) _query = '';
    });
    if (_input.isNotEmpty) {
      _debounce = Timer(const Duration(milliseconds: 300), () {
        setState(() => _query = _input);
      });
    }
  }

  Future<void> _pick(Track track) async {
    if (_pendingTrack != null) return;
    setState(() {
      _error = null;
      _pendingTrack = track.id;
    });
    final error = await widget.pick(track);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _pendingTrack = null;
        _error = jamStatusMessage(error);
      });
    }
  }

  Widget _results(List<Track> source, {Widget? more}) {
    final tracks = source.where(JamEntry.canPick);
    return ListView(
      shrinkWrap: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 12),
      children: [
        if (_query.isEmpty)
          if (tracks.isEmpty)
            const Text('Search YouTube Music to choose a song.')
          else
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Recently played', style: _actionStyle),
            )
        else if (tracks.isEmpty && more == null)
          const Text('No eligible songs found.'),
        for (final track in tracks)
          _TurnOption(
            key: ValueKey(track.id),
            track: track,
            title: track.title,
            subtitle: track.artistName ?? 'Unknown artist',
            leading: AlbumArtwork(
              artworkUrl:
                  track.artworkUrl ??
                  'https://i.ytimg.com/vi/${track.youtubeVideoId}/mqdefault.jpg',
              title: track.title,
              artist: track.artistName,
              size: 40,
              borderRadius: 6,
              showPlaceholderWhileLoading: true,
            ),
            onPressed: _pendingTrack == null && widget.online
                ? () => _pick(track)
                : null,
          ),
        ?more,
      ],
    );
  }

  Widget _matches() {
    if (_input.isEmpty) {
      final history = ref.watch(playbackHistoryProvider);
      final tracks =
          history.value?.map((entry) => entry.track).toList() ??
          const <Track>[];
      if (history.isLoading && tracks.isEmpty) {
        return const CupertinoActivityIndicator();
      }
      if (!_focusedEmptyHistory && !tracks.any(JamEntry.canPick)) {
        _focusedEmptyHistory = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _input.isEmpty) _searchFocus.requestFocus();
        });
      }
      return _results(tracks);
    }
    if (_input != _query) return const CupertinoActivityIndicator();
    final provider = youtubeMusicSearchProvider((
      _query,
      YouTubeMusicCategory.songs,
    ));
    return ref
        .watch(provider)
        .when(
          loading: () => const CupertinoActivityIndicator(),
          error: (_, _) => CupertinoButton(
            onPressed: () => ref.invalidate(provider),
            child: const Text('Search failed. Retry'),
          ),
          data: (results) => _results(
            results.tracks,
            more: results.loadingMore
                ? const CupertinoActivityIndicator()
                : results.nextPage == null
                ? null
                : CupertinoButton(
                    onPressed: () => ref.read(provider.notifier).loadMore(),
                    child: Text(
                      results.pageError == null
                          ? 'Load more'
                          : 'Could not load more. Retry',
                    ),
                  ),
          ),
        );
  }

  @override
  Widget build(BuildContext context) => _TurnPanel(
    title: widget.sharing ? 'Share a song' : 'Choose a song',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CupertinoSearchTextField(
          focusNode: _searchFocus,
          placeholder: 'Search YouTube Music',
          onChanged: _search,
        ),
        const SizedBox(height: 8),
        if ((_error ??
                (_pendingTrack != null
                    ? (widget.sharing
                          ? 'Preparing song…'
                          : 'Waiting for the room to confirm your pick…')
                    : null))
            case final message?)
          Semantics(
            liveRegion: true,
            child: Text(message, style: const TextStyle(color: _secondary)),
          ),
        Flexible(child: _matches()),
      ],
    ),
  );
}
