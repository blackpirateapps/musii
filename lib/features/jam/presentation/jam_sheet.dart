import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../data/jam_controller.dart';
import '../domain/jam_protocol.dart';

const jamPlatform = MethodChannel('com.blackpirateapps.musii/jam');

const _foreground = Color(0xFFFFF9FA);
const _secondary = Color(0xFFC2B7BA);
const _accent = Color(0xFFFF5384);
const _destructive = Color(0xFFFF4545);
const _bodyStyle = TextStyle(
  fontSize: 16,
  height: 1.31,
  letterSpacing: -0.35,
  color: _foreground,
);
const _actionStyle = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w600,
  letterSpacing: -0.35,
);

Future<void> showJamSheet(
  BuildContext context,
  JamController controller, {
  bool create = false,
  JamInvite? invite,
}) {
  return showCupertinoModalPopup<void>(
    context: context,
    barrierColor: const Color(0x4D000000),
    semanticsDismissible: true,
    builder: (_) =>
        _JamSheet(controller: controller, create: create, invite: invite),
  );
}

class _JamSheet extends StatefulWidget {
  const _JamSheet({
    required this.controller,
    required this.create,
    this.invite,
  });

  final JamController controller;
  final bool create;
  final JamInvite? invite;

  @override
  State<_JamSheet> createState() => _JamSheetState();
}

class _JamSheetState extends State<_JamSheet> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  final _position = TextEditingController();
  late JamInvite? _invite = widget.invite;
  late bool _create = widget.create;
  String? _notice;

  JamController get jam => widget.controller;

  @override
  void initState() {
    super.initState();
    unawaited(
      jam.previousName().then((name) {
        if (mounted && _name.text.isEmpty) _name.text = name;
      }),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _position.dispose();
    super.dispose();
  }

  void _setNotice(String? message) {
    if (mounted) setState(() => _notice = message);
  }

  Future<bool> _confirm(String title, String message, String action) async {
    return await showCupertinoDialog<bool>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _leave() async {
    if (jam.host &&
        !await _confirm(
          'End Jam?',
          'This ends the room for everyone.',
          'End Jam',
        )) {
      return;
    }
    if (!mounted || await jam.leave() || !mounted) return;
    if (await _confirm(
      'Leave on this device?',
      'Departure could not be confirmed. Your seat expires if you do not reconnect.',
      'Leave on this device',
    )) {
      await jam.leaveOffline();
    }
  }

  Future<void> _removeGuest(JamMember member) async {
    if (await _confirm(
          'Remove ${member.name}?',
          'They will leave this Jam and existing invite links will expire.',
          'Remove guest',
        ) &&
        mounted) {
      await jam.removeGuest(member.id);
    }
  }

  Future<void> _enter() async {
    _setNotice(null);
    if (_create) {
      await jam.create(_name.text);
      return;
    }
    final raw = _url.text.trim();
    final invite = raw.isEmpty
        ? _invite
        : JamInvite.parse(raw, jam.transport.baseUrl);
    if (invite == null) {
      _setNotice('Paste a valid Musii Jam invite link.');
      return;
    }
    if (await jam.join(_name.text, invite) && mounted) {
      _url.clear();
      setState(() => _invite = null);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final invite = JamInvite.parse(data?.text ?? '', jam.transport.baseUrl);
    if (invite == null) {
      _setNotice('The clipboard has no valid Musii Jam invite.');
    } else {
      _url.clear();
      setState(() {
        _invite = invite;
        _notice = 'Invite ready. Enter your name to join.';
      });
    }
  }

  Future<void> _share({bool copy = false, bool rotate = false}) async {
    _setNotice(null);
    final url = await jam.shareLink(rotate: rotate);
    if (!mounted || url == null) return;
    try {
      if (copy) {
        await Clipboard.setData(ClipboardData(text: url));
        _setNotice('Invite copied.');
      } else {
        await jamPlatform.invokeMethod<void>('share', url);
      }
    } on PlatformException {
      _setNotice('Sharing is unavailable. You can copy the invite.');
    } on MissingPluginException {
      _setNotice('Sharing is unavailable. You can copy the invite.');
    }
  }

  Widget _lobby() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CupertinoTextField(
        controller: _name,
        placeholder: 'Display name',
        textCapitalization: TextCapitalization.words,
        autofillHints: const [AutofillHints.nickname],
        enabled: !jam.busy,
      ),
      if (!_create) ...[
        const SizedBox(height: 12),
        if (_invite != null) const Text('Invite ready. Confirm to join.'),
        CupertinoTextField(
          controller: _url,
          placeholder: 'Jam invite link',
          keyboardType: TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          enabled: !jam.busy,
        ),
        CupertinoButton(
          onPressed: jam.busy ? null : _paste,
          child: const Text('Paste invite link'),
        ),
      ],
      const SizedBox(height: 12),
      CupertinoButton.filled(
        onPressed: jam.busy ? null : _enter,
        child: Text(_create ? 'Create room' : 'Join room'),
      ),
      if (_invite == null)
        CupertinoButton(
          onPressed: jam.busy
              ? null
              : () => setState(() {
                  _create = !_create;
                  _notice = null;
                }),
          child: Text(_create ? 'Join a Jam' : 'Start a Jam'),
        ),
    ],
  );

  void _seek() {
    final seconds = double.tryParse(_position.text);
    if (seconds == null || !seconds.isFinite || seconds < 0 || seconds > 7200) {
      _setNotice('Enter a position between 0 and 7200 seconds.');
      return;
    }
    _setNotice(null);
    jam.intent(
      JamAction.seek,
      position: Duration(milliseconds: (seconds * 1000).round()),
    );
  }

  Widget _playbackControls() {
    final enabled = jam.controlsPlayback;
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            CupertinoButton(
              onPressed: enabled ? () => jam.intent(JamAction.play) : null,
              child: const Text('Play'),
            ),
            CupertinoButton(
              onPressed: enabled ? () => jam.intent(JamAction.pause) : null,
              child: const Text('Pause'),
            ),
            CupertinoButton(
              onPressed: enabled ? () => jam.intent(JamAction.next) : null,
              child: const Text('Next'),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: CupertinoTextField(
                controller: _position,
                placeholder: 'Position in seconds',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                enabled: enabled,
              ),
            ),
            CupertinoButton(
              onPressed: enabled ? _seek : null,
              child: const Text('Seek'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _queue(JamSnapshot? room) {
    final current = room?.current;
    final next = room?.pending;
    final entries = room?.queue ?? const <JamEntry>[];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.music_note_2,
                size: 21,
                color: Color(0xFF928487),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  header: true,
                  child: const Text(
                    'Queue',
                    style: TextStyle(
                      fontSize: 20,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (current == null && entries.isEmpty)
            const Text(
              'Browse YouTube Music to add a track.',
              style: TextStyle(color: _secondary),
            ),
          if (current != null) _QueueTrack(entry: current, isCurrent: true),
          if (next != null)
            Text(
              next.entryId == current?.id
                  ? 'Playback change scheduled'
                  : 'Up next: ${room?.entry(next.entryId)?.title ?? next.videoId}',
              style: const TextStyle(color: _secondary),
            ),
          if (jam.playerMessage case final message?) Text(message),
          if (jam.guestDiagnostic case final diagnostic?) Text(diagnostic),
          if (jam.locallySuspended)
            CupertinoButton(
              onPressed: jam.resumeLocally,
              child: const Text('Resume on this device'),
            ),
          if ((current != null || entries.isNotEmpty) &&
              (jam.host || jam.guestControls))
            _playbackControls(),
          for (final entry in entries) _QueueTrack(entry: entry),
        ],
      ),
    );
  }

  Widget _inviteActions() {
    final share = _JamPill(
      label: 'Share invite',
      icon: CupertinoIcons.square_arrow_up,
      primary: true,
      onPressed: jam.busy ? null : _share,
    );
    final copy = _JamPill(
      label: 'Copy invite',
      icon: CupertinoIcons.link,
      onPressed: jam.busy ? null : () => _share(copy: true),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
            if (constraints.maxWidth < 310 * textScale) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [share, const SizedBox(height: 8), copy],
              );
            }
            return Row(
              children: [
                Expanded(child: share),
                const SizedBox(width: 8),
                Expanded(child: copy),
              ],
            );
          },
        ),
        const SizedBox(height: 11),
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          minimumSize: const Size(44, 44),
          foregroundColor: jam.busy ? null : _secondary,
          onPressed: jam.busy ? null : () => _share(rotate: true),
          child: const Text('New invite', style: _actionStyle),
        ),
      ],
    );
  }

  Widget _room() {
    final room = jam.snapshot;
    final members = room?.members ?? const <JamMember>[];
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
    final canManage =
        jam.host && !jam.busy && jam.connection == JamConnection.connected;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Semantics(
            liveRegion: true,
            child: Text(status, style: const TextStyle(color: _secondary)),
          ),
        ),
        if (_invite != null && _invite!.roomId != jam.roomId)
          const Padding(
            padding: EdgeInsets.fromLTRB(5, 8, 5, 0),
            child: Text('Leave this Jam before joining the new invite.'),
          ),
        if (members.isNotEmpty) ...[
          const SizedBox(height: 19),
          _ParticipantsCard(
            members: members,
            isHost: jam.host,
            guestControls: jam.guestControls,
            onGuestControlsChanged: canManage ? jam.setGuestControls : null,
            onRemoveGuest: canManage ? _removeGuest : null,
          ),
        ],
        const SizedBox(height: 31),
        _queue(room),
        if ((_notice ?? jam.message) case final message?)
          Padding(
            padding: const EdgeInsets.fromLTRB(5, 10, 5, 0),
            child: Semantics(
              liveRegion: true,
              child: Text(message, style: const TextStyle(color: _secondary)),
            ),
          ),
        if (jam.seatFree) ...[
          const SizedBox(height: 47),
          _inviteActions(),
          const SizedBox(height: 23),
        ] else
          const SizedBox(height: 53),
        CupertinoButton(
          foregroundColor: jam.busy ? null : _destructive,
          onPressed: jam.busy ? null : _leave,
          child: Text(jam.host ? 'End Jam' : 'Leave Jam', style: _actionStyle),
        ),
      ],
    );
  }

  Widget _content(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(17, 9, 17, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0x998D7D7A),
                  borderRadius: BorderRadius.all(Radius.circular(5)),
                ),
                child: SizedBox(width: 34, height: 5),
              ),
            ),
            const SizedBox(height: 15),
            Padding(
              padding: const EdgeInsets.only(left: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        jam.joined
                            ? 'Jam'
                            : _create
                            ? 'Start a Jam'
                            : 'Join a Jam',
                        style: const TextStyle(
                          fontSize: 30,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                        ),
                      ),
                    ),
                  ),
                  _JamPill(
                    label: 'Done',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            if (jam.joined)
              _room()
            else ...[
              const SizedBox(height: 12),
              _lobby(),
              if ((_notice ?? jam.message) case final message?)
                Semantics(liveRegion: true, child: Text(message)),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedPadding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        duration: const Duration(milliseconds: 180),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = math.min(
              media.size.height * .734,
              math.max(0.0, constraints.maxHeight - media.padding.top),
            );
            return CupertinoTheme(
              data: const CupertinoThemeData(
                brightness: Brightness.dark,
                primaryColor: _accent,
                textTheme: CupertinoTextThemeData(textStyle: _bodyStyle),
              ),
              child: ListenableBuilder(
                listenable: jam,
                builder: (context, _) => ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: height,
                    minHeight: jam.joined ? height : 0,
                  ),
                  child: SizedBox(
                    width: math.min(560, constraints.maxWidth),
                    child: _JamSurface(child: _content(context)),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _JamSurface extends StatelessWidget {
  const _JamSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(32));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        systemNavigationBarColor: CupertinoColors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: ColoredBox(
            color: const Color(0xD5252023),
            child: Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: const Color(0x33DDC0C8)),
              ),
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.16, 0.24),
                  radius: 1.05,
                  colors: [Color(0x32502B33), Color(0x0D3F1828)],
                ),
              ),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(.04, -1.1),
                    radius: .56,
                    colors: [Color(0x80693C25), Color(0x00653E32)],
                  ),
                ),
                child: DefaultTextStyle(style: _bodyStyle, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _JamPill extends StatelessWidget {
  const _JamPill({
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final isDone = icon == null;
    final Color foreground = isDone ? _accent : _foreground;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onPressed,
      child: Opacity(
        opacity: onPressed == null ? .45 : 1,
        child: Container(
          width: isDone ? null : double.infinity,
          constraints: BoxConstraints(minHeight: isDone ? 36 : 47),
          padding: EdgeInsets.symmetric(
            horizontal: isDone ? 17 : 11,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(40)),
            border: Border.all(
              color: primary
                  ? const Color(0x44FF6490)
                  : const Color(0x18FFF1F4),
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: primary
                  ? const [Color(0xFFB32C57), Color(0xFFA0254D)]
                  : isDone
                  ? const [Color(0x28DC949F), Color(0x23AA6576)]
                  : const [Color(0x26E0C7CF), Color(0x118C7A81)],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon case final icon?) ...[
                Icon(icon, size: 23, color: primary ? foreground : _secondary),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: _actionStyle.copyWith(color: foreground),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ParticipantsCard extends StatelessWidget {
  const _ParticipantsCard({
    required this.members,
    required this.isHost,
    required this.guestControls,
    required this.onGuestControlsChanged,
    required this.onRemoveGuest,
  });

  final List<JamMember> members;
  final bool isHost;
  final bool guestControls;
  final ValueChanged<bool>? onGuestControlsChanged;
  final ValueChanged<JamMember>? onRemoveGuest;

  static const _colors = [
    Color(0xFF6B4056),
    Color(0xFF726039),
    Color(0xFF4D6270),
    Color(0xFF4F6446),
    Color(0xFF6A5678),
  ];

  Widget _singleParticipant(JamMember member) {
    return Row(
      children: [
        _Avatar(member: member, color: _colors.first),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, height: 1.24),
              ),
              _memberStatus(member, fontSize: 14),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            '1 of $jamMaxMembers participants',
            textAlign: TextAlign.end,
            style: TextStyle(fontSize: 14, color: _secondary),
          ),
        ),
      ],
    );
  }

  Widget _memberStatus(JamMember member, {required double fontSize}) {
    return Text(
      [
        if (member.host) 'Host',
        if (!member.connected) 'Reconnecting',
      ].join(' · '),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: fontSize, height: 1.24, color: _secondary),
    );
  }

  Widget _participantTile(int index) {
    final member = members[index];
    final tile = Column(
      children: [
        _Avatar(member: member, color: _colors[index % _colors.length]),
        const SizedBox(height: 5),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            member.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.24,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (member.host || !member.connected)
          _memberStatus(member, fontSize: 13.5),
      ],
    );
    final remove = onRemoveGuest;
    if (member.host || remove == null) return tile;
    return Semantics(
      hint: 'Remove guest',
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () => remove(member),
        child: DefaultTextStyle(style: _bodyStyle, child: tile),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x0BFFF3F4),
        border: Border.all(color: const Color(0x10F6DDE1)),
        borderRadius: const BorderRadius.all(Radius.circular(15)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 11, 9, 9),
        child: Column(
          children: [
            if (members.length == 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: _singleParticipant(members.single),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: const Text(
                          'Participants',
                          style: TextStyle(
                            fontSize: 17,
                            height: 1.24,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${members.length} of $jamMaxMembers',
                      style: const TextStyle(fontSize: 14.5, color: _secondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 17),
              LayoutBuilder(
                builder: (context, constraints) {
                  final minWidth = MediaQuery.textScalerOf(context).scale(48);
                  final columns = (constraints.maxWidth / minWidth)
                      .floor()
                      .clamp(1, members.length);
                  return SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      runSpacing: 12,
                      children: [
                        for (var i = 0; i < members.length; i++)
                          SizedBox(
                            width: constraints.maxWidth / columns,
                            child: _participantTile(i),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 4),
            ],
            if (isHost) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(6, 11, 5, 7),
                child: SizedBox(
                  height: 1,
                  width: double.infinity,
                  child: ColoredBox(color: Color(0x26FFF1F4)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 6, right: 1),
                child: MergeSemantics(
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Let guests control playback'),
                      ),
                      const SizedBox(width: 8),
                      CupertinoSwitch(
                        value: guestControls,
                        activeTrackColor: const Color(0xFFCA2D61),
                        inactiveTrackColor: const Color(0x22FFFFFF),
                        inactiveThumbColor: _foreground,
                        onChanged: onGuestControlsChanged,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.member, required this.color});

  final JamMember member;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final name = member.name.trim();
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(color: const Color(0x12FFFFFF)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
          ),
        ),
      ),
    );
  }
}

class _QueueTrack extends StatelessWidget {
  const _QueueTrack({required this.entry, this.isCurrent = false});

  final JamEntry entry;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.title,
            style: TextStyle(fontWeight: isCurrent ? FontWeight.w600 : null),
          ),
          if (entry.artist case final artist?)
            Text(artist, style: const TextStyle(color: _secondary)),
        ],
      ),
    );
  }
}

Future<void> openIncomingJam(
  BuildContext context,
  JamController jam,
  JamInvite invite,
) async {
  if (jam.joined && invite.roomId != jam.roomId) {
    final proceed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Leave the current Jam?'),
        content: const Text(
          'Leave your current room before joining the new invite.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Review Jam'),
          ),
        ],
      ),
    );
    if (proceed != true || !context.mounted) return;
  }
  await showJamSheet(context, jam, invite: invite);
}
