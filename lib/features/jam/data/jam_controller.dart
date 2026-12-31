import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/error/failures.dart';
import '../../../core/storage/secure_credential_store.dart';
import '../../library/domain/entities/music_entities.dart';
import '../../musii_profile/data/musii_account_controller.dart';
import '../../musii_profile/domain/musii_profile.dart';
import '../../playback/data/repositories/playback_repository_impl.dart';
import '../../playback/domain/entities/playback_state.dart';
import '../../youtube_music/data/youtube_music_client.dart';
import '../../youtube_music/data/youtube_music_repository.dart';
import '../domain/jam_protocol.dart';
import '../domain/jam_moment.dart';
import 'jam_chat.dart';
import 'jam_media.dart';
import 'jam_reactions.dart';
import 'jam_transport.dart';

typedef JamPlaybackFeedback = ({String text, bool pending});
typedef _CollectionAck = ({int added, String? error});

class _PlaybackRequest {
  _PlaybackRequest(this.action, this.text, this.startedAt);

  final JamAction action;
  String text;
  final int startedAt;
  String? commandId;
  int? confirmedRevision;
  JamAnchor? anchor;
  Completer<_CollectionAck>? collectionAck;
  List<String> skippedSongs = const [];
}

class JamController extends ChangeNotifier implements JamPlaybackDelegate {
  JamController({
    required this.transport,
    this.account,
    required SecureCredentialStore storage,
    required MusiiAudioHandler audio,
    required YouTubeMusicRepository catalog,
  }) : _storage = storage,
       _audio = audio,
       _catalog = catalog;

  static const _credentialKey = 'musii.jam.membership.v1';
  static const _nameKey = 'musii.jam.displayName';
  static const _maxInFlightCommands = 32;
  final JamTransport transport;
  final MusiiAccountController? account;
  final profiles =
      ValueNotifier<Map<String, ({String name, MusiiProfile? profile})>>(
        const {},
      );
  int _profileVersion = -1;
  ProfileRoomAccess? _profileRoom;

  String? get roomCredential => _membership?.credential;

  void _applyProfiles(JamJson data) {
    final version = data['version'] as int;
    if (version <= _profileVersion) return;
    final members = data['members'] as List<dynamic>;
    if (members.length > jamMaxMembers) return;
    final roster = <String, ({String name, MusiiProfile? profile})>{};
    for (final item in members.cast<JamJson>()) {
      final id = item['memberId'] as String;
      final profile = item['profile'] as JamJson?;
      roster[id] = (
        name: item['displayName'] as String,
        profile: profile == null ? null : MusiiProfile.fromJson(profile),
      );
    }
    _profileVersion = version;
    final previous = profiles.value[_membership?.memberId]?.profile;
    final own = roster[_membership?.memberId]?.profile;
    profiles.value = roster;
    final cached = account?.profile;
    if (cached != null &&
        ((own?.userId == cached.userId &&
                own!.profileRevision > cached.profileRevision) ||
            (previous?.userId == cached.userId && own == null))) {
      unawaited(account?.refresh(force: true));
    }
  }

  JamMediaAccess? get _photoAccess {
    final member = _membership;
    final room = _snapshot;
    if (_finishing || _leaving || member == null || room == null) return null;
    return (member: member, instance: room.clockEpoch);
  }

  late final photos = JamMedia(
    transport: transport,
    access: () => _photoAccess,
    serverTime: () => _chatServerNow,
    recover: () => _disconnected(_attempt),
    revoked: () => unawaited(_finish('Your Jam membership is unavailable.')),
  )..revokedPhoto.addListener(_deleteExpiredPhoto);

  void _deleteExpiredPhoto() {
    if (photos.revokedPhoto.value case final id?) chat.revokePhoto(id);
  }

  late final chat = JamChat(
    send: _sendRoomMessage,
    media: photos,
    recover: () => _disconnected(_attempt),
    serverTime: () => _chatServerNow,
  );
  late final reactions = JamReactions(send: _sendRoomMessage);
  final SecureCredentialStore _storage;
  final MusiiAudioHandler _audio;
  final YouTubeMusicRepository _catalog;
  final _elapsed = Stopwatch()..start();
  final _clock = JamClock();
  ({int server, int wall})? _chatClockSample;
  final _commands = <String, ({JamJson payload, int time, int lastAttempt})>{};
  final _sheetCommands = <String, Completer<String?>>{};
  final _turnCommands = <String, Completer<String?>>{};
  final _playbackRequests = <JamAction, _PlaybackRequest>{};
  ({_PlaybackRequest request, JamJson track})? _waitingSelection;
  String? _catalogNotice;
  Timer? _catalogNoticeTimer;
  List<String> _skippedCollectionSongs = const [];
  String? _transportNotice;
  String? _presentedTurn;
  Future<void>? _saveTurnPresentation;
  JamMembership? _membership;
  JamSnapshot? _snapshot;
  WebSocket? _socket;
  StreamSubscription<dynamic>? _messages;
  Timer? _reconnect;
  Timer? _transition;
  Timer? _maintenance;
  int _session = 0;
  int _attempt = 0;
  int _reconnectMs = 500;
  int _probeRound = 0;
  int _lastProbe = 0;
  int _lastPong = 0;
  int _lastCorrection = -5000;
  int? _bufferStarted;
  bool _connecting = false;
  bool _busy = false;
  bool _updatingRoom = false;
  bool _leaving = false;
  bool _finishing = false;
  bool _disposed = false;
  String? _followingEntry;
  int _followOperation = 0;
  int _trackSelection = 0;
  bool _resync = false;
  bool _localStop = false;
  bool _sleepStopped = false;
  bool _ready = false;
  String? _entry;
  String? _effectiveAnchorId;
  String? _applied;
  String? _appliedPositionSync;
  String? _inviteUrl;
  int _inviteExpires = 0;
  int _inviteVersion = 0;
  String? _message;
  String? _playerMessage;
  String? _guestDiagnostic;
  String? _reportedDurationEntry;
  Track? _soloTrack;
  ({String entryId, Future<YouTubeAudioStream?> result})? _prefetch;
  static const _upcomingCacheCount = 5;
  static const _localAudioUnavailable = 'Could not load audio on this device.';
  List<Track> _cacheQueue = const [];
  String? _cacheCurrentTrackId;
  bool _cachingQueue = false;
  JamConnection _connection = JamConnection.offline;

  bool get joined => _membership != null;
  bool get busy => _busy || _leaving || _updatingRoom;
  bool get host =>
      _snapshot?.members.any((m) => m.id == _membership?.memberId && m.host) ??
      false;
  bool get seatFree =>
      _snapshot != null && _snapshot!.members.length < jamMaxMembers;
  bool get guestControls => _snapshot?.guestControls ?? false;
  @override
  bool get locallySuspended => _localStop || _sleepStopped;
  @override
  bool get controlsPlayback =>
      (host || guestControls) &&
      _connection == JamConnection.connected &&
      !locallySuspended &&
      !_leaving;
  JamSnapshot? get snapshot => _snapshot;
  @override
  bool get shuffleMode => _snapshot?.shuffleMode ?? false;
  @override
  AudioRepeatMode get repeatMode =>
      _snapshot?.repeatMode ?? AudioRepeatMode.off;
  @override
  bool get supportsPlaybackModes => _snapshot?.supportsPlaybackModes == true;
  bool get canChangePlaybackModes =>
      controlsPlayback && supportsPlaybackModes && _sheetCommands.isEmpty;

  @override
  void setPlaybackMode({bool? shuffle, AudioRepeatMode? repeat}) {
    if (!canChangePlaybackModes || (shuffle == null && repeat == null)) return;
    final session = _session;
    unawaited(() async {
      final error = await (shuffle != null
          ? roomCommand(JamAction.setShuffle, data: {'enabled': shuffle})
          : roomCommand(JamAction.setRepeat, data: {'mode': repeat!.value}));
      if (error == null || session != _session) return;
      _transportNotice = jamStatusMessage(error);
      _changed();
    }());
  }

  String? get activeRoomId => _finishing ? null : roomId;
  String? get localPlaybackEntryId => _entry;

  JamAnchor? get playbackAnchor {
    final room = _snapshot;
    if (room == null) return null;
    final now = _serverNow;
    if (now != null) return room.anchorAt(now);
    // A new socket probes the clock again. Keep an already effective
    // transition visible until the room clock becomes available.
    final pending = room.pending;
    return pending != null && pending.id == _effectiveAnchorId
        ? pending
        : room.active;
  }

  JamAnchor? get _localRetryAnchor {
    final now = _serverNow;
    if (now == null ||
        !joined ||
        _leaving ||
        _disposed ||
        locallySuspended ||
        !_audio.currentSnapshot.hasLoadError) {
      return null;
    }
    final anchor = _snapshot?.anchorAt(now);
    return anchor != null &&
            anchor.entryId == _entry &&
            anchor.project(now) < anchor.durationMs
        ? anchor
        : null;
  }

  @override
  bool get canRetryLocalPlayback => _localRetryAnchor != null;

  void retryLocalPlayback() => _applyTimeline(retryLocalAudio: true);

  String? get memberId => _membership?.memberId;
  JamSongTurn? get myTurn {
    final turn = _snapshot?.songTurn;
    return turn != null && turn.memberId == memberId ? turn : null;
  }

  bool claimTurnPrompt(String id) {
    final membership = _membership;
    if (membership == null || myTurn?.id != id || _presentedTurn == id) {
      return false;
    }
    _presentedTurn = id;
    final previousWrite = _saveTurnPresentation;
    _saveTurnPresentation = _persistTurnPresentation(
      membership,
      id,
      previousWrite,
    );
    return true;
  }

  Future<void> _persistTurnPresentation(
    JamMembership membership,
    String id,
    Future<void>? previousWrite,
  ) async {
    await previousWrite;
    if (_membership != membership || _leaving) return;
    try {
      await _storage.write(
        _credentialKey,
        jsonEncode({...membership.toJson(), 'presentedSongTurn': id}),
      );
    } catch (_) {
      // A storage failure still leaves the prompt dismissed in this app session.
    }
  }

  JamConnection get connection => _connection;
  String? get message => _message;
  String? get playerMessage => _playerMessage;
  String? get guestDiagnostic => _guestDiagnostic;
  bool playbackPending(JamAction action) =>
      _playbackRequests.containsKey(action);
  JamPlaybackFeedback? get catalogFeedback => _playbackFeedback(catalog: true);
  List<String>? get skippedCollectionSongs =>
      _skippedCollectionSongs.isEmpty ? null : _skippedCollectionSongs;
  JamPlaybackFeedback? get transportFeedback =>
      _playbackFeedback(catalog: false);

  bool _isCatalogAction(JamAction action) => switch (action) {
    JamAction.playTrack ||
    JamAction.enqueue ||
    JamAction.playCollection ||
    JamAction.enqueueCollection ||
    JamAction.enqueueNext => true,
    _ => false,
  };

  JamPlaybackFeedback? _playbackFeedback({required bool catalog}) {
    final request = _playbackRequests.values
        .where((request) => _isCatalogAction(request.action) == catalog)
        .lastOrNull;
    if (request != null) return (text: request.text, pending: true);
    final notice = catalog ? _catalogNotice : _transportNotice;
    return notice == null ? null : (text: notice, pending: false);
  }

  String? get roomId => _membership?.roomId;
  int get _now => _elapsed.elapsedMilliseconds;
  int? get _serverNow => _clock.serverNow(_now);
  int get _chatServerNow {
    final wall = DateTime.now().millisecondsSinceEpoch;
    final sample = _chatClockSample;
    final synchronized = _serverNow;
    if (sample == null) return synchronized ?? wall;
    // The wall-clock delta also advances while a device clock used for
    // playback probes is suspended. Refresh the anchor on the next pong.
    final elapsed = sample.server + max<int>(0, wall - sample.wall);
    return max(synchronized ?? elapsed, elapsed);
  }

  int get sleepTimerNow => _serverNow ?? DateTime.now().millisecondsSinceEpoch;
  JamSleepTimer? get mySleepTimer => _snapshot?.sleepTimers
      .where((timer) => timer.memberId == memberId)
      .firstOrNull;
  int get positionMs {
    final now = _serverNow;
    return now == null ? 0 : _snapshot?.anchorAt(now)?.project(now) ?? 0;
  }

  Future<String> previousName() async {
    try {
      return await _storage.read(_nameKey) ?? '';
    } catch (_) {
      return '';
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void _report(String? message) {
    _message = message;
    _changed();
  }

  Future<void> restore() async {
    if (busy || joined) return;
    _busy = true;
    try {
      final stored = await _storage.read(_credentialKey);
      if (stored == null || _disposed) return;
      final data = jsonDecode(stored) as JamJson;
      final membership = JamMembership.fromJson(data);
      if (data['presentedSongTurn'] case final String id) _presentedTurn = id;
      await _enter(membership, null);
    } on FormatException {
      await _storage.delete(_credentialKey);
    } catch (_) {
      _report('Could not restore your Jam session.');
    } finally {
      _busy = false;
      _changed();
    }
  }

  Future<bool> create(String name) => _requestMembership(name);
  Future<bool> join(String name, JamInvite invite) =>
      _requestMembership(name, invite: invite);

  Future<bool> _requestMembership(String name, {JamInvite? invite}) async {
    if (busy) return false;
    if (joined) {
      _report('Leave the current Jam before joining another room.');
      return false;
    }
    _busy = true;
    _report(null);
    try {
      if (account case final profileAccount?) await profileAccount.restore();
      if (account?.needsSignIn == true) {
        _report('Sign in to use your Musii profile in this Jam.');
        return false;
      }
      final token = account?.admissionToken;
      final submittedName = token == null
          ? name
          : (account?.profile?.displayName ?? name);
      final normalized = normalizeJamName(submittedName);
      if (normalized == null ||
          (account?.supported == true &&
              token == null &&
              validateProfileName(submittedName) != null)) {
        _report(
          validateProfileName(submittedName) ??
              jamStatusMessage('INVALID_NAME'),
        );
        return false;
      }
      try {
        await _storage.write(_nameKey, normalized);
      } catch (_) {
        // A local preference failure does not prevent room creation.
      }
      final path = invite == null ? '' : '/${invite.roomId}/join';
      final data = invite == null
          ? await _creationPayload(normalized)
          : {'displayName': normalized, 'invite': invite.secret};
      JamJson reply;
      try {
        reply = token == null
            ? await transport.post(path, data: data)
            : await transport.post(path, data: data, accountToken: token);
      } on JamApiError catch (error) {
        if (token == null || error.code != 'PROFILE_ADMISSION_UNAVAILABLE') {
          rethrow;
        }
        // This code is emitted before the admission reaches the room.
        reply = await transport.post(path, data: data);
      }
      if (_disposed) return false;
      final member = JamMembership.fromJson(reply);
      final room = JamSnapshot.fromJson(reply['snapshot'] as JamJson);
      try {
        await _storage.write(_credentialKey, jsonEncode(member.toJson()));
      } catch (_) {
        _report('Room access is saved for this app session only.');
      }
      _inviteUrl = reply['inviteUrl'] as String?;
      _inviteExpires = _now + 29 * 60_000;
      _inviteVersion = room.inviteVersion;
      await _enter(member, room, creating: invite == null);
      return true;
    } catch (error) {
      if (error is JamApiError && error.code == 'SIGN_IN_REQUIRED') {
        unawaited(account?.refresh(force: true));
        _report('Your Musii session has ended. Sign in again.');
      } else if (error is JamApiError && error.code != 'INTERNAL_ERROR') {
        _report(jamStatusMessage(error.code));
      } else if (!joined) {
        _report(
          invite == null
              ? 'Creation could not be confirmed. An unconnected room expires after 60 seconds.'
              : 'Joining could not be confirmed. The guest seat may be held for 60 seconds.',
        );
      }
      return false;
    } finally {
      _busy = false;
      _changed();
    }
  }

  Future<JamJson> _creationPayload(String name) async {
    final upcoming = _audio.currentSnapshot.upNextItems;
    final deadline = _now + 4000;
    final prepared = <String, JamJson>{};
    const batchSize = 8;
    for (
      var start = 0;
      start < upcoming.length && prepared.length < jamMaxQueueEntries;
      start += batchSize
    ) {
      await Future.wait(
        upcoming.skip(start).take(batchSize).map((item) async {
          final payload = await _resolveTrackPayload(item.track, deadline);
          if (payload != null) prepared[item.id] = payload;
        }),
      );
    }

    final playback = _audio.currentSnapshot;
    final current = playback.currentTrack;
    final position = current == null
        ? null
        : _audio.verifiedJamPosition(current);
    final initial = JamEntry.trackPayload(
      current,
      durationMs: current?.durationMs == 0 && position != null
          ? _audio.jamDuration?.inMilliseconds
          : null,
    );
    final queue = <JamJson>[];
    final payload = <String, dynamic>{
      'displayName': name,
      if (initial != null) ...{
        'initialTrack': initial,
        'positionMs': position?.inMilliseconds ?? 0,
        'initialPlaying': position != null && playback.isPlaying,
      },
      'initialQueue': queue,
    };
    for (final item in playback.upNextItems) {
      final track = prepared[item.id] ?? JamEntry.trackPayload(item.track);
      if (track == null) continue;
      queue.add(track);
      if (utf8.encode(jsonEncode(payload)).length > jamMessageBytes) {
        queue.removeLast();
        break;
      }
      if (queue.length == jamMaxQueueEntries) break;
    }
    if (queue.isEmpty) payload.remove('initialQueue');
    return payload;
  }

  Future<void> _enter(
    JamMembership membership,
    JamSnapshot? room, {
    bool creating = false,
  }) async {
    _session++;
    _catalogNoticeTimer?.cancel();
    _catalogNotice = _transportNotice = null;
    _skippedCollectionSongs = const [];
    _membership = membership;
    _profileRoom = ProfileRoomAccess(membership.roomId, membership.credential);
    _profileVersion = -1;
    profiles.value = const {};
    _snapshot = room;
    _clock.reset(room?.clockEpoch);
    _chatClockSample = null;
    _connection = JamConnection.connecting;
    chat.start(membership.memberId);
    _changed();
    try {
      _soloTrack = _audio.currentSnapshot.currentTrack;
      final continued = await _audio.beginJam(
        this,
        createdRoom: creating ? room : null,
      );
      if (room?.active case final anchor? when continued) {
        _entry = anchor.entryId;
        _appliedPositionSync = anchor.positionSyncId;
      }
    } catch (_) {
      _playerMessage = 'The local audio player could not start.';
    }
    if (_disposed) return;
    _maintenance = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
    unawaited(_connect());
  }

  Future<void> _connect() async {
    final member = _membership;
    if (member == null || _connecting || _leaving || _disposed) return;
    _reconnect?.cancel();
    _connecting = true;
    final attempt = ++_attempt;
    _changed();
    try {
      final socket = await transport.connect(member);
      if (_attempt != attempt || !joined || _leaving || _disposed) {
        unawaited(socket.close());
        return;
      }
      _socket = socket;
      _reconnectMs = 500;
      _lastPong = _now;
      _clock.reset(_snapshot?.clockEpoch);
      _messages = socket.listen(
        (data) {
          if (_attempt == attempt) _receive(data);
        },
        onError: (Object _) => _disconnected(attempt),
        onDone: () => _disconnected(attempt),
      );
      _probe();
    } on JamApiError catch (error) {
      if (_attempt != attempt || _leaving) return;
      if (error.code == 'ROOM_ENDED' || error.code == 'INVALID_CREDENTIAL') {
        await _finish(jamStatusMessage(error.code));
      } else {
        _disconnected(attempt);
      }
    } catch (_) {
      if (_attempt == attempt) _disconnected(attempt);
    } finally {
      if (_attempt == attempt) _connecting = false;
    }
  }

  void _disconnected(int attempt) {
    if (_attempt != attempt || !joined || _leaving || _disposed) return;
    _connecting = false;
    _attempt++;
    final socket = _socket;
    _socket = null;
    if (socket != null) unawaited(socket.close());
    unawaited(_messages?.cancel());
    _messages = null;
    _connection = JamConnection.reconnecting;
    chat.disconnect();
    reactions.disconnect();
    _completeSheetCommands('RECONNECTING');
    _failPlaybackRequests(
      'The connection was lost before the Jam action could be confirmed.',
    );
    _audio.updateJamControls();
    _changed();
    _reconnect?.cancel();
    _reconnect = Timer(
      Duration(milliseconds: _reconnectMs),
      () => unawaited(_connect()),
    );
    _reconnectMs = min(_reconnectMs * 2, 8000);
  }

  void onNetworkOrVisibilityChange() {
    account?.networkChanged();
    if (!joined || _leaving) return;
    chat.refreshExpiry();
    if (_socket != null) {
      _resync = true;
      _probe();
    } else {
      unawaited(_connect());
    }
  }

  void _probe() {
    final socket = _socket;
    if (socket == null) return;
    final round = ++_probeRound;
    _lastProbe = _now;
    _clock.begin();
    for (var i = 0; i < 5; i++) {
      Timer(Duration(milliseconds: i * 65), () {
        if (socket != _socket || round != _probeRound) return;
        final id = jamId();
        _clock.probe(id, _now);
        final now = _serverNow;
        final active = now == null ? null : _snapshot?.anchorAt(now);
        _send({
          'type': 'clock_ping',
          'probeId': id,
          if (i == 0 &&
              active != null &&
              _applied == active.id &&
              !_localStop &&
              _audio.jamReady) ...{
            'entryId': active.entryId,
            'transitionId': active.id,
            'positionMs': _audio.jamPosition.inMilliseconds,
          },
        });
      });
    }
  }

  void _send(JamJson message) {
    final socket = _socket;
    if (socket?.readyState != WebSocket.open) return;
    try {
      socket!.add(jsonEncode(message));
    } catch (_) {
      _disconnected(_attempt);
    }
  }

  void _receive(dynamic data) {
    if (data is! String || data.length > jamSnapshotBytes) return;
    final byteLength = utf8.encode(data).length;
    if (byteLength > jamSnapshotBytes) return;
    try {
      final json = jsonDecode(data) as JamJson;
      if (json['type'] != 'room_snapshot' && byteLength > jamMessageBytes) {
        return;
      }
      switch (json['type']) {
        case 'musii_profiles':
          _applyProfiles(json);
        case 'room_snapshot':
          final room = JamSnapshot.fromJson(json);
          if (_snapshot?.clockEpoch == room.clockEpoch &&
              room.revision < (_snapshot?.revision ?? 0)) {
            return;
          }
          if (_clock.epoch != room.clockEpoch) {
            _clock.reset(room.clockEpoch);
            if (_snapshot?.clockEpoch != room.clockEpoch) {
              _chatClockSample = null;
            }
            _resync = true;
            _probe();
          }
          final reconnected = _connection != JamConnection.connected;
          final hadControls = controlsPlayback;
          final modesChanged =
              room.shuffleMode != shuffleMode || room.repeatMode != repeatMode;
          _connection = JamConnection.connected;
          if (room.active?.entryId != _snapshot?.active?.entryId) {
            _guestDiagnostic = null;
          }
          if (room.inviteVersion > _inviteVersion) {
            _inviteVersion = room.inviteVersion;
            _inviteUrl = null;
          }
          _snapshot = room;
          reactions.sync(room, connected: !_leaving);
          if (hadControls != controlsPlayback || modesChanged) {
            _audio.updateJamControls();
          }
          if (reconnected) {
            if (_profileRoom case final access?) account?.attachRoom(access);
            chat.connect(
              supported: room.supportsChat,
              supportsReplies: room.supportsChatReplies,
              supportsActivity: room.supportsChatActivity,
              supportsTyping: room.supportsChatTyping,
              supportsImages: room.supportsChatImages,
              supportsSongs: room.supportsChatSongs,
              supportsMoments: room.supportsChatSongMoments,
            );
            _resync = true;
            _retryCommands();
          } else {
            chat.updateImageCapability(room.supportsChatImages);
          }
          _applyTimeline();
          _settlePlaybackRequests();
          _changed();
        case 'clock_pong':
          final oldOffset = _clock.offset;
          _clock.accept(json, _now);
          if (photos.supported) {
            if (json['serverSentAtMs'] case final num sent
                when json['clockEpoch'] == _snapshot?.clockEpoch) {
              _chatClockSample = (
                server: max(_serverNow ?? sent.round(), sent.round()),
                wall: DateTime.now().millisecondsSinceEpoch,
              );
            }
            chat.refreshExpiry();
          }
          _lastPong = _now;
          if (_clock.offset != oldOffset && oldOffset == null) _resync = true;
          _applyTimeline();
        case 'command_ack':
          final id = json['commandId'] as String?;
          if (id == null) break;
          final error = json['accepted'] == true
              ? null
              : (json['code'] as String?) ?? 'INTERNAL_ERROR';
          final turnCommand = _turnCommands.remove(id);
          final sheetCommand = _sheetCommands.remove(id);
          if (turnCommand != null) {
            _commands.remove(id);
            turnCommand.complete(error);
            _sendWaitingSelection();
            break;
          }
          final wasSubmitted = _commands.remove(id) != null;
          final request = _playbackRequests.values
              .where((request) => request.commandId == id)
              .firstOrNull;
          if (request?.collectionAck case final confirmation?) {
            request!.collectionAck = null;
            request.commandId = null;
            confirmation.complete((
              added: json['addedTracks'] as int? ?? 0,
              error: error,
            ));
            _sendWaitingSelection();
            break;
          }
          if (request != null) {
            if (error != null) {
              _completePlaybackRequest(request, jamStatusMessage(error));
            } else {
              request.confirmedRevision =
                  json['revision'] as int? ?? _snapshot?.revision;
              _settlePlaybackRequests();
            }
          }
          if (sheetCommand != null) {
            sheetCommand.complete(error);
            _changed();
          } else if (wasSubmitted && error != null) {
            _report(jamStatusMessage(error));
          }
          if (wasSubmitted) _sendWaitingSelection();
        case 'playback_diagnostic':
          final duration = json['deltaMs'] as int;
          _guestDiagnostic =
              'Guest player duration differs by ${duration.abs() ~/ 1000}s.';
          _changed();
        case 'room_ended':
          if (!_leaving) {
            unawaited(_finish(jamStatusMessage(json['reason'] as String?)));
          }
        case 'chat_replay' ||
            'chat_message' ||
            'chat_activity' ||
            'chat_typing' ||
            'chat_ack' ||
            'chat_error':
          chat.receive(json);
        case 'song_reaction_state' || 'song_reaction_error':
          reactions.receive(json);
      }
    } catch (_) {
      _report('The Jam service sent an invalid message.');
    }
  }

  bool _sendRoomMessage(JamJson frame) {
    final socket = _socket;
    if (socket?.readyState != WebSocket.open ||
        _connection != JamConnection.connected ||
        _leaving) {
      return false;
    }
    try {
      socket!.add(jsonEncode(frame));
      return true;
    } catch (_) {
      _disconnected(_attempt);
      return false;
    }
  }

  @override
  void intent(JamAction action, {Duration? position, Track? track}) {
    if (action == JamAction.clearUpNext) {
      unawaited(_clearUpNext());
      return;
    }
    unawaited(_submitIntent(action, position: position, track: track));
  }

  Future<void> _clearUpNext() async {
    final session = _session;
    final error = await roomCommand(JamAction.clearUpNext);
    if (error != null && session == _session) _report(jamStatusMessage(error));
  }

  @override
  Future<void> playCollection(
    List<Track> tracks, {
    Future<List<Track>> Function(int remaining)? loadMore,
  }) => _submitCollection(
    tracks,
    action: controlsPlayback
        ? JamAction.playCollection
        : JamAction.enqueueCollection,
    loadMore: loadMore,
  );

  @override
  Future<void> enqueueCollection(List<Track> tracks, {bool next = false}) =>
      _submitCollection(
        tracks,
        action: next ? JamAction.enqueueNext : JamAction.enqueueCollection,
      );

  Future<void> _submitCollection(
    List<Track> tracks, {
    required JamAction action,
    Future<List<Track>> Function(int remaining)? loadMore,
  }) async {
    if (tracks.isEmpty) return;
    final play = action == JamAction.playCollection;
    if (play) _supersedeTrackSelection();
    final selection = _trackSelection;
    final request = _beginPlaybackRequest(action)!;
    final room = _snapshot;
    if (room == null || _connection != JamConnection.connected || _leaving) {
      _completePlaybackRequest(request, jamStatusMessage('RECONNECTING'));
      return;
    }
    if (!room.supportsCollectionPlayback ||
        (action == JamAction.enqueueNext && !room.supportsEnqueueNext)) {
      _completePlaybackRequest(request, jamStatusMessage('INVALID_COMMAND'));
      return;
    }

    // A Play Next batch is inserted atomically so another queue edit cannot
    // split the selected songs or change their relative order.
    final progressive =
        action != JamAction.enqueueNext &&
        room.collectionQueueLimit > jamMaxQueueEntries;
    final roomId = activeRoomId;
    final collectionId = progressive ? jamId() : null;
    final limit = room.collectionQueueLimit + (play ? 1 : 0);
    final songs = List.of(tracks);
    final accepted = <int>{};
    final batch = <(int, JamJson)>[];
    var started = false;
    String? error;
    bool isCurrent() =>
        _playbackRequests[action] == request &&
        (started || !play || selection == _trackSelection);

    void finishImport() {
      if (collectionId == null ||
          !room.supportsChatActivity ||
          activeRoomId != roomId) {
        return;
      }
      _sendRoomMessage(
        _playbackCommand(room, JamAction.finishCollection, {
          'collectionId': collectionId,
        }),
      );
    }

    Future<void> flush() async {
      final reply = await _sendCollectionBatch(
        request,
        started && progressive ? JamAction.appendCollection : action,
        batch.map((item) => item.$2).toList(),
        collectionId,
      );
      if (!isCurrent()) return;
      accepted.addAll(batch.take(reply.added).map((item) => item.$1));
      error = reply.error ?? (reply.added < batch.length ? 'QUEUE_FULL' : null);
      started = started || reply.added > 0;
      batch.clear();
      if (started && error == null) {
        request.text =
            'Added ${accepted.length} of ${songs.length} songs to Jam…';
        _changed();
      }
    }

    String? failureMessage;
    var offset = 0;
    try {
      while (isCurrent() && error == null) {
        await for (final item in _preparePlaylist(songs, offset, isCurrent)) {
          if (!isCurrent()) break;
          if (accepted.length + batch.length >= limit) {
            error = 'QUEUE_FULL';
            break;
          }
          batch.add(item);
          if (progressive && (!started || batch.length == 25)) await flush();
          if (error != null) break;
        }
        if (!isCurrent() || error != null || loadMore == null) break;
        if (accepted.length + batch.length >= limit) {
          error = 'QUEUE_FULL';
          break;
        }
        if (progressive && batch.isNotEmpty) {
          await flush();
          if (!isCurrent() || error != null) break;
        }
        offset = songs.length;
        songs.addAll(await loadMore(limit - accepted.length - batch.length));
        loadMore = null;
      }
    } on AppFailure catch (failure) {
      failureMessage = failure.message;
    } on Exception {
      failureMessage = 'Could not prepare the remaining songs for Jam.';
    }
    if (!isCurrent()) {
      finishImport();
      _completePlaybackRequest(request);
      return;
    }
    if (batch.isNotEmpty && (error == null || error == 'QUEUE_FULL')) {
      final reachedLimit = error == 'QUEUE_FULL';
      await flush();
      if (reachedLimit) error ??= 'QUEUE_FULL';
    }
    finishImport();
    if (!isCurrent()) return;

    if (error == 'COLLECTION_STOPPED') {
      _completePlaybackRequest(request, jamStatusMessage(error));
      return;
    }
    request.skippedSongs = [
      for (final (index, song) in songs.indexed)
        if (!accepted.contains(index)) song.title,
    ];
    final notice =
        failureMessage ?? (error == null ? null : jamStatusMessage(error));
    final count = accepted.length;
    final added = count == songs.length
        ? 'Added $count songs to Jam.'
        : 'Added $count of ${songs.length} songs to Jam. ${songs.length - count} skipped.';
    _completePlaybackRequest(
      request,
      count == 0
          ? notice ?? 'No songs in this collection are available for Jam.'
          : [added, ?notice].join(' '),
    );
  }

  Future<_CollectionAck> _sendCollectionBatch(
    _PlaybackRequest request,
    JamAction action,
    List<JamJson> tracks,
    String? collectionId,
  ) async {
    final room = _snapshot;
    if (room == null || _connection != JamConnection.connected || _leaving) {
      return (added: 0, error: 'RECONNECTING');
    }
    if ((action == JamAction.playCollection ||
            action == JamAction.enqueueNext) &&
        !controlsPlayback) {
      return (added: 0, error: 'HOST_ONLY');
    }
    if (_commands.length >= _maxInFlightCommands) {
      return (added: 0, error: 'COMMAND_PENDING');
    }
    final count = tracks.length;
    final command = _playbackCommand(room, action, {
      'tracks': tracks,
      'collectionId': ?collectionId,
      if (collectionId != null && room.supportsChatActivity)
        'reportsCompletion': true,
    });
    if (room.collectionQueueLimit <= jamMaxQueueEntries) {
      while (tracks.isNotEmpty &&
          utf8.encode(jsonEncode(command)).length > jamMessageBytes) {
        tracks.removeLast();
      }
      if (tracks.isEmpty) return (added: 0, error: 'QUEUE_METADATA_LIMIT');
    }

    final confirmation = request.collectionAck = Completer<_CollectionAck>();
    _transmitPlaybackCommand(command, request);
    final reply = await confirmation.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () => (added: 0, error: 'COMMAND_TIMEOUT'),
    );
    if (identical(request.collectionAck, confirmation)) {
      _commands.remove(request.commandId);
      request.commandId = null;
      request.collectionAck = null;
    }
    return (
      added: reply.added.clamp(0, tracks.length),
      error:
          reply.error ??
          (tracks.length < count ? 'QUEUE_METADATA_LIMIT' : null),
    );
  }

  Stream<(int, JamJson)> _preparePlaylist(
    List<Track> tracks,
    int offset,
    bool Function() isCurrent,
  ) async* {
    final candidates = [
      for (var i = offset; i < tracks.length; i++)
        if (JamEntry.canPick(tracks[i])) (i, tracks[i]),
    ];
    if (candidates.isEmpty) return;
    var started = false;
    var start = 0;
    final (firstIndex, first) = candidates.first;
    if (JamEntry.trackPayload(first) case final payload?) {
      yield (firstIndex, payload);
      started = true;
      start = 1;
    }

    final durations = <String, Future<int>>{};
    for (; start < candidates.length && isCurrent(); start += 50) {
      final window = candidates.skip(start).take(50).toList();
      final missing = {
        for (final (_, song) in window)
          if (song.durationMs == 0 &&
              !durations.containsKey(song.youtubeVideoId))
            song.youtubeVideoId!,
      };
      if (missing.isNotEmpty) {
        final resolved = await _catalog.resolveTrackDurationsMs(missing);
        for (final entry in resolved.entries) {
          durations[entry.key] = Future.value(entry.value);
        }
      }
      for (var i = 0; i < window.length && isCurrent();) {
        final end = min(i + (started ? 2 : 1), window.length);
        final checked = await Future.wait([
          for (final (_, song) in window.getRange(i, end))
            _playlistTrackPayload(song, durations),
        ]);
        if (!isCurrent()) return;
        for (final (j, payload) in checked.indexed) {
          if (payload != null) {
            yield (window[i + j].$1, payload);
            started = true;
          }
        }
        i = end;
      }
    }
  }

  Future<JamJson?> _playlistTrackPayload(
    Track song,
    Map<String, Future<int>> durations,
  ) async {
    if (song.durationMs > 0) return JamEntry.trackPayload(song);
    final id = song.youtubeVideoId!;
    try {
      final duration = await durations.putIfAbsent(
        id,
        () => _catalog.resolveTrackDurationMs(id),
      );
      return JamEntry.trackPayload(song, durationMs: duration);
    } on PlaybackFailure {
      return null;
    }
  }

  Future<JamJson?> _resolveTrackPayload(Track track, int deadline) async {
    final payload = JamEntry.trackPayload(track);
    final remainingMs = deadline - _now;
    if (payload != null ||
        remainingMs <= 0 ||
        track.durationMs != 0 ||
        !JamEntry.canPick(track)) {
      return payload;
    }
    try {
      final duration = await _catalog
          .resolveTrackDurationMs(track.youtubeVideoId!)
          .timeout(Duration(milliseconds: remainingMs));
      return JamEntry.trackPayload(track, durationMs: duration);
    } catch (_) {
      return null;
    }
  }

  Future<JamJson?> prepareChatSong(Track track) =>
      _resolveTrackPayload(track, _now + 8000);

  Future<String?> playChatSong(Track track, {required bool next}) async {
    final song = JamEntry.trackPayload(track);
    if (song == null) return 'INVALID_TRACK';
    return next
        ? roomCommand(
            JamAction.enqueueNext,
            data: {
              'tracks': [song],
            },
          )
        : roomCommand(JamAction.playTrack, data: song);
  }

  Track? get currentMomentTrack {
    final anchor = playbackAnchor;
    final room = _snapshot;
    if (anchor == null || room == null) return null;
    final entry = room.entry(anchor.entryId);
    if (entry == null) return null;
    final local = _audio.currentSnapshot.currentTrack;
    return (local?.youtubeVideoId == entry.videoId ? local! : entry.toTrack())
        .copyWith(
          durationMs: entry.durationMs,
          artworkUrl: local?.youtubeVideoId == entry.videoId
              ? local?.artworkUrl ?? entry.thumbnailUrl
              : entry.thumbnailUrl,
        );
  }

  bool canUseMoment(JamChatMessage message, JamMomentAction action) {
    final moment = message.moment;
    if (!joined ||
        _leaving ||
        _connection != JamConnection.connected ||
        _snapshot?.supportsMomentPlaybackOffsets != true ||
        moment == null ||
        chat.serverTime >= message.expiresAt) {
      return false;
    }
    if (action == JamMomentAction.append) return true;
    if (!controlsPlayback) return false;
    final active = playbackAnchor;
    if (action == JamMomentAction.jump) {
      final start = moment.startMs;
      return start != null &&
          active?.videoId == moment.track.youtubeVideoId &&
          start < active!.durationMs;
    }
    return action != JamMomentAction.now ||
        active?.videoId != moment.track.youtubeVideoId;
  }

  Future<String?> useMoment(
    JamChatMessage message,
    JamMomentAction action, {
    String? expectedEntryId,
    int? expectedRevision,
  }) async {
    final room = activeRoomId;
    final member = memberId;
    if (!canUseMoment(message, action)) {
      return chat.serverTime >= message.expiresAt
          ? 'MOMENT_EXPIRED'
          : 'MOMENT_UNAVAILABLE';
    }
    final track = message.moment!.track;
    final int? resolvedDuration;
    if (track.durationMs == 0 &&
        action != JamMomentAction.jump &&
        currentMomentTrack?.youtubeVideoId != track.youtubeVideoId) {
      final payload = await prepareChatSong(track);
      resolvedDuration = payload?['durationMs'] as int?;
      if (resolvedDuration == null) return 'MOMENT_UNAVAILABLE';
    } else {
      resolvedDuration = null;
    }
    if (room != activeRoomId ||
        member != memberId ||
        !canUseMoment(message, action)) {
      return 'MOMENT_UNAVAILABLE';
    }
    if ((expectedEntryId != null &&
            playbackAnchor?.entryId != expectedEntryId) ||
        (expectedRevision != null &&
            _snapshot?.playbackRevision != expectedRevision)) {
      return 'STALE_PLAYBACK';
    }
    return roomCommand(
      JamAction.songMoment,
      data: {
        'sequence': message.sequence,
        'operation': action.name,
        'resolvedDurationMs': ?resolvedDuration,
        if (action == JamMomentAction.jump) 'entryId': playbackAnchor!.entryId,
      },
    );
  }

  /// Wait for the Worker to confirm an interactive action. After a connection
  /// loss the sheet uses the new snapshot before a user can submit again.
  Future<String?> roomCommand(JamAction action, {JamJson? data}) async {
    final room = _snapshot;
    if (room == null || _connection != JamConnection.connected || _leaving) {
      return 'RECONNECTING';
    }
    if (action.isSleepTimer) {
      if (!room.supportsSleepTimer) return 'INVALID_COMMAND';
    } else if (!controlsPlayback &&
        (action != JamAction.songMoment || data?['operation'] != 'append')) {
      return 'HOST_ONLY';
    }
    if ((action == JamAction.clearUpNext && !room.supportsClearUpNext) ||
        (action == JamAction.enqueueNext && !room.supportsEnqueueNext) ||
        (action.isPlaybackMode && !room.supportsPlaybackModes)) {
      return 'INVALID_COMMAND';
    }
    if (_sheetCommands.isNotEmpty || _duplicatePlay(action)) {
      return 'COMMAND_PENDING';
    }
    if (action == JamAction.clearUpNext) {
      for (final request in _playbackRequests.values.toList()) {
        if (request.action.isCollection) _completePlaybackRequest(request);
      }
    }
    if (action == JamAction.next ||
        action == JamAction.playTrack ||
        action == JamAction.playNow ||
        action == JamAction.previous) {
      _supersedeTrackSelection();
    }
    final id = jamId();
    final confirmation = _sheetCommands[id] = Completer<String?>();
    final request = action == JamAction.play
        ? _beginPlaybackRequest(action)
        : null;
    request?.commandId = id;
    if (action.isPlaybackMode) _transportNotice = null;
    _report(null);
    _send({
      'type': 'command',
      'commandId': id,
      'action': action.name,
      if (action.usesPlaybackRevision)
        'expectedPlaybackRevision': room.playbackRevision,
      'data': ?data,
    });
    return confirmation.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () {
        _sheetCommands.remove(id);
        if (request != null) {
          _completePlaybackRequest(
            request,
            jamStatusMessage('COMMAND_TIMEOUT'),
          );
        }
        _disconnected(_attempt);
        return 'COMMAND_TIMEOUT';
      },
    );
  }

  void _completeSheetCommands(String code) {
    for (final command in _sheetCommands.values) {
      command.complete(code);
    }
    _sheetCommands.clear();
  }

  bool _duplicatePlay(JamAction action) {
    if (action != JamAction.play) return false;
    if (playbackPending(action)) return true;
    final room = _snapshot;
    final pending = room?.pending;
    return room?.playing == false &&
        pending?.playing == true &&
        (_serverNow ?? 0) < pending!.effectiveAtMs;
  }

  Future<String?> songTurnCommand(
    JamAction action, {
    required String? assignmentId,
    int? expectedTurnRevision,
    String? targetId,
    Track? track,
  }) async {
    if (_connection != JamConnection.connected || _leaving) {
      return 'RECONNECTING';
    }
    if (!guestControls) return 'TURN_DISABLED';
    if (_turnCommands.isNotEmpty || _commands.length >= _maxInFlightCommands) {
      return 'COMMAND_PENDING';
    }
    final session = _session;
    JamJson? song;
    if (track != null) {
      song = JamEntry.trackPayload(track);
      if (song == null && track.durationMs == 0 && JamEntry.canPick(track)) {
        try {
          final duration = await _catalog.resolveTrackDurationMs(
            track.youtubeVideoId!,
          );
          song = JamEntry.trackPayload(track, durationMs: duration);
        } catch (_) {
          return 'TURN_INVALID_TRACK';
        }
      }
      if (song == null) return 'TURN_INVALID_TRACK';
      final stream = await _audio.prefetchJamTrack(track.youtubeVideoId!);
      if (stream == null) return 'TURN_INVALID_TRACK';
    }
    if (session != _session || _leaving) return 'ROOM_ENDED';
    if (_connection != JamConnection.connected) return 'RECONNECTING';
    if (!guestControls) return 'TURN_DISABLED';
    if (_snapshot?.songTurn?.id != assignmentId) return 'TURN_STALE';
    if (assignmentId == null &&
        _snapshot?.songTurnRevision != expectedTurnRevision) {
      return 'TURN_STALE';
    }
    if (_turnCommands.isNotEmpty || _commands.length >= _maxInFlightCommands) {
      return 'COMMAND_PENDING';
    }
    final id = jamId();
    final confirmation = _turnCommands[id] = Completer<String?>();
    final command = <String, dynamic>{
      'type': 'command',
      'commandId': id,
      'action': action.name,
      'data': {
        'assignmentId': assignmentId,
        'expectedTurnRevision': ?expectedTurnRevision,
        'targetId': ?targetId,
        'track': ?song,
      },
    };
    _commands[id] = (payload: command, time: _now, lastAttempt: _now);
    _send(command);
    return confirmation.future;
  }

  void _completeTurnCommands() {
    for (final command in _turnCommands.values) {
      command.complete('ROOM_ENDED');
    }
    _turnCommands.clear();
  }

  _PlaybackRequest? _beginPlaybackRequest(JamAction action) {
    final text = switch (action) {
      JamAction.playTrack => 'Selecting song in Jam…',
      JamAction.enqueue => 'Adding song to Jam…',
      JamAction.playCollection ||
      JamAction.enqueueCollection ||
      JamAction.enqueueNext => 'Preparing collection for Jam…',
      JamAction.next => 'Skipping to next song…',
      JamAction.play => 'Starting Jam playback…',
      _ => null,
    };
    if (text == null) return null;
    final previous = _playbackRequests[action];
    if (previous != null && action.isCollection) {
      _completePlaybackRequest(previous);
    } else {
      _playbackRequests.remove(action);
    }
    final request = _playbackRequests[action] = _PlaybackRequest(
      action,
      text,
      _now,
    );
    if (_isCatalogAction(action)) {
      _catalogNoticeTimer?.cancel();
      _catalogNotice = null;
      _skippedCollectionSongs = const [];
    } else {
      _transportNotice = null;
    }
    _changed();
    return request;
  }

  void _completePlaybackRequest(_PlaybackRequest request, [String? message]) {
    if (_playbackRequests[request.action] != request) return;
    _playbackRequests.remove(request.action);
    if (request.collectionAck case final confirmation?) {
      _commands.remove(request.commandId);
      request.commandId = null;
      request.collectionAck = null;
      confirmation.complete((added: 0, error: 'COLLECTION_STOPPED'));
    }
    if (_waitingSelection?.request == request) _waitingSelection = null;
    if (message != null) {
      if (_isCatalogAction(request.action)) {
        _catalogNotice = message;
        _skippedCollectionSongs = request.skippedSongs;
        _catalogNoticeTimer?.cancel();
        _catalogNoticeTimer = Timer(
          Duration(seconds: request.skippedSongs.isEmpty ? 8 : 15),
          () {
            _catalogNotice = null;
            _skippedCollectionSongs = const [];
            _changed();
          },
        );
      } else {
        _transportNotice = message;
      }
    }
    _changed();
  }

  void _failPlaybackRequests(String message) {
    for (final request in _playbackRequests.values.toList()) {
      _completePlaybackRequest(request, message);
    }
  }

  void _supersedeTrackSelection() {
    _trackSelection++;
    final waiting = _waitingSelection;
    if (waiting != null) _completePlaybackRequest(waiting.request);
  }

  void _settlePlaybackRequests() {
    final room = _snapshot;
    if (room == null) return;
    for (final request in _playbackRequests.values.toList()) {
      final revision = request.confirmedRevision;
      if (revision == null || room.revision < revision) continue;
      final anchor = request.anchor ??= request.action == JamAction.play
          ? room.pending ?? room.active
          : room.active;
      if (request.action == JamAction.enqueue ||
          anchor == null ||
          (room.active?.id != anchor.id && room.pending?.id != anchor.id)) {
        _completePlaybackRequest(request);
        continue;
      }
      final now = _serverNow;
      if (now != null &&
          now >= anchor.effectiveAtMs &&
          (_localStop ||
              _applied == anchor.id ||
              (_entry == anchor.entryId &&
                  _audio.currentSnapshot.isLoadingTrack))) {
        _completePlaybackRequest(request);
      }
    }
  }

  Future<void> _submitIntent(
    JamAction action, {
    Duration? position,
    Track? track,
  }) async {
    if (action == JamAction.play) {
      if (_localStop) {
        resumeLocally();
        return;
      }
      final anchor = playbackAnchor;
      if (anchor?.playing == true && anchor?.entryId == _followingEntry) {
        return;
      }
      if (canRetryLocalPlayback &&
          (anchor?.playing == true || !controlsPlayback)) {
        retryLocalPlayback();
        return;
      }
    }
    if (_duplicatePlay(action)) return;
    if (_snapshot == null ||
        _connection != JamConnection.connected ||
        _leaving) {
      _report('Reconnecting to the Jam.');
      return;
    }
    final enqueue = action == JamAction.enqueue;
    if (!enqueue && !controlsPlayback) return;

    final selectsTrack = action == JamAction.playTrack;
    if (selectsTrack || action == JamAction.next) {
      _supersedeTrackSelection();
    }
    final request = _beginPlaybackRequest(action);
    void reject(String message) {
      if (request != null) _completePlaybackRequest(request, message);
      _report(message);
    }

    JamJson? payload;
    if (enqueue || selectsTrack) {
      payload = JamEntry.trackPayload(track);
      if (track?.youtubeVideoId case final videoId?
          when payload == null && track?.durationMs == 0) {
        final session = _session;
        final selection = _trackSelection;
        try {
          final duration = await _catalog.resolveTrackDurationMs(videoId);
          payload = JamEntry.trackPayload(track, durationMs: duration);
        } catch (_) {
          // Some catalog entries are unavailable when their details are loaded.
        }
        if (_disposed ||
            session != _session ||
            _leaving ||
            (selectsTrack &&
                (selection != _trackSelection ||
                    _playbackRequests[action] != request))) {
          if (request != null) _completePlaybackRequest(request);
          return;
        }
      }
      if (payload == null) {
        reject('Choose a YouTube Music track with a known duration.');
        return;
      }
    }
    final room = _snapshot;
    if (room == null || _connection != JamConnection.connected) {
      reject('Reconnecting to the Jam.');
      return;
    }
    if (!enqueue && !controlsPlayback) {
      reject(jamStatusMessage('HOST_ONLY'));
      return;
    }
    if (_commands.length >= _maxInFlightCommands) {
      if (selectsTrack && request != null && payload != null) {
        _waitingSelection = (request: request, track: payload);
        request.text = 'Waiting for the Jam to confirm earlier selections…';
        _changed();
      } else {
        reject(
          'The Jam is still confirming earlier actions. Try again in a moment.',
        );
      }
      return;
    }
    _sendPlaybackCommand(
      room,
      action,
      request: request,
      data: action == JamAction.seek
          ? {'positionMs': position?.inMilliseconds ?? 0}
          : payload,
    );
  }

  void _sendWaitingSelection() {
    final waiting = _waitingSelection;
    final room = _snapshot;
    if (waiting == null ||
        room == null ||
        _commands.length >= _maxInFlightCommands) {
      return;
    }
    _waitingSelection = null;
    if (!controlsPlayback) {
      _completePlaybackRequest(waiting.request, jamStatusMessage('HOST_ONLY'));
      return;
    }
    waiting.request.text = 'Selecting song in Jam…';
    _sendPlaybackCommand(
      room,
      JamAction.playTrack,
      request: waiting.request,
      data: waiting.track,
    );
  }

  void _sendPlaybackCommand(
    JamSnapshot room,
    JamAction action, {
    _PlaybackRequest? request,
    JamJson? data,
  }) => _transmitPlaybackCommand(_playbackCommand(room, action, data), request);

  JamJson _playbackCommand(JamSnapshot room, JamAction action, JamJson? data) =>
      {
        'type': 'command',
        'commandId': jamId(),
        'action': action.name,
        if (action.usesPlaybackRevision)
          'expectedPlaybackRevision': room.playbackRevision,
        'data': ?data,
      };

  void _transmitPlaybackCommand(JamJson command, _PlaybackRequest? request) {
    final id = command['commandId'] as String;
    request?.commandId = id;
    _commands[id] = (payload: command, time: _now, lastAttempt: _now);
    _send(command);
    _report(null);
  }

  void _retryCommands() {
    final now = _now;
    _commands.removeWhere((id, value) {
      if (now - value.time < 60_000) return false;
      _turnCommands.remove(id)?.complete('COMMAND_TIMEOUT');
      return true;
    });
    if (_connection != JamConnection.connected) return;
    for (final MapEntry(:key, :value) in _commands.entries.toList()) {
      if (now - value.lastAttempt < 4000) continue;
      _commands[key] = (
        payload: value.payload,
        time: value.time,
        lastAttempt: now,
      );
      _send(value.payload);
    }
  }

  Future<String?> shareLink({
    bool rotate = false,
    JamInviteKind kind = JamInviteKind.temporary,
  }) async {
    final membership = _membership;
    final permanent = kind == JamInviteKind.permanent;
    if (membership == null || _leaving) return null;
    if (permanent) {
      if (_snapshot?.permanentInviteVersion == null || (rotate && !host)) {
        return null;
      }
    } else if (!seatFree) {
      return null;
    }
    final requestedAt = _now;
    if (!permanent &&
        !rotate &&
        _inviteUrl != null &&
        requestedAt < _inviteExpires) {
      return _inviteUrl;
    }
    final operation = switch ((kind, rotate)) {
      (JamInviteKind.temporary, false) => 'invite',
      (JamInviteKind.temporary, true) => 'rotate-invite',
      (JamInviteKind.permanent, false) => 'permanent-invite',
      (JamInviteKind.permanent, true) => 'reset-permanent-invite',
    };
    try {
      final result = await transport.post(
        '/${membership.roomId}/$operation',
        credential: membership,
      );
      if (_membership != membership || _leaving) return null;
      if (permanent) {
        final current = _snapshot?.permanentInviteVersion;
        final version = result['permanentInviteVersion'] as int;
        return current != null && version >= current
            ? result['inviteUrl'] as String
            : null;
      }
      if (!seatFree) return null;
      final version = (result['inviteVersion'] as int?) ?? 0;
      if (version < _inviteVersion) return null;
      _inviteVersion = version;
      final ttlMs = (result['inviteTtlMs'] as int?) ?? 30 * 60_000;
      _inviteExpires = requestedAt + ttlMs - 60_000;
      return _inviteUrl = result['inviteUrl'] as String;
    } catch (error) {
      if (_membership != membership || _leaving) return null;
      _report(
        error is JamApiError
            ? jamStatusMessage(error.code)
            : 'Could not get an invite link.',
      );
      return null;
    }
  }

  Future<void> setGuestControls(bool enabled) =>
      _updateRoom('settings', {'guestControls': enabled});

  Future<void> removeGuest(String memberId) =>
      _updateRoom('remove', {'memberId': memberId});

  Future<void> _updateRoom(String operation, JamJson data) async {
    final membership = _membership;
    if (membership == null ||
        !host ||
        busy ||
        _connection != JamConnection.connected) {
      return;
    }
    _updatingRoom = true;
    _report(null);
    try {
      final response = await transport.post(
        '/${membership.roomId}/$operation',
        data: data,
        credential: membership,
      );
      final revision = response['revision'];
      if (operation == 'settings' && revision is int) {
        await _waitForRoom(membership, minimumRevision: revision);
      }
    } catch (error) {
      if (_membership == membership) {
        _report(jamStatusMessage(error is JamApiError ? error.code : null));
        if (operation == 'settings' &&
            (error is! JamApiError || error.code == 'INTERNAL_ERROR')) {
          _disconnected(_attempt);
          try {
            await _waitForRoom(membership);
            if (_membership == membership &&
                guestControls == data['guestControls']) {
              _report(null);
            }
          } on TimeoutException {
            // The controls stay disabled until a fresh snapshot arrives.
          }
        }
      }
    } finally {
      _updatingRoom = false;
      _changed();
    }
  }

  Future<void> _waitForRoom(
    JamMembership membership, {
    int minimumRevision = 0,
  }) async {
    final ready = Completer<void>();
    void inspect() {
      if (!ready.isCompleted &&
          (_membership != membership ||
              (connection == JamConnection.connected &&
                  (_snapshot?.revision ?? -1) >= minimumRevision))) {
        ready.complete();
      }
    }

    addListener(inspect);
    try {
      inspect();
      await ready.future.timeout(const Duration(seconds: 8));
    } finally {
      if (!_disposed) removeListener(inspect);
    }
  }

  Future<bool> leave() async {
    final member = _membership;
    if (member == null) return true;
    if (_leaving) return false;
    _leaving = true;
    reactions.disconnect();
    photos.disconnect();
    _changed();
    try {
      await transport.post('/${member.roomId}/leave', credential: member);
      await _finish('You left the Jam.');
      return true;
    } catch (error) {
      if (error is JamApiError &&
          (error.code == 'ROOM_ENDED' || error.code == 'INVALID_CREDENTIAL')) {
        await _finish(jamStatusMessage(error.code));
        return true;
      }
      _report('The Jam service could not confirm departure.');
      return false;
    } finally {
      _leaving = false;
      if (_snapshot case final room?
          when _socket?.readyState == WebSocket.open) {
        reactions.sync(room, connected: true, authoritative: false);
        if (photos.supported) {
          photos.connect(
            supported: true,
            ready: chat.state == JamChatState.ready,
          );
        }
      }
      _changed();
      if (joined && _socket?.readyState != WebSocket.open) {
        _disconnected(_attempt);
      }
    }
  }

  Future<void> leaveOffline() => _finish(
    'Left on this device. Membership expires if you do not reconnect.',
  );

  Future<void> _finish(String message) async {
    if (!joined || _finishing) return;
    _finishing = true;
    final wasLeaving = _leaving;
    _leaving = true;
    _cancelTimersAndSocket();
    chat.reset();
    reactions.reset();
    _profileRoom = null;
    account?.detachRoom();
    profiles.value = const {};
    _snapshot = null;
    _chatClockSample = null;
    _commands.clear();
    _failPlaybackRequests(message);
    _completeSheetCommands('ROOM_ENDED');
    _completeTurnCommands();
    _presentedTurn = null;
    _inviteUrl = null;
    _inviteVersion = 0;
    _prefetch = null;
    _cacheQueue = const [];
    _cacheCurrentTrackId = null;
    _soloTrack = null;
    _localStop = false;
    _sleepStopped = false;
    _entry = _applied = _appliedPositionSync = null;
    _effectiveAnchorId = null;
    _ready = _resync = false;
    _followingEntry = null;
    _connecting = false;
    _connection = JamConnection.offline;
    _playerMessage = _guestDiagnostic = _reportedDurationEntry = null;
    _changed();
    try {
      await _audio.endJam(this);
    } catch (_) {
      _playerMessage = 'Could not restore the local player.';
    }
    try {
      await _saveTurnPresentation;
      _saveTurnPresentation = null;
      await _storage.delete(_credentialKey);
    } catch (_) {
      message = 'The room closed. The saved credential could not be removed.';
    } finally {
      _membership = null;
      _leaving = wasLeaving;
      _finishing = false;
      _report(message);
    }
  }

  void _cancelTimersAndSocket() {
    _session++;
    _attempt++;
    _reconnect?.cancel();
    _transition?.cancel();
    _maintenance?.cancel();
    final socket = _socket;
    unawaited(_messages?.cancel());
    _messages = null;
    _socket = null;
    if (socket != null) unawaited(socket.close());
  }

  @override
  void suspendLocally() {
    if (!joined || _localStop) return;
    _localStop = true;
    unawaited(_audio.pauseJamLocally(this));
    _changed();
  }

  void resumeLocally() {
    if (!_localStop) return;
    _localStop = false;
    _resync = true;
    _audio.updateJamControls();
    _applyTimeline(retryLocalAudio: true);
    _changed();
  }

  @override
  void playbackReady({bool reloaded = false}) {
    if (reloaded && _followingEntry == null) _resync = true;
    if (!_ready && _bufferStarted != null) {
      final bufferMs = _now - _bufferStarted!;
      _bufferStarted = null;
      _resync = true;
      _log('Recovered after ${bufferMs}ms buffering');
    }
    _ready = true;
    if (_followingEntry == null) _applyTimeline();
  }

  @override
  void playbackBuffering() {
    _ready = false;
    _bufferStarted ??= _now;
  }

  @override
  void playbackFailed() {
    if (!joined || _leaving || _disposed) return;
    _ready = false;
    _playerMessage = _localAudioUnavailable;
    _changed();
  }

  void _applyTimeline({bool retryLocalAudio = false}) {
    _transition?.cancel();
    final now = _serverNow;
    final room = _snapshot;
    if (room == null || _leaving || _disposed) return;
    final anchor = now == null ? room.active : room.anchorAt(now);
    _updateCacheQueue(room, anchor);
    if (now == null) return;
    // The Worker owns departure. Stop following locally at our deadline,
    // including when the server's departure event is delayed by reconnecting.
    if (anchor?.id != _effectiveAnchorId) {
      _effectiveAnchorId = anchor?.id;
      _changed();
    }
    final sleep = mySleepTimer;
    final sleepAt = sleep?.endsAtMs;
    final due =
        sleepAt != null &&
        sleepAt <= now &&
        (sleep?.entryId == null ||
            sleep?.entryId != anchor?.entryId ||
            (anchor?.replay == true && room.active?.id != anchor?.id) ||
            anchor!.project(now) >= anchor.durationMs);
    if (due != _sleepStopped) {
      _sleepStopped = due;
      if (due) {
        _followOperation++;
        _followingEntry = null;
        unawaited(_audio.pauseJamLocally(this));
      } else {
        _resync = true;
        _audio.updateJamControls();
      }
      _changed();
    }
    if (due) return;
    final pending = room.pending;
    final transitionAt = pending?.effectiveAtMs;
    final nextAt =
        sleepAt != null && (transitionAt == null || sleepAt < transitionAt)
        ? sleepAt
        : transitionAt;
    if (nextAt != null && nextAt > now) {
      _transition = Timer(Duration(milliseconds: nextAt - now), _applyTimeline);
      if (pending != null &&
          pending.entryId != anchor?.entryId &&
          pending.entryId != _prefetch?.entryId) {
        _prefetch = (
          entryId: pending.entryId,
          result: _audio.prefetchJamTrack(pending.videoId, skipCached: true),
        );
      }
    }
    if (anchor == null || _followingEntry == anchor.entryId || _localStop) {
      return;
    }
    final retry = retryLocalAudio && _localRetryAnchor?.id == anchor.id;
    if (_entry != anchor.entryId || _applied != anchor.id || _resync || retry) {
      unawaited(_follow(anchor, retryAudio: retry));
    }
  }

  void _updateCacheQueue(JamSnapshot room, JamAnchor? current) {
    final currentTrackId = current == null
        ? null
        : 'youtube_${current.videoId}';
    final videos = <String>{?current?.videoId};
    final upcoming = [?room.nextEntry(current), ...room.queue]
        .where((entry) => videos.add(entry.videoId))
        .take(_upcomingCacheCount)
        .map((entry) => entry.toTrack())
        .toList();
    final ids = upcoming.map((track) => track.id).toList();
    if (currentTrackId == _cacheCurrentTrackId &&
        listEquals(ids, _cacheQueue.map((track) => track.id).toList())) {
      return;
    }
    _cacheCurrentTrackId = currentTrackId;
    _cacheQueue = upcoming;
    _audio.setJamCacheWindow(this, [?currentTrackId, ...ids]);
    if (!_cachingQueue && upcoming.isNotEmpty) unawaited(_cacheUpcoming());
  }

  Future<void> _cacheUpcoming() async {
    _cachingQueue = true;
    try {
      while (_cacheQueue.isNotEmpty) {
        final tracks = _cacheQueue;
        for (final track in tracks) {
          if (!identical(tracks, _cacheQueue)) break;
          try {
            await _catalog.saveTracks([track], preserveExisting: true);
            if (!identical(tracks, _cacheQueue)) break;
            await _audio.cacheUpcomingJamTrack(this, track);
          } catch (_) {
            _log('Could not pre-cache a queued track');
          }
        }
        if (identical(tracks, _cacheQueue)) return;
      }
    } finally {
      _cachingQueue = false;
    }
  }

  Future<void> _follow(JamAnchor anchor, {bool retryAudio = false}) async {
    final session = _session;
    final operation = ++_followOperation;
    JamAnchor? desired() {
      final now = _serverNow;
      return _session == session && _followOperation == operation && now != null
          ? _snapshot?.anchorAt(now)
          : null;
    }

    bool currentEntry() => desired()?.entryId == anchor.entryId;
    _followingEntry = anchor.entryId;
    _resync = false;
    try {
      final changingEntry = _entry != anchor.entryId;
      final resumingFailedAudio =
          anchor.playing &&
          anchor.id != _applied &&
          _localRetryAnchor?.id == anchor.id;
      final loadAudio = changingEntry || retryAudio || resumingFailedAudio;
      if (loadAudio) {
        final entry = _snapshot?.entry(anchor.entryId);
        if (entry == null) return;
        _playerMessage = null;
        _ready = false;
        _bufferStarted = null;
        var track = entry.toTrack();
        final solo = _soloTrack?.youtubeVideoId == entry.videoId
            ? _soloTrack
            : null;
        ({String? artworkPath, String? artworkUrl, String? albumName})? saved;
        try {
          saved = await _catalog.savedTrackArtwork(track.id);
        } catch (_) {
          _log('Local artwork could not be read');
        }
        if (!currentEntry()) return;
        track = track.copyWith(
          albumName: saved?.albumName ?? solo?.albumName,
          artworkPath:
              _existingArtwork(saved?.artworkPath) ??
              _existingArtwork(solo?.artworkPath),
          artworkUrl:
              _httpsArtwork(saved?.artworkUrl) ??
              _httpsArtwork(solo?.artworkUrl),
        );
        try {
          await _catalog.saveTracks([track], preserveExisting: true);
        } catch (_) {
          _log('Local track history could not be prepared');
        }
        if (!currentEntry()) return;
        track = track.copyWith(
          artworkUrl: track.artworkUrl ?? entry.thumbnailUrl,
        );
        final prefetched = changingEntry && _prefetch?.entryId == entry.id
            ? _prefetch?.result
            : null;
        _entry = anchor.entryId;
        final loading = _audio.prepareJamTrack(
          this,
          entry.id,
          track,
          position: Duration(milliseconds: anchor.project(_serverNow!)),
          stillCurrent: currentEntry,
          prefetched: prefetched,
        );
        _settlePlaybackRequests();
        if (!changingEntry) _changed();
        await loading;
      }
      final current = desired();
      if (current == null || current.entryId != anchor.entryId || _localStop) {
        return;
      }
      final now = _serverNow!;
      if (_audio.currentSnapshot.hasLoadError) {
        _playerMessage = _localAudioUnavailable;
      } else if (_audio.jamLoaded) {
        final measuredDuration = _audio.jamDuration?.inMilliseconds;
        final mismatch =
            ((measuredDuration ?? current.durationMs) - current.durationMs)
                .abs();
        if (!host &&
            mismatch > 3000 &&
            _reportedDurationEntry != current.entryId &&
            _connection == JamConnection.connected) {
          _reportedDurationEntry = current.entryId;
          _send({
            'type': 'playback_diagnostic',
            'entryId': current.entryId,
            'durationMs': measuredDuration,
          });
        }
        _playerMessage = mismatch > 3000
            ? 'Local track duration differs from the room by ${mismatch ~/ 1000}s.'
            : null;
        final projected = current.project(now);
        final offsetBeyondRecording =
            current.positionMs > 0 &&
            measuredDuration != null &&
            current.positionMs > measuredDuration;
        if (offsetBeyondRecording) {
          _playerMessage =
              'The local recording ends before the room’s timestamp.';
        }
        final playablePosition = offsetBeyondRecording
            ? measuredDuration
            : projected;
        final drift = (playablePosition - _audio.jamPosition.inMilliseconds)
            .abs();
        await _audio.followJam(
          this,
          current.entryId,
          position: Duration(milliseconds: playablePosition),
          seek: loadAudio
              ? drift > 250 || current.positionSyncId != anchor.positionSyncId
              : current.positionSyncId != _appliedPositionSync ||
                    drift >= jamDriftToleranceMs,
          playing:
              !offsetBeyondRecording &&
              current.playing &&
              projected < current.durationMs,
          replay:
              !loadAudio &&
              current.replay &&
              current.positionSyncId != _appliedPositionSync,
          stillCurrent: () => desired()?.id == current.id,
        );
      } else {
        return;
      }
      if (desired()?.id != current.id) return;
      _applied = current.id;
      _appliedPositionSync = current.positionSyncId;
      _settlePlaybackRequests();
      _changed();
    } catch (_) {
      if (currentEntry()) {
        _applied = anchor.id;
        _playerMessage = _localAudioUnavailable;
        _settlePlaybackRequests();
        _changed();
      }
    } finally {
      if (_session == session && _followOperation == operation) {
        _followingEntry = null;
        final latest = desired();
        if (latest != null && latest.id != anchor.id) _applyTimeline();
      }
    }
  }

  static String? _existingArtwork(String? path) =>
      path != null && path.isNotEmpty && File(path).existsSync() ? path : null;

  static String? _httpsArtwork(String? url) {
    final uri = Uri.tryParse(url ?? '');
    return uri?.scheme == 'https' && uri!.host.isNotEmpty ? url : null;
  }

  void _tick() {
    chat.refreshExpiry();
    if ((_socket?.readyState == WebSocket.open) && _now - _lastPong > 45_000) {
      _disconnected(_attempt);
    } else if (_now - _lastProbe >= 20_000) {
      _probe();
    }
    _retryCommands();
    _applyTimeline();
    _settlePlaybackRequests();
    for (final request in _playbackRequests.values.toList()) {
      if (!request.action.isCollection && _now - request.startedAt >= 8000) {
        _commands.remove(request.commandId);
        _completePlaybackRequest(request, jamStatusMessage('COMMAND_TIMEOUT'));
      }
    }
    _sendWaitingSelection();
    final now = _serverNow;
    final anchor = now == null ? null : _snapshot?.anchorAt(now);
    if (anchor == null ||
        !anchor.playing ||
        now == null ||
        _localStop ||
        _followingEntry != null) {
      return;
    }
    if (!_audio.jamReady) {
      if (_audio.currentSnapshot.isBuffering) playbackBuffering();
      return;
    }
    if (_entry != anchor.entryId || _applied != anchor.id) return;
    final projected = anchor.project(now);
    final measured = _audio.jamPosition.inMilliseconds;
    final drift = projected - measured;
    _log(
      'RTT ${_clock.rtt?.round()}ms, projected ${projected}ms, measured ${measured}ms',
    );
    if (drift.abs() >= jamDriftToleranceMs && _now - _lastCorrection >= 5000) {
      _lastCorrection = _now;
      _resync = true;
      _log('Catch-up seek (${drift}ms)');
      _applyTimeline();
    }
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('Musii Jam: $message');
  }

  @override
  void dispose() {
    _disposed = true;
    if (_cacheQueue.isNotEmpty) {
      _cacheQueue = const [];
      _audio.setJamCacheWindow(this, const []);
    }
    _catalogNoticeTimer?.cancel();
    _cancelTimersAndSocket();
    _completeSheetCommands('ROOM_ENDED');
    _completeTurnCommands();
    chat.dispose();
    photos.dispose();
    reactions.dispose();
    transport.dispose();
    profiles.dispose();
    super.dispose();
  }
}
