import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../data/jam_controller.dart';
import '../domain/jam_protocol.dart';

const jamPlatform = MethodChannel('com.blackpirateapps.musii/jam');

Future<void> showJamSheet(
  BuildContext context,
  JamController controller, {
  bool create = false,
  JamInvite? invite,
}) {
  return showCupertinoModalPopup<void>(
    context: context,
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

  List<Widget> _room(BuildContext context) {
    final room = jam.snapshot;
    final local = jam.playerMessage;
    final next = room?.pending;
    final currentTrack = room?.current;
    final status = switch (jam.connection) {
      JamConnection.connecting => 'Connecting',
      JamConnection.connected =>
        jam.host && room?.members.length == 1
            ? 'Waiting for a guest'
            : 'Connected',
      JamConnection.reconnecting => 'Reconnecting',
      JamConnection.offline => 'Offline',
    };
    return [
      Semantics(liveRegion: true, child: Text(status)),
      if (_invite != null && _invite!.roomId != jam.roomId)
        const Text('Leave this Jam before joining the new invite.'),
      for (final member in room?.members ?? const <JamMember>[])
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${member.name} · ${member.host ? 'Host' : 'Guest'}${member.connected ? '' : ' · reconnecting'}',
                ),
              ),
              if (jam.host && !member.host)
                CupertinoButton(
                  onPressed:
                      jam.busy || jam.connection != JamConnection.connected
                      ? null
                      : () => _removeGuest(member),
                  child: const Text('Remove'),
                ),
            ],
          ),
        ),
      if (room != null)
        Text('${room.members.length} of $jamMaxMembers participants'),
      if (jam.host)
        Row(
          children: [
            const Expanded(child: Text('Let guests control playback')),
            CupertinoSwitch(
              value: jam.guestControls,
              onChanged: jam.busy || jam.connection != JamConnection.connected
                  ? null
                  : jam.setGuestControls,
            ),
          ],
        ),
      const SizedBox(height: 16),
      Text(
        currentTrack == null ? 'No track cued' : currentTrack.title,
        style: CupertinoTheme.of(context).textTheme.navTitleTextStyle,
      ),
      if (currentTrack?.artist case final artist?) Text(artist),
      if (next != null)
        Text(
          room?.entry(next.entryId)?.id == currentTrack?.id
              ? 'Playback change scheduled'
              : 'Up next: ${room?.entry(next.entryId)?.title ?? next.videoId}',
        ),
      if (local != null) Text(local),
      if (jam.guestDiagnostic case final diagnostic?) Text(diagnostic),
      if (jam.locallySuspended)
        CupertinoButton(
          onPressed: jam.resumeLocally,
          child: const Text('Resume on this device'),
        ),
      if (jam.host || jam.guestControls) ...[
        Wrap(
          children: [
            CupertinoButton(
              onPressed: jam.controlsPlayback
                  ? () => jam.intent(JamAction.play)
                  : null,
              child: const Text('Play'),
            ),
            CupertinoButton(
              onPressed: jam.controlsPlayback
                  ? () => jam.intent(JamAction.pause)
                  : null,
              child: const Text('Pause'),
            ),
            CupertinoButton(
              onPressed: jam.controlsPlayback
                  ? () => jam.intent(JamAction.next)
                  : null,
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
                enabled: jam.controlsPlayback,
              ),
            ),
            CupertinoButton(
              onPressed: jam.controlsPlayback
                  ? () {
                      final seconds = double.tryParse(_position.text);
                      if (seconds == null ||
                          !seconds.isFinite ||
                          seconds < 0 ||
                          seconds > 7200) {
                        _setNotice(
                          'Enter a position between 0 and 7200 seconds.',
                        );
                        return;
                      }
                      jam.intent(
                        JamAction.seek,
                        position: Duration(
                          milliseconds: (seconds * 1000).round(),
                        ),
                      );
                    }
                  : null,
              child: const Text('Seek'),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      Text(
        'Queue',
        style: CupertinoTheme.of(context).textTheme.navTitleTextStyle,
      ),
      if (room?.queue.isEmpty ?? true)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Browse YouTube Music to add a track.'),
        ),
      for (final entry in room?.queue ?? const <JamEntry>[])
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            entry.artist == null
                ? entry.title
                : '${entry.title} · ${entry.artist}',
          ),
        ),
      const SizedBox(height: 12),
      if (jam.seatFree)
        Wrap(
          children: [
            CupertinoButton(
              onPressed: jam.busy ? null : _share,
              child: const Text('Share invite'),
            ),
            CupertinoButton(
              onPressed: jam.busy ? null : () => _share(copy: true),
              child: const Text('Copy invite'),
            ),
            CupertinoButton(
              onPressed: jam.busy ? null : () => _share(rotate: true),
              child: const Text('New invite'),
            ),
          ],
        ),
      CupertinoButton(
        onPressed: jam.busy ? null : _leave,
        child: Text(
          jam.host ? 'End Jam' : 'Leave Jam',
          style: const TextStyle(color: CupertinoColors.systemRed),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoTheme.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: CupertinoPopupSurface(
        child: AnimatedPadding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          duration: const Duration(milliseconds: 180),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 560,
                maxHeight: MediaQuery.sizeOf(context).height * .72,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: ListenableBuilder(
                  listenable: jam,
                  builder: (context, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              jam.joined
                                  ? 'Jam'
                                  : _create
                                  ? 'Start a Jam'
                                  : 'Join a Jam',
                              style: theme.textTheme.navTitleTextStyle,
                            ),
                          ),
                          CupertinoButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Done'),
                          ),
                        ],
                      ),
                      if (jam.joined) ..._room(context) else _lobby(),
                      if ((_notice ?? jam.message) case final message?)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(message),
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
