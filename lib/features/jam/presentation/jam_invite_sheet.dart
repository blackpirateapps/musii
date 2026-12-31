part of 'jam_sheet.dart';

enum _InviteAction { copy, share, renew }

class _JamInviteSheet extends StatefulWidget {
  const _JamInviteSheet({required this.jam});

  final JamController jam;

  @override
  State<_JamInviteSheet> createState() => _JamInviteSheetState();
}

class _JamInviteSheetState extends State<_JamInviteSheet> {
  static const _buttonPink = Color(0xFFCD2055);
  static const _fieldColor = Color(0x16FFFFFF);
  static const _fieldBorder = Color(0x36FFFFFF);

  late final _roomId = jam.activeRoomId;
  late JamInviteKind _kind;
  ({JamInviteKind kind, int? version, bool available})? _previewKey;
  Future<String?>? _preview;
  bool _working = false;
  String? _notice;

  JamController get jam => widget.jam;
  bool get _permanent => _kind == JamInviteKind.permanent;
  bool get _supportsPermanent => jam.snapshot?.permanentInviteVersion != null;
  String? get _unavailable {
    if (_roomId == null || jam.activeRoomId != _roomId) return 'Jam ended';
    if (jam.connection != JamConnection.connected) {
      return 'Reconnecting to the Jam…';
    }
    if (_permanent && !_supportsPermanent) {
      return 'Permanent links are unavailable';
    }
    if (!_permanent && !jam.seatFree) return 'Room full';
    return null;
  }

  @override
  void initState() {
    super.initState();
    _kind = !jam.seatFree && _supportsPermanent
        ? JamInviteKind.permanent
        : JamInviteKind.temporary;
    _syncPreview();
    jam.addListener(_roomChanged);
  }

  @override
  void dispose() {
    jam.removeListener(_roomChanged);
    super.dispose();
  }

  void _syncPreview() {
    final key = (
      kind: _kind,
      version: _permanent
          ? jam.snapshot?.permanentInviteVersion
          : jam.snapshot?.inviteVersion,
      available: _unavailable == null,
    );
    if (key == _previewKey) return;
    _previewKey = key;
    _preview = key.available ? jam.shareLink(kind: _kind) : null;
  }

  void _roomChanged() => setState(_syncPreview);

  void _select(JamInviteKind? kind) {
    if (_working || kind == null || kind == _kind) return;
    setState(() {
      _kind = kind;
      _notice = null;
      _syncPreview();
    });
  }

  Future<void> _run(_InviteAction action) async {
    if (_working || jam.busy || _unavailable != null) return;
    setState(() {
      _working = true;
      _notice = null;
    });
    final rotate = action == _InviteAction.renew;
    final url = await jam.shareLink(kind: _kind, rotate: rotate);
    if (!mounted) return;
    final previewKey = _previewKey;
    String? notice;
    if (url == null) {
      notice = jam.message ?? 'Could not get an invite link. Try again.';
    } else if (_unavailable == null) {
      try {
        if (action == _InviteAction.copy) {
          await Clipboard.setData(ClipboardData(text: url));
          notice = 'Invite copied.';
        } else if (rotate && _permanent) {
          notice = 'Permanent link reset.';
        } else {
          await jamPlatform.invokeMethod<void>('share', url);
        }
      } on PlatformException {
        notice = _platformError(action);
      } on MissingPluginException {
        notice = _platformError(action);
      }
    }
    if (!mounted) return;
    setState(() {
      _working = false;
      _notice = notice;
      if (url != null && _unavailable == null && previewKey == _previewKey) {
        _preview = Future.value(url);
      }
    });
  }

  String _platformError(_InviteAction action) => action == _InviteAction.copy
      ? 'Could not copy the link. Try again.'
      : 'Sharing is unavailable. Try copying the link.';

  @override
  Widget build(BuildContext context) {
    final permanent = _permanent;
    final enabled = !_working && !jam.busy && _unavailable == null;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * .90,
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
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _secondary,
                          borderRadius: BorderRadius.all(Radius.circular(3)),
                        ),
                        child: SizedBox(width: 36, height: 4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: const Text(
                                  'Invite to Jam',
                                  style: TextStyle(
                                    fontSize: 25,
                                    height: 1.13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'Listen together with a link.',
                                style: TextStyle(color: _secondary),
                              ),
                            ],
                          ),
                        ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: () => Navigator.of(context).pop(),
                          child: Semantics(
                            label: 'Close invite sheet',
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color(0x26FFFFFF),
                                shape: BoxShape.circle,
                              ),
                              child: SizedBox.square(
                                dimension: 28,
                                child: Icon(
                                  CupertinoIcons.xmark,
                                  size: 16,
                                  color: _foreground,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (_supportsPermanent) ...[
                      const Text('Invite link', style: _actionStyle),
                      const SizedBox(height: 9),
                      CupertinoSlidingSegmentedControl<JamInviteKind>(
                        groupValue: _kind,
                        thumbColor: const Color(0xFF51464A),
                        backgroundColor: _fieldColor,
                        onValueChanged: _select,
                        disabledChildren: _working
                            ? JamInviteKind.values.toSet()
                            : const {},
                        children: {
                          for (final kind in JamInviteKind.values)
                            kind: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Text(
                                kind == JamInviteKind.temporary
                                    ? 'Temporary'
                                    : 'Permanent',
                                style: TextStyle(
                                  color: kind == _kind
                                      ? _foreground
                                      : _secondary,
                                  fontSize: 14,
                                  fontWeight: kind == _kind
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                        },
                      ),
                      const SizedBox(height: 13),
                    ],
                    _inviteDetails(permanent),
                    const SizedBox(height: 11),
                    FutureBuilder<String?>(
                      future: _preview,
                      builder: (context, snapshot) {
                        final loading =
                            snapshot.connectionState == ConnectionState.waiting;
                        final link = loading || _unavailable != null
                            ? null
                            : snapshot.data;
                        final uri = link == null ? null : Uri.tryParse(link);
                        return Container(
                          padding: const EdgeInsets.only(left: 14, right: 3),
                          decoration: BoxDecoration(
                            color: _fieldColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _fieldBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                CupertinoIcons.link,
                                size: 17,
                                color: _foreground,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _unavailable ??
                                      (uri == null
                                          ? (loading
                                                ? 'Getting link…'
                                                : 'Link unavailable')
                                          : '${uri.authority}${uri.path}…'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: enabled && link != null
                                    ? () => _run(_InviteAction.copy)
                                    : null,
                                child: Semantics(
                                  label: 'Copy link',
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: _fieldColor,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: SizedBox.square(
                                      dimension: 32,
                                      child: Icon(
                                        CupertinoIcons.doc_on_doc,
                                        size: 17,
                                        color: enabled && link != null
                                            ? _foreground
                                            : _secondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    CupertinoButton(
                      color: _buttonPink,
                      disabledColor: const Color(0xFF553843),
                      borderRadius: BorderRadius.circular(11),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      onPressed: enabled
                          ? () => _run(_InviteAction.share)
                          : null,
                      child: _inviteActionLabel(
                        CupertinoIcons.square_arrow_up,
                        'Share invite link',
                      ),
                    ),
                    if (!permanent || jam.host) ...[
                      const SizedBox(height: 3),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 7,
                        ),
                        onPressed: enabled
                            ? () => _run(_InviteAction.renew)
                            : null,
                        child: _inviteActionLabel(
                          CupertinoIcons.arrow_clockwise,
                          permanent ? 'Reset permanent link' : 'New invite',
                          color: enabled ? _foreground : _secondary,
                        ),
                      ),
                      if (permanent)
                        const Text(
                          'Resets the link for everyone.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: _secondary),
                        ),
                    ],
                    if (_notice case final notice?)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            notice,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: _secondary),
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
    );
  }

  Widget _inviteDetails(bool permanent) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(
      color: const Color(0x14784B57),
      border: Border.all(color: const Color(0xFF6C3C4B)),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                color: Color(0x26FF5384),
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: 38,
                child: Icon(
                  permanent ? CupertinoIcons.infinite : CupertinoIcons.clock,
                  size: 23,
                  color: _accent,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    permanent ? 'Permanent link' : 'Temporary link',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    permanent
                        ? 'Until the Jam ends'
                        : 'Valid for up to 30 minutes',
                    style: const TextStyle(
                      color: _accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          permanent
              ? 'People can use this link to join again after leaving.'
              : 'One person can use this link to join.',
          style: const TextStyle(color: _secondary, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _inviteActionLabel(
    IconData icon,
    String label, {
    Color color = _foreground,
  }) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, size: 19, color: color),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: _actionStyle.copyWith(color: color),
        ),
      ),
    ],
  );
}
