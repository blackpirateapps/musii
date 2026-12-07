import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../library/presentation/widgets/album_artwork.dart';
import '../../youtube_music/domain/youtube_music_collection.dart';
import '../../youtube_music/presentation/youtube_music_search_provider.dart';
import '../data/jam_chat.dart';
import '../data/jam_controller.dart';
import '../domain/jam_protocol.dart';

part 'jam_queue.dart';
part 'jam_chat_sheet.dart';
part 'jam_song_turn.dart';

const jamPlatform = MethodChannel('com.blackpirateapps.musii/jam');

const _foreground = Color(0xFFFFF9FA);
const _secondary = Color(0xFFC2B7BA);
const _accent = Color(0xFFFF5384);
const _destructive = Color(0xFFFF4545);
const _bodyStyle = TextStyle(
  fontFamily: 'CupertinoSystemText',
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

final _openJamSheets = Expando<Future<void>>();

Future<void> showJamSheet(
  BuildContext context,
  JamController controller, {
  bool create = false,
  JamInvite? invite,
}) async {
  if (_openJamSheets[controller] case final open?) {
    if (invite == null) return;
    await open;
    if (!context.mounted) return;
    return showJamSheet(context, controller, invite: invite);
  }
  final sheet = showCupertinoModalPopup<void>(
    context: context,
    barrierColor: const Color(0x4D000000),
    semanticsDismissible: true,
    builder: (_) =>
        _JamSheet(controller: controller, create: create, invite: invite),
  );
  _openJamSheets[controller] = sheet;
  try {
    await sheet;
  } finally {
    _openJamSheets[controller] = null;
  }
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
        child: jam.busy
            ? const CupertinoActivityIndicator()
            : Text(_create ? 'Create room' : 'Join room'),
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

  Widget _content(BuildContext context) {
    if (jam.joined) {
      return _JamRoom(
        key: ValueKey(jam.roomId),
        jam: jam,
        room: jam.snapshot,
        editable:
            jam.controlsPlayback && jam.snapshot?.supportsQueueEdits == true,
        incomingInvite: _invite != null && _invite!.roomId != jam.roomId,
        onLeave: _leave,
        onRemoveGuest: _removeGuest,
      );
    }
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
                        _create ? 'Start a Jam' : 'Join a Jam',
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
            const SizedBox(height: 12),
            _lobby(),
            if ((_notice ?? jam.message) case final message?)
              Semantics(liveRegion: true, child: Text(message)),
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
        duration: media.disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return CupertinoTheme(
              data: const CupertinoThemeData(
                brightness: Brightness.dark,
                primaryColor: _accent,
                textTheme: CupertinoTextThemeData(textStyle: _bodyStyle),
              ),
              child: ListenableBuilder(
                listenable: jam,
                builder: (context, _) {
                  final height = math.min(
                    media.size.height * (jam.joined ? .80 : .734),
                    math.max(0.0, constraints.maxHeight - media.padding.top),
                  );
                  return ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: height,
                      minHeight: jam.joined ? height : 0,
                    ),
                    child: SizedBox(
                      width: math.min(560, constraints.maxWidth),
                      child: _JamSurface(child: _content(context)),
                    ),
                  );
                },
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
    const radius = BorderRadius.all(Radius.circular(28));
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
    this.unread = false,
    this.focusNode,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final bool unread;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final isDone = icon == null;
    final Color foreground = isDone ? _accent : _foreground;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      focusNode: focusNode,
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
                  semanticsLabel: unread ? '$label, unread messages' : label,
                  textAlign: TextAlign.center,
                  style: _actionStyle.copyWith(color: foreground),
                ),
              ),
              if (unread) ...[const SizedBox(width: 5), const _ChatDot()],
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
    required this.turnHolder,
    required this.songTurnAction,
  });

  final List<JamMember> members;
  final bool isHost;
  final bool guestControls;
  final ValueChanged<bool>? onGuestControlsChanged;
  final ValueChanged<JamMember>? onRemoveGuest;
  final String? turnHolder;
  final Widget? songTurnAction;

  static const _colors = [
    Color(0xFF6B4056),
    Color(0xFF726039),
    Color(0xFF4D6270),
    Color(0xFF4F6446),
    Color(0xFF6A5678),
  ];

  Widget _participantTile(JamMember member, Color color) {
    final role = member.host ? 'Host' : 'Guest';
    final presence = member.connected ? '' : ', reconnecting';
    final holdsTurn = member.id == turnHolder;
    final tile = Semantics(
      label:
          '${member.name}, $role$presence${holdsTurn ? ', turn to pick' : ''}',
      excludeSemantics: true,
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _Avatar(name: member.name, color: color),
              if (holdsTurn)
                const Positioned(
                  top: -3,
                  right: -3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xFFD02C62),
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(3),
                      child: Icon(
                        CupertinoIcons.headphones,
                        size: 12,
                        color: _foreground,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                if (member.host || !member.connected)
                  Text(
                    member.connected
                        ? role
                        : '${member.host ? 'Host · ' : ''}Reconnecting',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: _secondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    final remove = onRemoveGuest;
    if (member.host || remove == null) return tile;
    return Semantics(
      hint: 'Remove guest',
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => remove(member),
        child: DefaultTextStyle(style: _bodyStyle, child: tile),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [
      ...members.where((member) => member.host),
      ...members.where((member) => !member.host),
    ];
    final tileWidth = math.min(
      210.0,
      105 + MediaQuery.textScalerOf(context).scale(16) * 2,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x0BFFF3F4),
        border: Border.all(color: const Color(0x10F6DDE1)),
        borderRadius: const BorderRadius.all(Radius.circular(15)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 11, 9, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${members.length} of $jamMaxMembers participants',
                    style: const TextStyle(fontSize: 14, color: _secondary),
                  ),
                ),
                ?songTurnAction,
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            SingleChildScrollView(
              key: const PageStorageKey('jam-participants'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (index, member) in sorted.indexed)
                    SizedBox(
                      key: ValueKey(member.id),
                      width: tileWidth,
                      child: _participantTile(
                        member,
                        _colors[index % _colors.length],
                      ),
                    ),
                ],
              ),
            ),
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
  const _Avatar({required this.name, required this.color, this.size = 40});

  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        padding: EdgeInsets.all(size * .20),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(color: const Color(0x12FFFFFF)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
            style: TextStyle(fontSize: size * .45, fontWeight: FontWeight.w500),
          ),
        ),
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
