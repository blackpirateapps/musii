import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' show LinearProgressIndicator;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/bootstrap/providers.dart';
import '../../cache/presentation/track_title.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/widgets/cupertino_modal_sheet.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../library/presentation/widgets/album_artwork.dart';
import '../../library/presentation/widgets/track_overflow_sheet.dart';
import '../../musii_profile/domain/musii_profile.dart';
import '../../musii_profile/presentation/musii_avatar.dart';
import '../../musii_profile/presentation/musii_profile_form.dart';
import '../../playback/domain/entities/playback_state.dart';
import '../../playback/presentation/widgets/sleep_timer_sheet.dart';
import '../../youtube_music/domain/youtube_music_collection.dart';
import '../../youtube_music/presentation/youtube_music_search_provider.dart';
import '../data/jam_chat.dart';
import '../data/jam_controller.dart';
import '../data/jam_media.dart';
import '../data/jam_reactions.dart';
import '../domain/jam_protocol.dart';
import 'jam_providers.dart';
import 'jam_moment_sheet.dart';
import '../domain/jam_moment.dart';

part 'jam_queue.dart';
part 'jam_invite_sheet.dart';
part 'jam_setup_sheet.dart';
part 'jam_chat_sheet.dart';
part 'jam_chat_photos.dart';
part 'jam_chat_preview.dart';
part 'jam_song_turn.dart';
part 'jam_song_reactions.dart';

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
  bool fromNowPlaying = false,
  String? activeRoomId,
}) async {
  if (activeRoomId != null && controller.activeRoomId != activeRoomId) return;
  if (_openJamSheets[controller] case final open?) {
    if (invite == null) return;
    await open;
    if (!context.mounted) return;
    return showJamSheet(
      context,
      controller,
      invite: invite,
      fromNowPlaying: fromNowPlaying,
      activeRoomId: activeRoomId,
    );
  }
  final showSheet = fromNowPlaying
      ? showCupertinoModalSheet
      : showCupertinoModalPopup<void>;
  final sheet = showSheet(
    context: context,
    barrierColor: const Color(0x4D000000),
    semanticsDismissible: true,
    builder: (_) => _JamSheet(
      controller: controller,
      create: create,
      invite: invite,
      activeRoomId: activeRoomId,
    ),
  );
  _openJamSheets[controller] = sheet;
  try {
    await sheet;
  } finally {
    _openJamSheets[controller] = null;
  }
}

class _JamSurface extends StatelessWidget {
  const _JamSurface({required this.child, this.light = false});

  final Widget child;
  final bool light;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(28));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: CupertinoColors.transparent,
        systemNavigationBarIconBrightness: light
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: ColoredBox(
            color: light ? const Color(0xF5FEF7FA) : const Color(0xD5252023),
            child: Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: light
                      ? const Color(0x40897A81)
                      : const Color(0x33DDC0C8),
                ),
              ),
              decoration: light
                  ? null
                  : const BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(-0.16, 0.24),
                        radius: 1.05,
                        colors: [Color(0x32502B33), Color(0x0D3F1828)],
                      ),
                    ),
              child: DecoratedBox(
                decoration: light
                    ? const BoxDecoration()
                    : const BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(.04, -1.1),
                          radius: .56,
                          colors: [Color(0x80693C25), Color(0x00653E32)],
                        ),
                      ),
                child: DefaultTextStyle(
                  style: light
                      ? _bodyStyle.copyWith(color: const Color(0xFF2A2025))
                      : _bodyStyle,
                  child: child,
                ),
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
    required this.jam,
    required this.members,
    required this.isHost,
    required this.guestControls,
    required this.onGuestControlsChanged,
    required this.onRemoveGuest,
    required this.turnHolder,
    required this.songTurnAction,
    required this.reactions,
  });

  final JamController jam;
  final List<JamMember> members;
  final bool isHost;
  final bool guestControls;
  final ValueChanged<bool>? onGuestControlsChanged;
  final ValueChanged<JamMember>? onRemoveGuest;
  final String? turnHolder;
  final Widget? songTurnAction;
  final JamReactions? reactions;

  static const _colors = [
    Color(0xFF6B4056),
    Color(0xFF726039),
    Color(0xFF4D6270),
    Color(0xFF4F6446),
    Color(0xFF6A5678),
  ];

  Widget _participantTile(JamMember member, Color color) => ListenableBuilder(
    listenable: jam.profiles,
    builder: (_, _) => _participantTileContent(member, color),
  );

  Widget _participantTileContent(JamMember member, Color color) {
    final name = jam.profiles.value[member.id]?.name ?? member.name;
    final role = member.host ? 'Host' : 'Guest';
    final presence = member.connected ? '' : ', reconnecting';
    final holdsTurn = member.id == turnHolder;
    final tile = Semantics(
      label: '$name, $role$presence${holdsTurn ? ', turn to pick' : ''}',
      excludeSemantics: true,
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              JamMemberAvatar(
                jam: jam,
                memberId: member.id,
                name: name,
                color: color,
              ),
              if (reactions case final reactions?)
                Positioned(
                  right: -3,
                  bottom: -2,
                  child: _ReactionFlash(
                    reactions: reactions,
                    memberId: member.id,
                  ),
                ),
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
                  name,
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

class JamMemberAvatar extends StatelessWidget {
  const JamMemberAvatar({
    super.key,
    required this.jam,
    required this.memberId,
    required this.name,
    required this.color,
    this.size = 40,
  });

  final JamController jam;
  final String memberId;
  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: jam.profiles,
    builder: (_, _) {
      final profile = jam.profiles.value[memberId]?.profile;
      final room = jam.roomId;
      final credential = jam.roomCredential;
      return MusiiAvatar(
        displayName: name,
        profile: profile,
        size: size,
        legacyColor: color,
        image: profile?.hasAvatar == true && room != null && credential != null
            ? jam.transport.baseUrl.replace(path: profile!.avatarPath)
            : null,
        headers: {
          'X-Musii-Room': ?room,
          if (credential != null) 'Authorization': 'Bearer $credential',
        },
      );
    },
  );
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
