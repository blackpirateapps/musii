import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:unorm_dart/unorm_dart.dart' as unicode;

import '../../library/domain/entities/music_entities.dart';
import '../../playback/domain/entities/playback_state.dart';

const jamProtocol = 'musii-jam.v1';
const jamMessageBytes = 8192;
const jamImageMaxBytes = 2000000;
const jamImageMaxSide = 1600;
const jamSnapshotBytes = 256 * 1024;
const jamMaxMembers = 5;
const jamMaxQueueEntries = 50;
const jamMaxLargeQueueEntries = 200;
const jamDriftToleranceMs = 5000;
final _roomId = RegExp(r'^[A-Za-z0-9_-]{22}$');
final _opaque = RegExp(r'^[A-Za-z0-9_-]{43}$');
final _videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');
final _controls = RegExp(r'[\x00-\x1f\x7f-\x9f]');
final _random = Random.secure();

String jamId() => base64Url
    .encode(List.generate(16, (_) => _random.nextInt(256)))
    .replaceAll('=', '');

final Uri? jamBaseUrl = parseJamBaseUrl(
  const String.fromEnvironment('MUSII_JAM_BASE_URL'),
);

Uri? parseJamBaseUrl(String value) {
  final url = Uri.tryParse(value);
  if (url == null ||
      !url.hasAuthority ||
      url.host.isEmpty ||
      url.userInfo.isNotEmpty ||
      url.hasQuery ||
      url.hasFragment ||
      (url.path.isNotEmpty && url.path != '/')) {
    return null;
  }
  if (url.scheme != 'https' && !(kDebugMode && url.scheme == 'http')) {
    return null;
  }
  return url;
}

String? normalizeJamName(String value) {
  if (_controls.hasMatch(value)) return null;
  final name = unicode.nfc(value.trim());
  if (name.isEmpty || name.runes.length > 24 || utf8.encode(name).length > 96) {
    return null;
  }
  return name;
}

typedef JamJson = Map<String, dynamic>;

enum JamInviteKind { temporary, permanent }

class JamInvite {
  const JamInvite(this.roomId, this.secret);

  final String roomId;
  final String secret;

  static JamInvite? parse(String raw, Uri baseUrl) {
    final url = Uri.tryParse(raw.trim());
    if (url == null ||
        !url.hasAuthority ||
        url.userInfo.isNotEmpty ||
        url.scheme != baseUrl.scheme ||
        url.origin != baseUrl.origin ||
        url.path != '/join') {
      return null;
    }
    try {
      final fields = Uri.splitQueryString(url.fragment);
      final roomId = fields['room'] ?? '';
      final invite = fields['invite'] ?? '';
      return _roomId.hasMatch(roomId) && _opaque.hasMatch(invite)
          ? JamInvite(roomId, invite)
          : null;
    } on FormatException {
      return null;
    }
  }
}

enum JamAction {
  enqueue,
  playTrack,
  playCollection,
  enqueueCollection,
  enqueueNext,
  appendCollection,
  finishCollection,
  play,
  pause,
  seek,
  next,
  previous,
  setShuffle,
  setRepeat,
  playNow,
  playNext,
  removeEntry,
  moveEntry,
  clearUpNext,
  giveTurn,
  endTurn,
  passTurn,
  pickTurn,
  setSleepTimer,
  cancelSleepTimer,
  songMoment;

  bool get isSongTurn => switch (this) {
    giveTurn || endTurn || passTurn || pickTurn => true,
    _ => false,
  };

  bool get isSleepTimer => this == setSleepTimer || this == cancelSleepTimer;
  bool get isPlaybackMode => this == setShuffle || this == setRepeat;

  bool get isCollection =>
      this == playCollection ||
      this == enqueueCollection ||
      this == enqueueNext ||
      this == appendCollection;

  bool get usesPlaybackRevision =>
      !isSongTurn &&
      !isSleepTimer &&
      this != enqueue &&
      this != enqueueCollection &&
      this != enqueueNext &&
      this != appendCollection &&
      this != finishCollection &&
      this != playNext &&
      this != removeEntry &&
      this != moveEntry &&
      this != clearUpNext;
}

enum JamConnection { connecting, connected, reconnecting, offline }

abstract interface class JamPlaybackDelegate {
  bool get controlsPlayback;
  bool get supportsPlaybackModes;
  bool get locallySuspended;
  bool get canRetryLocalPlayback;
  bool get shuffleMode;
  AudioRepeatMode get repeatMode;
  void setPlaybackMode({bool? shuffle, AudioRepeatMode? repeat});
  void intent(JamAction action, {Duration? position, Track? track});
  Future<void> playCollection(List<Track> tracks);
  Future<void> enqueueCollection(List<Track> tracks, {bool next = false});
  void suspendLocally();
  void playbackReady({bool reloaded = false});
  void playbackBuffering();
  void playbackFailed();
}

typedef JamCredit = ({String memberId, String name});
typedef JamSongTurn = ({String id, String memberId});

class JamEntry {
  const JamEntry({
    required this.id,
    required this.videoId,
    required this.title,
    required this.durationMs,
    this.artist,
    this.addedBy,
    this.pickedBy,
    this.automatic = false,
    this.initialPositionMs = 0,
  });

  factory JamEntry.fromJson(JamJson data) => JamEntry(
    id: data['entryId'] as String,
    videoId: data['videoId'] as String,
    title: (data['title'] as String?) ?? 'Unknown title',
    durationMs: data['durationMs'] as int,
    artist: data['artist'] as String?,
    addedBy: _credit(data['addedBy']),
    pickedBy: _credit(data['pickedBy']),
    automatic: data['addedBy'] == 'system',
    initialPositionMs: data['initialPositionMs'] as int? ?? 0,
  );

  final String id;
  final String videoId;
  final String title;
  final int durationMs;
  final String? artist;
  final JamCredit? addedBy;
  final JamCredit? pickedBy;
  final bool automatic;
  final int initialPositionMs;

  String get thumbnailUrl => 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg';

  static JamCredit? _credit(Object? value) => value is JamJson
      ? (
          memberId: value['memberId'] as String,
          name: value['displayName'] as String,
        )
      : null;

  List<String> get credits => [
    automatic
        ? 'Added automatically'
        : 'Added by ${addedBy?.name ?? 'unknown'}',
    if (pickedBy case final picker? when picker.memberId != addedBy?.memberId)
      'Picked by ${picker.name}',
  ];

  static bool canPick(Track track) =>
      _videoId.hasMatch(track.youtubeVideoId ?? '') &&
      track.title.trim().isNotEmpty &&
      track.durationMs >= 0 &&
      track.durationMs <= 7200000;

  Track toTrack() => Track(
    id: 'youtube_$videoId',
    sourceId: 'source_youtube_music',
    youtubeVideoId: videoId,
    title: title,
    artistName: artist,
    normalizedTitle: title.toLowerCase(),
    durationMs: durationMs,
  );

  static Track trackFromPayload(JamJson data) {
    final videoId = data['videoId'] as String;
    final title = data['title'] as String;
    return Track(
      id: 'youtube_$videoId',
      sourceId: 'source_youtube_music',
      youtubeVideoId: videoId,
      title: title,
      artistName: data['artist'] as String?,
      normalizedTitle: title.toLowerCase(),
      durationMs: data['durationMs'] as int,
      artworkUrl: 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
    );
  }

  static JamJson? trackPayload(
    Track? track, {
    int? durationMs,
    bool allowUnknownDuration = false,
  }) {
    final videoId = track?.youtubeVideoId;
    final duration = durationMs ?? track?.durationMs ?? 0;
    if (track == null ||
        videoId == null ||
        !_videoId.hasMatch(videoId) ||
        duration < (allowUnknownDuration ? 0 : 1) ||
        duration > 7200000) {
      return null;
    }

    String label(String value, int points, int bytes) {
      final runes = <int>[];
      var size = 0;
      for (final rune
          in unicode.nfc(value.replaceAll(_controls, ' ').trim()).runes) {
        size += utf8.encode(String.fromCharCode(rune)).length;
        if (runes.length >= points || size > bytes) break;
        runes.add(rune);
      }
      return String.fromCharCodes(runes).trim();
    }

    final title = label(track.title, 100, 200);
    final artist = label(track.artistName ?? '', 70, 120);
    if (title.isEmpty) return null;
    return {
      'videoId': videoId,
      'title': title,
      if (artist.isNotEmpty) 'artist': artist,
      'durationMs': duration,
    };
  }
}

class JamAnchor {
  JamAnchor.fromJson(JamJson data)
    : id = data['transitionId'] as String,
      positionSyncId =
          (data['positionSyncId'] ?? data['transitionId']) as String,
      entryId = data['entryId'] as String,
      videoId = data['videoId'] as String,
      positionMs = data['positionMs'] as int,
      effectiveAtMs = data['effectiveAtServerMs'] as int,
      playing = data['playing'] as bool,
      replay = data['replay'] == true,
      durationMs = data['durationMs'] as int;

  final String id;
  final String positionSyncId;
  final String entryId;
  final String videoId;
  final int positionMs;
  final int effectiveAtMs;
  final bool playing;
  final bool replay;
  final int durationMs;

  int project(int serverNow) => min(
    durationMs,
    max(0, positionMs + (playing ? max(0, serverNow - effectiveAtMs) : 0)),
  );
}

class JamMember {
  JamMember.fromJson(JamJson data)
    : id = data['memberId'] as String,
      name = data['displayName'] as String,
      host = data['role'] == 'host',
      connected = data['connected'] as bool,
      supportsSongTurn = data['songTurn'] == true;

  final String id;
  final String name;
  final bool host;
  final bool connected;
  final bool supportsSongTurn;
}

class JamSleepTimer {
  JamSleepTimer.fromJson(JamJson data)
    : memberId = data['memberId'] as String,
      minutes = data['minutes'] as int?,
      entryId = data['entryId'] as String?,
      successorId = data['successorId'] as String?,
      finishingSong = data['finishingSong'] == true,
      finishCurrentSong = data['finishCurrentSong'] != false,
      endsAtMs = data['endsAtServerMs'] as int?,
      pausedRemainingMs = data['remainingMs'] as int?;

  final String memberId;
  final int? minutes;
  final String? entryId;
  final String? successorId;
  final bool finishingSong;
  final bool finishCurrentSong;
  final int? endsAtMs;
  final int? pausedRemainingMs;

  Duration remaining(int now) => Duration(
    milliseconds: max(
      0,
      (endsAtMs == null ? pausedRemainingMs : endsAtMs! - now) ?? 0,
    ),
  );
}

enum JamReaction {
  love('❤️', 'Love'),
  fire('🔥', 'Banger'),
  emotional('😭', 'Emotional'),
  vibing('🎶', 'Vibing'),
  appreciation('👏', 'Appreciation'),
  chill('😴', 'Chill');

  const JamReaction(this.emoji, this.label);
  final String emoji;
  final String label;

  static JamReaction? parse(Object? value) =>
      values.where((reaction) => reaction.name == value).firstOrNull;
}

class JamReactionState {
  JamReactionState.fromJson(JamJson data)
    : roundId = data['roundId'] as String,
      entryId = data['entryId'] as String,
      version = data['version'] as int,
      selected = JamReaction.parse(data['selected']),
      counts = {
        for (final reaction in JamReaction.values)
          if ((data['counts'] as JamJson)[reaction.name] case final int count
              when count > 0 && count <= jamMaxMembers)
            reaction: count,
      };

  final String roundId;
  final String entryId;
  final int version;
  final JamReaction? selected;
  final Map<JamReaction, int> counts;
}

class JamSnapshot {
  JamSnapshot.fromJson(JamJson data)
    : clockEpoch = data['clockEpoch'] as String,
      revision = data['revision'] as int,
      playbackRevision = data['playbackRevision'] as int,
      guestControls = data['guestControls'] == true,
      inviteVersion = (data['inviteVersion'] as int?) ?? 0,
      permanentInviteVersion = data['permanentInviteVersion'] as int?,
      canGoPrevious = data['canGoPrevious'] as bool?,
      supportsPlaybackModes =
          data['shuffle'] is bool && data['repeatMode'] is String,
      shuffleMode = data['shuffle'] == true,
      repeatMode = AudioRepeatMode.fromString(
        data['repeatMode'] as String? ?? 'off',
      ),
      supportsCollectionPlayback = data['collectionPlayback'] == true,
      supportsEnqueueNext = data['enqueueNext'] == true,
      collectionQueueLimit =
          (data['collectionQueueLimit'] as int? ?? jamMaxQueueEntries).clamp(
            jamMaxQueueEntries,
            jamMaxLargeQueueEntries,
          ),
      supportsClearUpNext = data['clearUpNext'] == true,
      supportsChat = data['chat'] == true,
      supportsChatReplies = data['chatReplies'] == true,
      supportsChatActivity = data['chatActivity'] == true,
      supportsChatTyping = data['chatTyping'] == true,
      supportsChatImages = data['chatImages'] == true,
      supportsChatSongs = data['chatSongs'] == true,
      supportsChatSongMoments = data['chatSongMoments'] == true,
      supportsMomentPlaybackOffsets = data['momentPlaybackOffsets'] == true,
      supportsReactions = data['songReactions'] == true,
      reactions = data['songReactions'] == true
          ? _optional(data['songReactionState'], JamReactionState.fromJson)
          : null,
      supportsSleepTimer = data['sleepTimers'] is List,
      sleepTimerFinishesSong = data['sleepTimerFinishesSong'] == true,
      sleepTimerFinishSongOptional =
          data['sleepTimerFinishSongOptional'] == true,
      sleepTimers = ((data['sleepTimers'] as List?) ?? const [])
          .cast<JamJson>()
          .map(JamSleepTimer.fromJson)
          .toList(growable: false),
      supportsSongTurn = data.containsKey('songTurn'),
      songTurnRevision = (data['songTurnRevision'] as int?) ?? 0,
      songTurn = _optional(
        data['songTurn'],
        (turn) => (
          id: turn['assignmentId'] as String,
          memberId: turn['memberId'] as String,
        ),
      ),
      active = _optional(data['active'], JamAnchor.fromJson),
      pending = _optional(data['pending'], JamAnchor.fromJson),
      current = _optional(data['currentTrack'], JamEntry.fromJson),
      queue = (data['queue'] as List)
          .cast<JamJson>()
          .map(JamEntry.fromJson)
          .toList(growable: false),
      members = (data['members'] as List)
          .cast<JamJson>()
          .map(JamMember.fromJson)
          .toList(growable: false);

  final String clockEpoch;
  final int revision;
  final int playbackRevision;
  final bool guestControls;
  final int inviteVersion;
  final int? permanentInviteVersion;
  final bool? canGoPrevious;
  final bool supportsPlaybackModes;
  final bool shuffleMode;
  final AudioRepeatMode repeatMode;
  final bool supportsCollectionPlayback;
  final bool supportsEnqueueNext;
  final int collectionQueueLimit;
  final bool supportsClearUpNext;
  final bool supportsChat;
  final bool supportsChatReplies;
  final bool supportsChatActivity;
  final bool supportsChatTyping;
  final bool supportsChatImages;
  final bool supportsChatSongs;
  final bool supportsChatSongMoments;
  final bool supportsMomentPlaybackOffsets;
  final bool supportsReactions;
  final JamReactionState? reactions;
  final bool supportsSleepTimer;
  final bool sleepTimerFinishesSong;
  final bool sleepTimerFinishSongOptional;
  final List<JamSleepTimer> sleepTimers;
  final bool supportsSongTurn;
  final int songTurnRevision;
  final JamSongTurn? songTurn;
  final JamAnchor? active;
  final JamAnchor? pending;
  final JamEntry? current;
  final List<JamEntry> queue;
  final List<JamMember> members;

  bool get supportsQueueEdits => canGoPrevious != null;
  bool get playing => active?.playing ?? false;
  bool get changingPlayState =>
      pending != null &&
      pending!.positionMs < pending!.durationMs &&
      (pending!.entryId == current?.id || pending!.playing) &&
      pending!.playing != playing;
  bool get canPlay =>
      queue.isNotEmpty ||
      (active != null &&
          (active!.positionMs < active!.durationMs ||
              repeatMode != AudioRepeatMode.off));
  bool get canAdvance =>
      queue.isNotEmpty ||
      (active != null &&
          (active!.playing ||
              active!.positionMs < active!.durationMs ||
              repeatMode == AudioRepeatMode.all));

  static T? _optional<T>(Object? value, T Function(JamJson) parse) =>
      value == null ? null : parse(value as JamJson);

  JamAnchor? anchorAt(int time) {
    final next = pending;
    return next != null && next.effectiveAtMs <= time ? next : active;
  }

  JamEntry? entry(String id) {
    if (current?.id == id) return current;
    return queue.where((entry) => entry.id == id).firstOrNull;
  }

  /// The Worker plays the queue head unless a different entry is scheduled.
  /// A scheduled entry can already be playing before the next snapshot removes
  /// it from the queue.
  JamEntry? nextEntry(JamAnchor? effective) {
    if (pending case final scheduled?
        when scheduled.playing && scheduled.entryId != effective?.entryId) {
      if (entry(scheduled.entryId) case final next?) return next;
    }
    return queue.where((entry) => entry.id != effective?.entryId).firstOrNull;
  }
}

class JamMembership {
  JamMembership.fromJson(JamJson data)
    : roomId = data['roomId'] as String,
      memberId = data['memberId'] as String,
      credential = data['credential'] as String {
    if (!_roomId.hasMatch(roomId) ||
        !_roomId.hasMatch(memberId) ||
        !_opaque.hasMatch(credential)) {
      throw const FormatException('Invalid Jam membership');
    }
  }

  final String roomId;
  final String memberId;
  final String credential;

  JamJson toJson() => {
    'roomId': roomId,
    'memberId': memberId,
    'credential': credential,
  };
}

class JamClock {
  final _probes = <String, int>{};
  final _samples = <({double rtt, double offset})>[];
  String? epoch;
  double? offset;
  double? rtt;

  void reset([String? clockEpoch]) {
    epoch = clockEpoch;
    offset = null;
    rtt = null;
    begin();
  }

  void begin() {
    _probes.clear();
    _samples.clear();
  }

  void probe(String id, int at) => _probes[id] = at;

  void accept(JamJson data, int now) {
    final sent = _probes.remove(data['probeId']);
    if (sent == null || now - sent > 5000) return;
    final nextEpoch = data['clockEpoch'] as String;
    if (nextEpoch != epoch) reset(nextEpoch);
    final received = data['serverReceivedAtMs'] as num;
    final reply = data['serverSentAtMs'] as num;
    final latency = (now - sent - (reply - received)).toDouble();
    final delta = (received - sent + reply - now) / 2;
    if (!latency.isFinite || latency < 0 || !delta.isFinite) return;
    if (offset case final previous? when (previous - delta).abs() > 1500) {
      offset = null;
      rtt = null;
      _samples.clear();
    }
    _samples.add((rtt: latency, offset: delta));
    if (_samples.length < 3) return;
    final best = (_samples.toList()..sort((a, b) => a.rtt.compareTo(b.rtt)))
        .take(3)
        .toList();
    rtt = best[1].rtt;
    offset = (best.map((sample) => sample.offset).toList()..sort())[1];
  }

  int? serverNow(int now) => offset == null ? null : (now + offset!).round();
}

String jamStatusMessage(String? code) => switch (code) {
  'MOMENT_EXPIRED' => 'This moment has expired.',
  'MOMENT_UNAVAILABLE' => 'This recording is unavailable at that timestamp.',
  'ROOM_ENDED' => 'The Jam ended.',
  'HOST_LEFT' => 'The host ended the Jam.',
  'SLEEP_JAM_ENDED' => 'The host’s sleep timer ended the Jam.',
  'SLEEP_TIMER_EXPIRED' => 'You left the Jam when your sleep timer ended.',
  'SLEEP_SONG_UNAVAILABLE' => 'Choose a duration or start a song first.',
  'SLEEP_SUCCESSOR_UNAVAILABLE' =>
    'That guest is unavailable. Choose another guest or end the Jam.',
  'HOST_DISCONNECTED' => 'The host could not reconnect. The Jam ended.',
  'ROOM_IDLE' => 'The Jam expired after inactivity.',
  'ROOM_EXPIRED' => 'The Jam reached its six-hour limit.',
  'ROOM_FULL' => 'This Jam already has $jamMaxMembers participants.',
  'INVITE_EXPIRED' =>
    'This invite expired. Ask a participant for a fresh link.',
  'INVALID_CREDENTIAL' => 'Your seat expired.',
  'REMOVED' => 'The host removed you from the Jam.',
  'GUEST_NOT_FOUND' => 'That guest has already left the Jam.',
  'INVALID_NAME' => 'Enter 1–24 characters without control characters.',
  'INVALID_TRACK' => 'This track is unavailable for Jam.',
  'TURN_INVALID_TRACK' =>
    'This song is unavailable for Jam. Choose another song.',
  'TURN_DISABLED' => 'The host turned off guest playback control.',
  'TURN_STALE' => 'The Song Turn changed.',
  'TURN_UNAVAILABLE' => 'That participant is no longer available.',
  'TURN_TRANSITION' => 'Playback is changing. Try again in a moment.',
  'QUEUE_FULL' => 'The Jam queue is full.',
  'QUEUE_METADATA_LIMIT' => 'Track titles and artists reached the queue size limit. Let a queued track start before adding more.',
  'COLLECTION_STOPPED' => 'Adding songs stopped because the Jam queue changed.',
  'QUEUE_EMPTY' => 'Add a YouTube Music track first.',
  'HISTORY_EMPTY' => 'There is no previous song in this Jam.',
  'STALE_QUEUE' => 'The queue changed. Check Up next and try again.',
  'HOST_ONLY' => 'Only the host can do that in this Jam.',
  'RATE_LIMITED' => 'Too many requests. Try again shortly.',
  'STALE_PLAYBACK' => 'Room playback changed. Try again.',
  'RECONNECTING' =>
    'Reconnecting to the Jam. Check the room before trying again.',
  'COMMAND_TIMEOUT' =>
    'The Jam did not confirm the change. Check the room after reconnecting.',
  'COMMAND_PENDING' => 'Wait for the room to confirm the previous action.',
  'INVALID_COMMAND' =>
    'This action is unavailable. Try again after the Jam service is updated.',
  _ => 'The Jam request could not be completed.',
};
