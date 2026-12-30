import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../library/domain/entities/music_entities.dart';
import '../domain/jam_protocol.dart';
import '../domain/jam_moment.dart';
import 'jam_media.dart';

enum JamChatState { loading, ready, reconnecting, unavailable }

const _retryWindowMs = 60000;
// The Worker only serves messages for 15 minutes after acceptance.
const _retentionMs = 15 * 60 * 1000;
const _bodyCodePoints = 500;
const _bodyBytes = 2048;
const _typingIdle = Duration(seconds: 4);
const _typingRefresh = Duration(milliseconds: 1250);
const _typingLease = Duration(milliseconds: 6500);
final _invalidControls = RegExp(
  r'[\x00-\x09\x0b-\x1f\x7f-\x9f\uD800-\uDFFF]',
  unicode: true,
);

class JamChatQuote {
  const JamChatQuote(
    this.sequence,
    this.senderName,
    this.body, {
    this.photoExpiresAt,
  });

  JamChatQuote.fromJson(JamJson data)
    : this(
        data['sequence'] as int,
        data['senderName'] as String,
        data['body'] as String,
        photoExpiresAt: data['photoExpiresAt'] as int?,
      );

  final int sequence;
  final String senderName;
  final String body;
  final int? photoExpiresAt;

  String labelAt(int serverTime) =>
      photoExpiresAt != null && photoExpiresAt! <= serverTime
      ? 'Photo expired'
      : body;
}

sealed class JamChatEntry {
  const JamChatEntry();

  DateTime get acceptedAt;
  String get body;
}

class JamChatActivity extends JamChatEntry {
  JamChatActivity.fromJson(JamJson data)
    : sequence = data['sequence'] as int,
      kind = data['kind'] as String,
      body = data['text'] as String,
      acceptedAt = DateTime.fromMillisecondsSinceEpoch(
        data['acceptedAt'] as int,
      );

  final int sequence;
  final String kind;
  @override
  final String body;
  @override
  final DateTime acceptedAt;
}

class JamChatMessage extends JamChatEntry {
  JamChatMessage.fromJson(JamJson data)
    : sequence = data['sequence'] as int,
      senderId = data['senderId'] as String,
      senderName = data['senderName'] as String,
      body = data['body'] as String,
      clientId = data['clientId'] as String,
      image = data['kind'] == 'image'
          ? JamChatImage.fromJson(data['media'] as JamJson)
          : null,
      song = data['kind'] == 'song'
          ? JamEntry.trackFromPayload(data['song'] as JamJson)
          : null,
      moment = data['kind'] == 'song_moment'
          ? JamMoment.tryDecode(data['moment'])
          : null,
      quote = data['quote'] == null
          ? null
          : JamChatQuote.fromJson(data['quote'] as JamJson),
      acceptedAt = DateTime.fromMillisecondsSinceEpoch(
        data['acceptedAt'] as int,
      );

  final int sequence;
  final String senderId;
  final String senderName;
  @override
  final String body;
  final String clientId;
  final JamChatImage? image;
  final Track? song;
  final JamMoment? moment;
  String get previewBody {
    if (moment case final shared?) return shared.excerpt;
    if (song case final shared?) return '♫ ${shared.title}';
    return image != null && body.isEmpty ? '📷 Photo' : body;
  }

  int get expiresAt =>
      image?.expiresAt ?? acceptedAt.millisecondsSinceEpoch + _retentionMs;
  final JamChatQuote? quote;
  @override
  final DateTime acceptedAt;
}

class JamChatPending {
  JamChatPending(
    this.body,
    this._firstAttempt, {
    this.quote,
    this.song,
    this.moment,
  }) : _id = jamId();

  final String body;
  final JamChatQuote? quote;
  final JamJson? song;
  final JamMoment? moment;
  final String _id;
  int _firstAttempt;
  int? _retryAt;
  String? _error;
  bool _sending = false;
  bool get sending => _sending;
}

class JamChat extends ChangeNotifier {
  JamChat({
    required bool Function(JamJson) send,
    required VoidCallback recover,
    int Function()? serverTime,
    JamMedia? media,
  }) : _media = media,
       _send = send,
       _recover = recover,
       _serverTime =
           serverTime ?? (() => DateTime.now().millisecondsSinceEpoch);

  final JamMedia? _media;
  final bool Function(JamJson) _send;
  final VoidCallback _recover;
  final int Function() _serverTime;
  final _clock = Stopwatch()..start();
  final _entries = <JamChatEntry>[];
  final _order = Expando<int>();
  final _photoDeadlines = <int>{};
  final _momentDeadlines = <int>{};
  int _endOrder = 0;
  final _typingMembers = ValueNotifier<List<String>>(const []);
  final _typingLeases = <String, Timer>{};
  Timer? _typingIdleTimer;
  Timer? _typingCooldown;
  Timer? _sendTimer;
  Timer? _syncTimer;
  Timer? _retryTimer;
  Timer? _richTimer;
  JamChatState _state = JamChatState.loading;
  String? _memberId;
  String _draft = '';
  JamChatQuote? _quote;
  bool _supportsReplies = false;
  bool _supportsTyping = false;
  bool _supportsSongs = false;
  bool _supportsMoments = false;
  int? _applied;
  int _activityApplied = 0;
  int _lastRead = 0;
  int _syncedCount = 0;
  int _unreadCount = 0;
  JamChatMessage? _latestMessage;
  int? _nextExpiry;
  int _dismissedPreview = 0;
  bool _expiredGap = false;
  bool _canResync = false;
  String? _inputError;
  JamChatPending? _pending;

  JamChatState get state => _state;
  bool get active => _memberId != null;
  bool get unread => unreadCount > 0;
  int get unreadCount => _unreadCount;
  JamChatMessage? get latestMessage => _latestMessage;
  bool get expiredGap => _expiredGap;
  bool get canResync => _canResync;
  int get messageCount => _entries.length;
  JamChatEntry messageAt(int index) => _entries[index];
  int get lastOrder => _endOrder;
  int countThrough(int order) {
    var first = 0;
    var last = _entries.length;
    while (first < last) {
      final mid = (first + last) ~/ 2;
      if (_order[_entries[mid]]! <= order) {
        first = mid + 1;
      } else {
        last = mid;
      }
    }
    return first;
  }

  int get serverTime => _serverTime();
  bool isOwn(JamChatEntry entry) =>
      entry is JamChatMessage && entry.senderId == _memberId;
  JamChatMessage? get preview {
    final message = latestMessage;
    return _state == JamChatState.ready &&
            message != null &&
            message.sequence == _applied &&
            !isOwn(message) &&
            message.sequence > _dismissedPreview
        ? message
        : null;
  }

  String get draft => _draft;
  ValueListenable<List<String>> get typingMembers => _typingMembers;
  JamChatQuote? get quote => _quote;
  bool get canQuote => _supportsReplies && _state == JamChatState.ready;
  JamChatPending? get pending => _pending;
  int get _now => _clock.elapsedMilliseconds;
  bool get supportsSongs => _supportsSongs;
  bool get supportsMoments => _supportsMoments;
  bool get canShareMoment => _canCompose && _supportsMoments;
  bool get _canCompose =>
      _state == JamChatState.ready &&
      _pending == null &&
      (_quote == null || _supportsReplies);
  bool get canSend => _canCompose && _draft.trim().isNotEmpty;
  bool get canShareSong => _canCompose && _supportsSongs;
  bool get showRetry {
    final pending = _pending;
    return pending != null &&
        !pending._sending &&
        (pending._retryAt != null ||
            pending._error == 'CHAT_TEMPORARY' &&
                _now - pending._firstAttempt < _retryWindowMs);
  }

  bool get canRetry =>
      showRetry &&
      _state == JamChatState.ready &&
      (_pending?.song == null || _supportsSongs) &&
      (_pending?.moment == null || _supportsMoments) &&
      (_pending?.quote == null || _supportsReplies) &&
      _now >= (_pending!._retryAt ?? 0);
  bool get canSendWithoutQuote =>
      _state == JamChatState.ready &&
      (_pending?.song == null || _supportsSongs) &&
      (_pending?.moment == null || _supportsMoments) &&
      _pending?._error == 'CHAT_QUOTE_UNAVAILABLE';
  String? get feedback => _pending?._sending == true
      ? 'Sending…'
      : switch (_pending?._error) {
          'CHAT_INVALID_BODY' => 'Use up to 500 characters of plain text.',
          'CHAT_INVALID_ID' => 'This message could not be sent.',
          'CHAT_INVALID_MOMENT' => 'This moment could not be shared.',
          'CHAT_INVALID_SONG' => 'This song could not be shared.',
          'CHAT_ID_REUSED' => 'This message ID is already in use.',
          'CHAT_INVALID_QUOTE' => 'This message could not be quoted.',
          'CHAT_QUOTE_UNAVAILABLE' => 'The quoted message has expired.',
          'CHAT_RATE_LIMIT' => 'You’re sending messages too quickly.',
          'CHAT_BUFFER_FULL' => 'The room’s recent message buffer is full.',
          'CHAT_REQUEST_LIMIT' => 'Too many requests. Try again shortly.',
          'CHAT_NOT_SYNCED' => 'Chat is still connecting.',
          'CHAT_TEMPORARY' => 'Delivery could not be confirmed.',
          'CHAT_MEMBERSHIP' => 'Your room membership is unavailable.',
          'CHAT_ROOM_ENDED' => 'This room has ended.',
          null => _inputError,
          _ => 'This message could not be sent.',
        };

  void start(String memberId) {
    _memberId = memberId;
    notifyListeners();
  }

  void connect({
    required bool supported,
    bool supportsReplies = false,
    bool supportsActivity = false,
    bool supportsTyping = false,
    bool supportsImages = false,
    bool supportsSongs = false,
    bool supportsMoments = false,
  }) {
    _resetTyping();
    _supportsReplies = supportsReplies;
    _supportsTyping = supportsTyping;
    _supportsSongs = supported && supportsSongs;
    _supportsMoments = supported && supportsMoments;
    _media?.connect(supported: supported && supportsImages, ready: false);
    if (!supportsImages) _pruneImages(all: true);
    _state = supported ? JamChatState.loading : JamChatState.unavailable;
    _canResync = false;
    if (supported) {
      if (!_send({
        'type': 'chat_sync',
        if (_applied != null) 'after': _applied,
        if (supportsActivity) 'activityAfter': _activityApplied,
      })) {
        disconnect();
        return;
      }
      _syncTimer = Timer(const Duration(seconds: 7), _syncFailed);
    }
    notifyListeners();
  }

  void updateImageCapability(bool supported) {
    final media = _media;
    if (media == null || media.supported == supported) return;
    media.connect(supported: supported, ready: _state == JamChatState.ready);
    if (!supported && _pruneImages(all: true)) _publishOverview();
    notifyListeners();
  }

  void disconnect() {
    _resetTyping();
    _syncTimer?.cancel();
    _sendTimer?.cancel();
    _state = JamChatState.reconnecting;
    _media?.disconnect();
    _canResync = false;
    if (_pending case final pending? when pending._sending) {
      pending._sending = false;
      pending._error = 'CHAT_TEMPORARY';
      _scheduleRetryUpdate(pending._firstAttempt + _retryWindowMs);
    }
    notifyListeners();
  }

  void reset() {
    _media?.reset();
    _resetTyping();
    _cancelTimers();
    _memberId = null;
    _state = JamChatState.loading;
    _entries.clear();
    _photoDeadlines.clear();
    _momentDeadlines.clear();
    _draft = '';
    _quote = null;
    _supportsReplies = false;
    _supportsTyping = false;
    _supportsSongs = false;
    _supportsMoments = false;
    _applied = null;
    _activityApplied = 0;
    _lastRead = _syncedCount = _unreadCount = _dismissedPreview = 0;
    _latestMessage = null;
    _nextExpiry = null;
    _pending = null;
    _inputError = null;
    _expiredGap = _canResync = false;
    notifyListeners();
  }

  void _cancelTimers() {
    _sendTimer?.cancel();
    _syncTimer?.cancel();
    _retryTimer?.cancel();
    _richTimer?.cancel();
  }

  void reconnect() => _recover();

  void receive(JamJson data) {
    if (!active) return;
    try {
      switch (data['type']) {
        case 'chat_replay' when _state == JamChatState.loading:
          if (data['complete'] == true) {
            _syncTimer?.cancel();
            _applied = math.max(_applied ?? 0, data['highWater'] as int);
            _activityApplied = math.max(
              _activityApplied,
              data['activityHighWater'] as int? ?? 0,
            );
            _expiredGap = data['expiredGap'] == true;
            _state = JamChatState.ready;
            if (_media case final media?) {
              media.connect(supported: media.supported, ready: true);
            }
            _publishOverview();
          } else if (data['activities'] case final List activities) {
            for (final activity in activities.cast<JamJson>()) {
              _addActivity(JamChatActivity.fromJson(activity));
            }
          } else {
            final page = (data['messages'] as List)
                .cast<JamJson>()
                .map(JamChatMessage.fromJson)
                .toList();
            for (final message in page) {
              _add(message);
            }
          }
        case 'chat_message' when _state == JamChatState.ready:
          final message = JamChatMessage.fromJson(data['message'] as JamJson);
          if (message.sequence > (_applied ?? 0) + 1) {
            _recover();
            return;
          }
          _add(message);
          _removeTyper(message.senderId);
          _publishOverview();
        case 'chat_typing':
          if (data['memberId'] case final String memberId
              when _supportsTyping &&
                  _state == JamChatState.ready &&
                  memberId != _memberId) {
            _receiveTyping(memberId, data['active']);
          }
          return;
        case 'chat_activity' when _state == JamChatState.ready:
          final activity = JamChatActivity.fromJson(
            data['activity'] as JamJson,
          );
          if (activity.sequence > _activityApplied + 1) {
            _recover();
            return;
          }
          _addActivity(activity);
          _syncedCount = _entries.length;
        case 'chat_ack'
            when _pending != null && data['clientId'] == _pending!._id:
          if ((data['sequence'] as int) > (_applied ?? 0)) {
            _recover();
            return;
          }
          _confirmPending();
        case 'chat_error':
          if (data['clientId'] == null && _state == JamChatState.loading) {
            _syncFailed();
            return;
          }
          if (_pending case final pending?
              when data['clientId'] == pending._id) {
            _sendTimer?.cancel();
            pending._sending = false;
            pending._error = data['code'] as String;
            final delay = data['retryAfterMs'] as int?;
            pending._retryAt = delay == null ? null : _now + delay;
            _scheduleRetryUpdate(
              pending._retryAt ?? pending._firstAttempt + _retryWindowMs,
            );
          }
      }
    } on TypeError {
      _syncFailed();
      return;
    } on FormatException {
      _syncFailed();
      return;
    }
    notifyListeners();
  }

  void _syncFailed() {
    _resetTyping();
    _syncTimer?.cancel();
    _state = JamChatState.unavailable;
    _media?.disconnect();
    _canResync = true;
    notifyListeners();
  }

  void _add(JamChatMessage message) {
    final own = isOwn(message);
    if (own) {
      if (_pending?._id == message.clientId) _confirmPending();
      _media?.confirm(message.clientId);
    }
    if (message.sequence <= (_applied ?? 0)) return;
    _applied = message.sequence;
    if (message.image != null || message.moment != null) {
      if (message.expiresAt <= _serverTime()) return;
      (message.moment == null ? _photoDeadlines : _momentDeadlines).add(
        message.expiresAt,
      );
    }
    _order[message] = ++_endOrder;
    _entries.add(message);
    if (message.quote?.photoExpiresAt case final expiry?) {
      _photoDeadlines.add(expiry);
    }
  }

  void _addActivity(JamChatActivity activity) {
    if (activity.sequence <= _activityApplied) return;
    _order[activity] = ++_endOrder;
    _entries.add(activity);
    _activityApplied = activity.sequence;
  }

  void _publishOverview() {
    // Replay can span several frames. Keep the last complete preview visible
    // until catch-up finishes.
    _syncedCount = _entries.length;
    final now = _serverTime();
    if (_photoDeadlines.any((expiry) => expiry <= now)) _pruneImages();
    if (_momentDeadlines.any((expiry) => expiry <= now)) _pruneMoments();
    _refreshOverview();
    _scheduleRichExpiry();
  }

  void _refreshOverview() {
    _latestMessage = null;
    _unreadCount = 0;
    final now = _serverTime();
    JamChatMessage? oldestUnread;
    for (var index = _syncedCount - 1; index >= 0; index--) {
      final entry = _entries[index];
      if (entry is! JamChatMessage || entry.expiresAt <= now) continue;
      final message = entry;
      _latestMessage ??= message;
      if (message.sequence <= _lastRead) break;
      if (!isOwn(message)) {
        _unreadCount++;
        oldestUnread = message;
      }
    }
    final expiring = oldestUnread ?? _latestMessage;
    _nextExpiry = expiring?.expiresAt;
  }

  void _scheduleRichExpiry() {
    _richTimer?.cancel();
    final media = _media;
    if (media?.supported == true) media!.updateTime();
    final now = _serverTime();
    _photoDeadlines.removeWhere((expiry) => expiry <= now);
    _momentDeadlines.removeWhere((expiry) => expiry <= now);
    if (_photoDeadlines.isEmpty && _momentDeadlines.isEmpty) return;
    final next = [
      if (_photoDeadlines.isNotEmpty)
        math.min(1000, _photoDeadlines.reduce(math.min) - now),
      if (_momentDeadlines.isNotEmpty) _momentDeadlines.reduce(math.min) - now,
    ].reduce(math.min);
    _richTimer = Timer(Duration(milliseconds: next), refreshExpiry);
  }

  void revokePhoto(String id) {
    if (_pruneImages(id: id)) {
      _refreshOverview();
      notifyListeners();
    }
  }

  bool _pruneImages({bool all = false, String? id}) {
    final now = _serverTime();
    var index = 0;
    var synced = _syncedCount;
    final previousCount = _entries.length;
    _entries.removeWhere((entry) {
      final remove =
          entry is JamChatMessage &&
          entry.image != null &&
          (all || entry.image!.id == id || entry.expiresAt <= now);
      if (remove && index < _syncedCount) synced--;
      index++;
      return remove;
    });
    _syncedCount = synced;
    return _entries.length != previousCount;
  }

  bool _pruneMoments() {
    final now = _serverTime();
    var index = 0;
    var synced = _syncedCount;
    final previousCount = _entries.length;
    _entries.removeWhere((entry) {
      final remove =
          entry is JamChatMessage &&
          entry.moment != null &&
          entry.expiresAt <= now;
      if (remove && index < _syncedCount) synced--;
      index++;
      return remove;
    });
    _syncedCount = synced;
    return _entries.length != previousCount;
  }

  void refreshExpiry() {
    final now = _serverTime();
    final removedImage =
        _photoDeadlines.any((expiry) => expiry <= now) && _pruneImages();
    final removedMoment =
        _momentDeadlines.any((expiry) => expiry <= now) && _pruneMoments();
    if (_photoDeadlines.isNotEmpty || _momentDeadlines.isNotEmpty) {
      _scheduleRichExpiry();
    }
    if (removedImage ||
        removedMoment ||
        (_nextExpiry != null && now >= _nextExpiry!)) {
      _refreshOverview();
      notifyListeners();
    }
  }

  void markRead() {
    if (_state != JamChatState.ready || _lastRead == _applied) return;
    final wasUnread = unread;
    _lastRead = _applied ?? 0;
    _refreshOverview();
    if (wasUnread) notifyListeners();
  }

  void dismissPreview(JamChatMessage message) {
    _dismissedPreview = math.max(_dismissedPreview, message.sequence);
    notifyListeners();
  }

  void setDraft(String value, {bool announceTyping = true}) {
    if (!active) return;
    if (value != _draft) {
      _updateTyping(announceTyping && value.trim().isNotEmpty);
    }
    _draft = value;
    _inputError = null;
    notifyListeners();
  }

  void _updateTyping(bool composing) {
    if (!_supportsTyping || _state != JamChatState.ready) return;
    if (!composing) {
      stopTyping();
      return;
    }
    if (_typingCooldown == null) {
      if (!_send({'type': 'chat_typing', 'active': true})) {
        _clearTypingTimers();
        return;
      }
      _typingCooldown = Timer(_typingRefresh, () => _typingCooldown = null);
    }
    _typingIdleTimer?.cancel();
    _typingIdleTimer = Timer(_typingIdle, stopTyping);
  }

  void stopTyping() {
    final wasTyping = _typingIdleTimer != null;
    _clearTypingTimers();
    if (wasTyping && _state == JamChatState.ready) {
      _send({'type': 'chat_typing', 'active': false});
    }
  }

  void _clearTypingTimers() {
    _typingIdleTimer?.cancel();
    _typingIdleTimer = null;
    _typingCooldown?.cancel();
    _typingCooldown = null;
  }

  void _receiveTyping(String memberId, Object? active) {
    if (active == false) {
      _removeTyper(memberId);
    } else if (active == true) {
      final previous = _typingLeases[memberId];
      previous?.cancel();
      _typingLeases[memberId] = Timer(
        _typingLease,
        () => _removeTyper(memberId),
      );
      if (previous == null) _typingMembers.value = _typingLeases.keys.toList();
    }
  }

  void _removeTyper(String memberId) {
    final lease = _typingLeases.remove(memberId);
    if (lease == null) return;
    lease.cancel();
    _typingMembers.value = _typingLeases.keys.toList();
  }

  void _resetTyping() {
    _clearTypingTimers();
    for (final lease in _typingLeases.values) {
      lease.cancel();
    }
    _typingLeases.clear();
    _typingMembers.value = const [];
  }

  void quoteMessage(JamChatMessage message) {
    if (!canQuote) return;
    _quote = JamChatQuote(
      message.sequence,
      message.senderName,
      message.moment?.excerpt ??
          message.song?.title ??
          (message.image != null ? 'Photo' : message.body),
      photoExpiresAt: message.image?.expiresAt,
    );
    notifyListeners();
  }

  void cancelQuote() {
    _quote = null;
    notifyListeners();
  }

  bool submit() {
    if (!canSend) return false;
    final body = jamChatText(_draft);
    if (body == null) {
      _inputError = 'Use up to 500 characters of plain text.';
      notifyListeners();
      return false;
    }
    stopTyping();
    _draft = '';
    _pending = JamChatPending(body, _now, quote: _quote);
    _quote = null;
    _sendPending(_pending!);
    return true;
  }

  bool submitPhoto(
    JamPhoto photo,
    String caption,
    JamChatQuote? quote,
    JamMediaAccess owner,
  ) {
    final body = jamChatText(caption);
    if (body == null ||
        !(_media?.submit(photo, body, quote?.sequence, owner) ?? false)) {
      return false;
    }
    if (identical(_quote, quote)) _quote = null;
    notifyListeners();
    return true;
  }

  bool submitSong(JamJson song) {
    if (!canShareSong) return false;
    stopTyping();
    _pending = JamChatPending('', _now, quote: _quote, song: song);
    _quote = null;
    _sendPending(_pending!);
    return true;
  }

  bool submitMoment(JamMoment moment, String caption, JamChatQuote? quote) {
    final body = jamChatText(caption);
    if (!canShareMoment ||
        body == null ||
        moment.toJson() == null ||
        (quote != null && !_supportsReplies)) {
      return false;
    }
    stopTyping();
    _pending = JamChatPending(body, _now, quote: quote, moment: moment);
    _sendPending(_pending!);
    return true;
  }

  void retry() {
    if (canRetry) _sendPending(_pending!);
  }

  void sendWithoutQuote() {
    if (!canSendWithoutQuote) return;
    final pending = _pending!;
    if (pending.moment != null && identical(_quote, pending.quote)) {
      _quote = null;
    }
    _pending = JamChatPending(
      pending.body,
      _now,
      song: pending.song,
      moment: pending.moment,
    );
    _sendPending(_pending!);
  }

  void _sendPending(JamChatPending pending) {
    _retryTimer?.cancel();
    if (pending._retryAt != null) pending._firstAttempt = _now;
    pending._retryAt = null;
    pending._error = null;
    pending._sending = _send({
      'type': 'chat_send',
      'clientId': pending._id,
      'body': pending.body,
      'song': ?pending.song,
      'moment': ?pending.moment?.toJson(),
      if (pending.quote case final quote?) 'replyTo': quote.sequence,
    });
    if (pending._sending) {
      _sendTimer = Timer(
        const Duration(seconds: 5),
        () => _unconfirmed(pending),
      );
    } else {
      _unconfirmed(pending);
      return;
    }
    notifyListeners();
  }

  void _unconfirmed(JamChatPending pending) {
    pending._sending = false;
    pending._error = 'CHAT_TEMPORARY';
    _scheduleRetryUpdate(pending._firstAttempt + _retryWindowMs);
    notifyListeners();
  }

  void _scheduleRetryUpdate(int time) {
    _retryTimer?.cancel();
    if (time > _now) {
      _retryTimer = Timer(Duration(milliseconds: time - _now), notifyListeners);
    }
  }

  void dismiss() {
    if (_pending?._sending != false) return;
    _clearPending();
    notifyListeners();
  }

  void _confirmPending() {
    if (_pending?.moment != null && identical(_quote, _pending?.quote)) {
      _quote = null;
    }
    _clearPending();
  }

  void _clearPending() {
    _sendTimer?.cancel();
    _retryTimer?.cancel();
    _pending = null;
  }

  @override
  void dispose() {
    _cancelTimers();
    _resetTyping();
    _typingMembers.dispose();
    super.dispose();
  }
}

String? jamChatText(String value) {
  final text = value.replaceAll(RegExp(r'\r\n?'), '\n');
  final body = text.trim();
  if (_invalidControls.hasMatch(text) ||
      body.runes.length > _bodyCodePoints ||
      utf8.encode(body).length > _bodyBytes) {
    return null;
  }
  return body;
}
