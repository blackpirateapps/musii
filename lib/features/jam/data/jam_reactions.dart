import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/jam_protocol.dart';

typedef JamReactionChange = ({
  String memberId,
  String displayName,
  JamReaction? reaction,
});

class JamReactions extends ChangeNotifier {
  JamReactions({required bool Function(JamJson) send}) : _send = send;

  final bool Function(JamJson) _send;
  final _changes = StreamController<JamReactionChange?>.broadcast(sync: true);
  JamReactionState? _state;
  Set<String> _members = {};
  bool _supported = false;
  bool _connected = false;
  ({String id, JamReaction? reaction})? _pending;
  ({JamReaction? reaction})? _queued;
  Timer? _timeout;

  Stream<JamReactionChange?> get changes => _changes.stream;
  bool get enabled => _supported && _connected && _state != null;

  JamReaction? get selected {
    if (_queued case final queued?) return queued.reaction;
    if (_pending case final pending?) return pending.reaction;
    return _state?.selected;
  }

  int count(JamReaction reaction) {
    final authoritative = _state?.selected;
    return (_state?.counts[reaction] ?? 0) +
        (selected == reaction ? 1 : 0) -
        (authoritative == reaction ? 1 : 0);
  }

  void sync(
    JamSnapshot room, {
    required bool connected,
    bool authoritative = true,
  }) {
    final supported = _supported;
    final enabled = this.enabled;
    final previous = _state;
    _supported = room.supportsReactions;
    _connected = connected;
    if (authoritative) _state = room.reactions;
    final members = room.members.map((member) => member.id).toSet();
    if (previous?.roundId != _state?.roundId) {
      _clearPending();
      _changes.add(null);
    } else {
      for (final id in _members.difference(members)) {
        _changes.add((memberId: id, displayName: '', reaction: null));
      }
    }
    _members = members;
    if (supported != _supported ||
        enabled != this.enabled ||
        previous?.selected != _state?.selected ||
        !mapEquals(previous?.counts, _state?.counts)) {
      notifyListeners();
    }
  }

  void toggle(JamReaction reaction) {
    if (!enabled) return;
    final desired = selected == reaction ? null : reaction;
    if (_pending != null) {
      _queued = (reaction: desired);
    } else {
      _submit(desired);
    }
    notifyListeners();
  }

  void _submit(JamReaction? reaction) {
    final state = _state!;
    final commandId = jamId();
    _pending = (id: commandId, reaction: reaction);
    final frame = {
      'type': 'song_react',
      'commandId': commandId,
      'roundId': state.roundId,
      'entryId': state.entryId,
      'expectedVersion': state.version,
      'reaction': reaction?.name,
    };
    if (!_send(frame)) {
      _clearPending();
      return;
    }
    // A retry uses the same intent and version. Keep only one queued intent.
    _timeout = Timer(const Duration(seconds: 2), () {
      if (_send(frame)) {
        _timeout = Timer(const Duration(seconds: 3), () {
          _clearPending();
          notifyListeners();
        });
      } else {
        _clearPending();
        notifyListeners();
      }
    });
  }

  void receive(JamJson frame) {
    if (!_supported || _state == null) return;
    final commandId = frame['commandId'];
    final acknowledges = commandId != null && commandId == _pending?.id;
    if (frame['type'] == 'song_reaction_error') {
      if (!acknowledges) return;
      if (frame['state'] case final JamJson state) _accept(state);
      _clearPending();
      notifyListeners();
      return;
    }
    if (!_accept(frame)) return;
    if (frame['change']
        case {
          'memberId': final String id,
          'displayName': final String name,
          'reaction': final value,
        }
        when _connected && _members.contains(id)) {
      _changes.add((
        memberId: id,
        displayName: name,
        reaction: JamReaction.parse(value),
      ));
    }
    if (acknowledges) {
      final queued = _queued;
      _clearPending();
      if (enabled && queued != null && queued.reaction != _state?.selected) {
        _submit(queued.reaction);
      }
    }
    notifyListeners();
  }

  bool _accept(JamJson data) {
    final state = JamReactionState.fromJson(data);
    if (state.roundId != _state?.roundId ||
        state.entryId != _state?.entryId ||
        state.version < _state!.version) {
      return false;
    }
    _state = state;
    return true;
  }

  void _clearPending() {
    _timeout?.cancel();
    _timeout = null;
    _pending = null;
    _queued = null;
  }

  void disconnect() {
    _connected = false;
    _clearPending();
    _changes.add(null);
    notifyListeners();
  }

  void reset() {
    _supported = false;
    _state = null;
    _members = {};
    disconnect();
  }

  @override
  void dispose() {
    _clearPending();
    unawaited(_changes.close());
    super.dispose();
  }
}
