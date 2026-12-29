import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show Bidi;

import '../../../../app/bootstrap/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../jam/data/jam_chat.dart';
import '../../../jam/data/jam_controller.dart';
import '../../../jam/domain/jam_protocol.dart';
import '../../../jam/presentation/jam_sheet.dart';
import 'album_artwork.dart';
import 'home_surfaces.dart';

class ActiveHomeJamCard extends StatefulWidget {
  const ActiveHomeJamCard({super.key, required this.jam, required this.roomId});

  final JamController jam;
  final String roomId;

  @override
  State<ActiveHomeJamCard> createState() => _ActiveHomeJamCardState();
}

class _ActiveHomeJamCardState extends State<ActiveHomeJamCard> {
  bool _navigating = false;

  Future<void> _open({bool chat = false}) async {
    final jam = widget.jam;
    final roomId = widget.roomId;
    if (_navigating || jam.activeRoomId != roomId) return;
    _navigating = true;
    try {
      if (chat) {
        await showJamChat(context, jam, activeRoomId: roomId);
      } else {
        await showJamSheet(context, jam, activeRoomId: roomId);
      }
    } finally {
      _navigating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final jam = widget.jam;
    final room = jam.snapshot;
    final anchor = jam.playbackAnchor;
    final current = anchor == null
        ? room?.current
        : room?.entry(anchor.entryId);
    final accent = homeActionColor(context);
    final secondary = homeSecondaryColor(context);
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return Padding(
      padding: AppSpacing.horizontalLg,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: accent.withValues(alpha: dark ? .08 : .035),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: .24)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                child: _JamHeader(
                  room: room,
                  host: jam.host,
                  connection: jam.connection,
                  accent: accent,
                  onOpen: _open,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                child: Column(
                  children: [
                    _TimelineSlot(
                      first: true,
                      marker: accent,
                      connector: secondary.withValues(alpha: .48),
                      child: _CurrentSong(
                        entry: current,
                        anchor: anchor,
                        localEntryId: jam.localPlaybackEntryId,
                        live: jam.connection == JamConnection.connected,
                        suspended: jam.locallySuspended,
                        loading: room == null,
                      ),
                    ),
                    _TimelineSlot(
                      first: false,
                      marker: secondary.withValues(alpha: .7),
                      connector: secondary.withValues(alpha: .48),
                      child: _SongDetails(
                        entry: room?.nextEntry(anchor),
                        label: 'Up next',
                        emptyTitle: 'No songs queued',
                        loading: room == null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              _ChatStrip(jam: jam, onOpen: () => _open(chat: true)),
            ],
          ),
        ),
      ),
    );
  }
}

class _JamHeader extends StatelessWidget {
  const _JamHeader({
    required this.room,
    required this.host,
    required this.connection,
    required this.accent,
    required this.onOpen,
  });

  final JamSnapshot? room;
  final bool host;
  final JamConnection connection;
  final Color accent;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final role = host ? 'Hosting' : 'Joined';
    final count = room?.members.length;
    final status = switch (connection) {
      JamConnection.connected => null,
      JamConnection.connecting => 'Connecting to Jam…',
      JamConnection.reconnecting => 'Reconnecting to Jam…',
      JamConnection.offline => 'Jam connection is offline',
    };
    final detailStyle = TextStyle(
      fontSize: 14,
      height: 1.15,
      color: homeSecondaryColor(context),
    );
    final summary = Row(
      children: [
        ExcludeSemantics(
          child: Icon(CupertinoIcons.waveform, size: 30, color: accent),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Musii Jam',
                  style: TextStyle(
                    fontSize: 21,
                    height: 1.1,
                    letterSpacing: -.5,
                    fontWeight: FontWeight.w700,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
              ),
              if (count != null)
                Text(
                  '$role · $count listening',
                  semanticsLabel:
                      '$role, $count ${count == 1 ? 'participant' : 'participants'} listening',
                  style: detailStyle,
                ),
              if (status != null)
                Semantics(
                  liveRegion: true,
                  child: Text(status, style: detailStyle),
                ),
            ],
          ),
        ),
      ],
    );

    final button = CupertinoButton(
      minimumSize: const Size.square(44),
      padding: EdgeInsets.zero,
      onPressed: onOpen,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.circular),
          color: accent.withValues(alpha: .11),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Open Jam',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              _ForwardChevron(color: accent),
            ],
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final textSize = MediaQuery.textScalerOf(context).scale(14);
        if (constraints.maxWidth >= 100 + 10.5 * textSize) {
          return Row(
            children: [
              Expanded(child: summary),
              const SizedBox(width: AppSpacing.xxs),
              button,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            summary,
            Align(alignment: AlignmentDirectional.centerEnd, child: button),
          ],
        );
      },
    );
  }
}

class _TimelineSlot extends StatelessWidget {
  const _TimelineSlot({
    required this.first,
    required this.marker,
    required this.connector,
    required this.child,
  });

  final bool first;
  final Color marker;
  final Color connector;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(32, 4, 0, 4),
        child: child,
      ),
      PositionedDirectional(
        start: 1,
        top: 0,
        bottom: 0,
        width: 20,
        child: CustomPaint(
          painter: _TimelineMarker(
            first: first,
            marker: marker,
            connector: connector,
          ),
        ),
      ),
    ],
  );
}

class _TimelineMarker extends CustomPainter {
  const _TimelineMarker({
    required this.first,
    required this.marker,
    required this.connector,
  });

  final bool first;
  final Color marker;
  final Color connector;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final line = Paint()
      ..color = connector
      ..strokeWidth = 1;
    canvas.drawLine(
      center.translate(0, first ? 8 : -8),
      Offset(center.dx, first ? size.height : 0),
      line,
    );
    canvas.drawCircle(
      center,
      first ? 6 : 5,
      Paint()
        ..color = marker
        ..strokeWidth = 1.5
        ..style = first ? PaintingStyle.fill : PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_TimelineMarker oldDelegate) =>
      first != oldDelegate.first ||
      marker != oldDelegate.marker ||
      connector != oldDelegate.connector;
}

class _CurrentSong extends ConsumerWidget {
  const _CurrentSong({
    required this.entry,
    required this.anchor,
    required this.localEntryId,
    required this.live,
    required this.suspended,
    required this.loading,
  });

  final JamEntry? entry;
  final JamAnchor? anchor;
  final String? localEntryId;
  final bool live;
  final bool suspended;
  final bool loading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = entry;
    final player = song == null
        ? null
        : ref.watch(
            playerStateProvider.select((value) {
              final state = value.value;
              final track = state?.currentTrack;
              if (track?.youtubeVideoId != song.videoId || state == null) {
                return null;
              }
              final buffering = state.isBuffering || state.isLoadingTrack;
              return (
                artworkPath: track?.artworkPath,
                artworkUrl: track?.artworkUrl,
                buffering: buffering,
                failed: state.hasLoadError,
                playing:
                    state.isPlaying &&
                    !buffering &&
                    !state.hasLoadError &&
                    (state.duration == Duration.zero ||
                        state.position < state.duration),
              );
            }),
          );
    final roomPlaying = anchor?.playing == true;
    final matchingEntry = song != null && song.id == localEntryId;
    final playing =
        live &&
        roomPlaying &&
        matchingEntry &&
        !suspended &&
        player?.playing == true;
    final ended = anchor != null && anchor!.positionMs >= anchor!.durationMs;
    final label = switch ((song != null, live, roomPlaying, suspended)) {
      (false, _, _, _) => 'Now playing',
      (_, _, false, _) when ended => 'Playback ended',
      (_, _, false, _) => 'Paused',
      (_, true, true, true) => 'Paused on this device',
      (_, true, true, _) when matchingEntry && player?.buffering == true =>
        'Buffering…',
      (_, true, true, _) when matchingEntry && player?.failed == true =>
        'Playback unavailable',
      _ => 'Now playing',
    };
    return _SongDetails(
      entry: song,
      label: label,
      emptyTitle: 'Nothing playing',
      loading: loading,
      emphasized: true,
      artworkPath: player?.artworkPath,
      artworkUrl: player?.artworkUrl,
      trailing: song == null
          ? null
          : _PlaybackWaveform(
              playing: playing,
              paused: !roomPlaying && !ended || suspended && live,
            ),
    );
  }
}

class _SongDetails extends StatelessWidget {
  const _SongDetails({
    required this.entry,
    required this.label,
    required this.emptyTitle,
    required this.loading,
    this.emphasized = false,
    this.artworkPath,
    this.artworkUrl,
    this.trailing,
  });

  final JamEntry? entry;
  final String label;
  final String emptyTitle;
  final bool loading;
  final bool emphasized;
  final String? artworkPath;
  final String? artworkUrl;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    const artworkSize = 54.0;
    final accent = homeActionColor(context);
    final secondary = homeSecondaryColor(context);
    final primary = CupertinoColors.label.resolveFrom(context);
    final song = entry;
    final title = song == null
        ? (loading ? 'Loading song…' : emptyTitle)
        : song.title.trim().isEmpty
        ? 'Unknown title'
        : song.title.trim();
    final artist = song?.artist?.trim() ?? '';
    return Row(
      children: [
        ExcludeSemantics(
          child: song == null
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: .045),
                    borderRadius: AppRadii.smallRadius,
                  ),
                  child: SizedBox.square(
                    dimension: artworkSize,
                    child: Center(
                      child: loading
                          ? const SizedBox.shrink()
                          : Icon(
                              emphasized
                                  ? CupertinoIcons.music_note
                                  : CupertinoIcons.music_note_list,
                              size: 20,
                              color: secondary,
                            ),
                    ),
                  ),
                )
              : AlbumArtwork(
                  size: artworkSize,
                  borderRadius: 10,
                  artworkPath: artworkPath,
                  artworkUrl: artworkUrl ?? song.thumbnailUrl,
                  title: title,
                  artist: artist,
                  showPlaceholderWhileLoading: true,
                ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _JamText(label, color: secondary, fontSize: 12),
              _JamText(
                title,
                color: song == null ? secondary : primary,
                fontSize: emphasized ? 16 : 15,
                weight: emphasized ? FontWeight.w700 : FontWeight.w600,
              ),
              if (artist.isNotEmpty)
                _JamText(artist, color: secondary, fontSize: 13),
            ],
          ),
        ),
        if (trailing case final widget?)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.xxs),
            child: IconTheme(
              data: IconThemeData(color: accent, size: 23),
              child: widget,
            ),
          ),
      ],
    );
  }
}

class _PlaybackWaveform extends StatelessWidget {
  const _PlaybackWaveform({required this.playing, required this.paused});

  final bool playing;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      paused ? CupertinoIcons.pause_fill : CupertinoIcons.waveform,
      color: playing ? null : homeSecondaryColor(context),
      semanticLabel: playing ? 'Playing on this device' : null,
    );
    if (!playing || MediaQuery.disableAnimationsOf(context)) return icon;
    return RepaintBoundary(child: _WaveformPulse(child: icon));
  }
}

class _WaveformPulse extends StatefulWidget {
  const _WaveformPulse({required this.child});

  final Widget child;

  @override
  State<_WaveformPulse> createState() => _WaveformPulseState();
}

class _WaveformPulseState extends State<_WaveformPulse>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    lowerBound: .66,
    upperBound: 1,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pulse,
    child: widget.child,
    builder: (context, child) =>
        Transform.scale(scaleY: _pulse.value, child: child),
  );
}

class _ChatStrip extends StatelessWidget {
  const _ChatStrip({required this.jam, required this.onOpen});

  final JamController jam;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final chat = jam.chat;
    return ListenableBuilder(
      listenable: Listenable.merge([chat, jam.profiles]),
      builder: (context, _) {
        final message = chat.latestMessage;
        final count = chat.unreadCount;
        final name = message == null
            ? ''
            : _singleLine(
                jam.profiles.value[message.senderId]?.name ??
                    jam.snapshot?.members
                        .where((member) => member.id == message.senderId)
                        .firstOrNull
                        ?.name ??
                    message.senderName,
              );
        final body = message == null
            ? switch (chat.state) {
                JamChatState.loading => 'Loading chat…',
                JamChatState.reconnecting => 'Reconnecting chat…',
                JamChatState.unavailable => 'Chat unavailable',
                JamChatState.ready => 'No messages yet',
              }
            : _singleLine(message.body);
        final details = message == null ? body : '$name says ${message.body}';
        final unread = count == 0
            ? ''
            : '. $count unread ${count == 1 ? 'message' : 'messages'}';
        final accent = homeActionColor(context);
        final label = CupertinoColors.label.resolveFrom(context);
        final textColor = message == null ? homeSecondaryColor(context) : label;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: accent.withValues(alpha: .075),
            borderRadius: AppRadii.cardRadius,
          ),
          child: CupertinoButton(
            minimumSize: const Size.square(44),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            onPressed: chat.active ? onOpen : null,
            child: Semantics(
              label: 'Open Jam chat. $details$unread',
              excludeSemantics: true,
              child: Row(
                children: [
                  if (message != null)
                    JamMemberAvatar(
                      jam: jam,
                      memberId: message.senderId,
                      name: name,
                      color: accent,
                      size: 30,
                    )
                  else
                    SizedBox.square(
                      dimension: 30,
                      child: Icon(
                        CupertinoIcons.chat_bubble,
                        color: accent,
                        size: 18,
                      ),
                    ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => Row(
                        children: [
                          if (message != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 5),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * .4,
                                ),
                                child: _JamText(
                                  '$name:',
                                  color: label,
                                  fontSize: 14,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                          Expanded(
                            child: _JamText(
                              body,
                              color: textColor,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  if (count > 0)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 5),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppRadii.circular,
                          ),
                          color: accent.withValues(alpha: .13),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          child: _JamText(
                            count > 99 ? '99+' : '$count',
                            color: accent,
                            fontSize: 12,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  _ForwardChevron(color: accent),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

String _singleLine(String text) =>
    text.replaceAll(RegExp(r'[\r\n\t\u0085\u2028\u2029]+'), ' ').trim();

class _JamText extends StatelessWidget {
  const _JamText(
    this.text, {
    required this.color,
    required this.fontSize,
    this.weight = FontWeight.w400,
  });

  final String text;
  final Color color;
  final double fontSize;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textDirection: Bidi.detectRtlDirectionality(text)
        ? TextDirection.rtl
        : TextDirection.ltr,
    textAlign: Directionality.of(context) == TextDirection.ltr
        ? TextAlign.left
        : TextAlign.right,
    style: TextStyle(
      color: color,
      fontSize: fontSize,
      fontWeight: weight,
      height: 1.15,
    ),
  );
}

class _ForwardChevron extends StatelessWidget {
  const _ForwardChevron({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Icon(
    Directionality.of(context) == TextDirection.ltr
        ? CupertinoIcons.chevron_forward
        : CupertinoIcons.chevron_back,
    size: 14,
    color: color,
  );
}
