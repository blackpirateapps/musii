import {
  type Anchor, type Command, type Credit, type Entry, type Role, type Snapshot, type Ack, type QueueMove,
  type CollectionData, type SongTurn, type Track, type TurnData, type TurnAction, isTurnAction,
  coalescesTrackChange, encoder, maxMessageBytes, maxQueueEntries, graceMs, idleMs, maxRoomMs, terminalMs, project, id, trackChangeQuietMs,
} from './protocol';

type Invite = { hash: string; expires: number; nonce?: string };
type PlaybackView = Pick<Room, 'active' | 'currentTrack'>;

export type Member = {
  memberId: string; role: Role; displayName: string; hash: string;
  socketId: string | null; deadline: number;
  tickets: { hash: string; expires: number; songTurn?: boolean }[];
  songTurn?: boolean;
  ticketUse: number[];
  commandUse: number[];
  invite?: Invite;
  legacyInvite?: Invite;
  inviteVersion?: number;
};
export type Room = {
  roomId: string; clockEpoch: string; revision: number; playbackRevision: number;
  createdAt: number; activityAt: number;
  invite: Invite | null;
  inviteVersion?: number;
  guestControls?: boolean;
  songTurn?: SongTurn | null;
  songTurnRevision?: number;
  members: Member[];
  active: Anchor | null; pending: Anchor | null; natural: boolean;
  currentTrack: Entry | null; queue: Entry[];
  history?: Entry[];
  trackChange?: {
    senderId: string; publishAt: number; firstRevision: number;
    shared: PlaybackView; privateViews: { memberId: string; view: PlaybackView }[];
  };
  outcomes: { memberId: string; commandId: string; payload: string; expires: number; ack: Ack }[];
};
export type Terminal = { reason: string; until: number };
export type State = Room | Terminal;
export const isTerminal = (state: State): state is Terminal => 'reason' in state;
const queueBudget = maxMessageBytes - 2000;

export function inviteVersion(room: Room, sender?: Member): number {
  return sender?.inviteVersion ?? room.inviteVersion ?? 0;
}

export function bumpInviteVersion(room: Room, sender: Member) {
  sender.inviteVersion = inviteVersion(room, sender) + 1;
}

export function snapshot(room: Room, memberId?: string, supportsTurns = false): Snapshot {
  const change = room.trackChange;
  const view = change && change.senderId !== memberId
    ? change.privateViews.find((item) => item.memberId === memberId)?.view ?? change.shared
    : room;
  return {
    type: 'room_snapshot', roomId: room.roomId, clockEpoch: room.clockEpoch,
    revision: room.revision, playbackRevision: room.playbackRevision,
    guestControls: room.guestControls ?? false,
    inviteVersion: inviteVersion(room, room.members.find((item) => item.memberId === memberId)),
    canGoPrevious: view === room && !!room.history?.length && !previousBlocked(room),
    collectionPlayback: true,
    clearUpNext: true,
    chat: true,
    ...(supportsTurns ? {
      songTurn: room.guestControls ? room.songTurn ?? null : null, songTurnRevision: room.songTurnRevision ?? 0,
    } : {}),
    active: view.active, pending: view === room ? room.pending : null,
    currentTrack: supportsTurns || !view.currentTrack ? view.currentTrack : legacyEntry(view.currentTrack),
    queue: supportsTurns ? room.queue : room.queue.map(legacyEntry),
    members: room.members.map(({ memberId, role, displayName, socketId, songTurn }) => ({
      memberId, role, displayName, connected: socketId !== null,
      ...(supportsTurns ? { songTurn: songTurn === true } : {}),
    })),
  };
}

function legacyEntry(entry: Entry): Entry {
  if (!entry.addedBy && !entry.pickedBy) return entry;
  const { addedBy, pickedBy, ...track } = entry;
  return track;
}

function credit({ memberId, displayName }: Member): Credit { return { memberId, displayName }; }

export function attributedEntry(track: Track, sender: Member): Entry {
  return {
    videoId: track.videoId, title: track.title, artist: track.artist, durationMs: track.durationMs,
    entryId: id(9), addedBy: credit(sender),
  };
}

export function setSongTurn(room: Room, songTurn: SongTurn | null) {
  room.songTurn = songTurn;
  room.songTurnRevision = (room.songTurnRevision ?? 0) + 1;
}

export function member(role: Role, displayName: string, hash: string, now: number): Member {
  return {
    memberId: id(), role, displayName, hash, socketId: null, deadline: now + graceMs,
    tickets: [], ticketUse: [], commandUse: [],
  };
}

export const end = (reason: string, now: number): Terminal => ({ reason, until: now + terminalMs });

export function anchor(entry: Entry, positionMs: number, effectiveAtServerMs: number, playing: boolean,
  positionSyncId = id()): Anchor {
  return {
    transitionId: id(), positionSyncId, entryId: entry.entryId, videoId: entry.videoId, durationMs: entry.durationMs,
    positionMs: Math.max(0, Math.min(entry.durationMs, positionMs)), effectiveAtServerMs, playing,
  };
}

export function removeMembers(room: Room, members: Member[]) {
  if (!members.length) return;
  const ids = new Set(members.map(({ memberId }) => memberId));
  room.members = room.members.filter((item) => !ids.has(item.memberId));
  if (room.songTurn && ids.has(room.songTurn.memberId)) setSongTurn(room, null);
  room.outcomes = room.outcomes.filter((item) => !ids.has(item.memberId));
  if (room.trackChange) {
    room.trackChange.privateViews = room.trackChange.privateViews.filter((item) => !ids.has(item.memberId));
  }
  room.revision++;
}

function schedule(room: Room, next: Anchor | null, natural = false) {
  room.pending = next;
  room.natural = natural;
  room.revision++;
  room.playbackRevision++;
}

function trackEnd(active: Anchor): number {
  return active.effectiveAtServerMs + active.durationMs - active.positionMs;
}

export function deadline(state: State): number {
  if (isTerminal(state)) return state.until;
  const playback = state.pending?.effectiveAtServerMs ??
    (!state.trackChange && state.active?.playing ? trackEnd(state.active) - 1500 : Infinity);
  return Math.min(
    state.createdAt + maxRoomMs,
    !state.active?.playing ? state.activityAt + idleMs : Infinity,
    playback, state.trackChange?.publishAt ?? Infinity, state.invite?.expires ?? Infinity,
    ...state.members.map((m) => m.deadline),
    ...state.members.map((m) => m.invite?.expires ?? Infinity),
    ...state.members.map((m) => m.legacyInvite?.expires ?? Infinity),
  );
}

function naturalTransition(room: Room, at: number) {
  const head = room.queue[0];
  schedule(room, head ? anchor(head, 0, at, true) : anchor(room.currentTrack!, room.active!.durationMs, at, false), true);
}

function rememberCurrent(room: Room) {
  if (!room.currentTrack) return;
  const history = room.history ??= [];
  history.push(room.currentTrack);
  if (history.length > 50) history.shift();
}

export function advance(room: Room, now: number): Room | Terminal {
  if (now >= room.createdAt + maxRoomMs) return end('ROOM_EXPIRED', now);
  if (room.members[0].deadline <= now) return end('HOST_DISCONNECTED', now);
  removeMembers(room, room.members.filter((item) => item.role === 'guest' && item.deadline <= now));
  if (room.invite && room.invite.expires <= now) {
    room.invite = null;
    bumpInviteVersion(room, room.members[0]);
    room.revision++;
  }
  for (const item of room.members) {
    if (item.invite && item.invite.expires <= now) {
      delete item.invite;
      bumpInviteVersion(room, item);
      room.revision++;
    }
    if (item.legacyInvite && item.legacyInvite.expires <= now) {
      delete item.legacyInvite;
      bumpInviteVersion(room, item);
      room.revision++;
    }
  }
  if (room.trackChange && room.trackChange.publishAt <= now) {
    delete room.trackChange;
    room.revision++;
  }

  // An alarm can wake after multiple absolute track boundaries.
  while (true) {
    if (room.pending && room.pending.effectiveAtServerMs <= now) {
      const next = room.pending;
      const index = room.queue.findIndex(({ entryId }) => entryId === next.entryId);
      if (index !== -1) {
        rememberCurrent(room);
        room.currentTrack = room.queue.splice(index, 1)[0];
      }
      room.active = next;
      room.pending = null;
      room.natural = false;
      if (!next.playing) room.activityAt = Math.max(room.activityAt, next.effectiveAtServerMs);
      room.revision++;
      room.playbackRevision++;
    } else if (!room.pending && !room.trackChange && room.active?.playing && trackEnd(room.active) - 1500 <= now) {
      naturalTransition(room, trackEnd(room.active));
    } else {
      break;
    }
  }
  if (!room.active?.playing && now >= room.activityAt + idleMs) return end('ROOM_IDLE', now);
  return room;
}

function changeTrack(room: Room, sender: Member, next: Anchor, entry: Entry, now: number) {
  const view = { active: room.active, currentTrack: room.currentTrack };
  const change = room.trackChange ??= {
    senderId: sender.memberId, publishAt: now, firstRevision: room.playbackRevision,
    shared: view, privateViews: [],
  };
  if (change.senderId !== sender.memberId) {
    change.privateViews = change.privateViews.filter((item) =>
      item.memberId !== sender.memberId && item.memberId !== change.senderId);
    if (room.members.some((item) => item.memberId === change.senderId)) {
      change.privateViews.push({ memberId: change.senderId, view });
    }
  }
  change.senderId = sender.memberId;
  change.publishAt = now + trackChangeQuietMs;
  if (room.currentTrack?.entryId !== entry.entryId) rememberCurrent(room);
  replacePlayback(room, next, entry);
}

function replacePlayback(room: Room, next: Anchor, entry: Entry) {
  room.active = next;
  room.currentTrack = entry;
  room.pending = null;
  room.natural = false;
  room.revision++;
  room.playbackRevision++;
}

function queueChanged(room: Room, oldHead: Entry | undefined) {
  room.revision++;
  const pending = room.pending;
  const head = room.queue[0];
  if (!pending || oldHead?.entryId === head?.entryId) return;
  if (room.natural) {
    naturalTransition(room, pending.effectiveAtServerMs);
  } else if (pending.entryId === oldHead?.entryId) {
    schedule(room, head ? anchor(head, 0, pending.effectiveAtServerMs, true) : null);
  }
}

function previousBlocked(room: Room): string | undefined {
  if (!room.currentTrack) return;
  if (room.queue.length >= maxQueueEntries) return 'QUEUE_FULL';
  // Compare the queue alone against the budget, reserving the remaining wire
  // space for the new current track, anchors and the roster.
  if (encoder.encode(JSON.stringify([room.currentTrack, ...room.queue].map(legacyEntry))).length > queueBudget) {
    return 'QUEUE_METADATA_LIMIT';
  }
}

function editQueue(room: Room, cmd: Command): string | undefined {
  const head = room.queue[0];
  if (cmd.action === 'clearUpNext') {
    if (head) {
      room.queue = [];
      queueChanged(room, head);
    }
    return;
  }
  const { entryId } = cmd.data as { entryId: string };
  const index = room.queue.findIndex((entry) => entry.entryId === entryId);
  if (index === -1) return 'STALE_QUEUE';
  switch (cmd.action) {
    case 'removeEntry':
      room.queue.splice(index, 1);
      break;
    case 'playNext':
      if (index === 0) return 'STALE_QUEUE';
      room.queue.unshift(room.queue.splice(index, 1)[0]);
      break;
    case 'moveEntry': {
      const { neighborId, placement } = cmd.data as QueueMove;
      const neighbor = room.queue.findIndex((entry) => entry.entryId === neighborId);
      if (neighbor === -1 || neighbor === index) return 'STALE_QUEUE';
      const target = neighbor - Number(index < neighbor) + Number(placement === 'after');
      if (index === target) return;
      room.queue.splice(target, 0, room.queue.splice(index, 1)[0]);
      break;
    }
  }
  queueChanged(room, head);
}

function applyTurn(room: Room, sender: Member, action: TurnAction, data: TurnData, now: number): string | undefined {
  if (!room.guestControls) return 'TURN_DISABLED';
  if (!sender.socketId || !sender.songTurn) return 'TURN_UNAVAILABLE';
  const active = room.songTurn;
  if (action === 'giveTurn' || action === 'endTurn') {
    if (sender.role !== 'host') return 'HOST_ONLY';
  } else if (active?.memberId !== sender.memberId) {
    return 'TURN_STALE';
  }
  if (data.assignmentId !== (active?.assignmentId ?? null)) return 'TURN_STALE';
  if (!active && data.expectedTurnRevision !== (room.songTurnRevision ?? 0)) return 'TURN_STALE';

  if (action === 'pickTurn') {
    const error = pickTurn(room, sender, data.track!, now);
    if (error) return error;
    setSongTurn(room, null);
  } else if (action === 'endTurn') {
    setSongTurn(room, null);
    room.revision++;
  } else {
    if (action === 'giveTurn' && active?.memberId === data.targetId) return;
    const target = room.members.find((item) => item.memberId === data.targetId);
    if (!target?.socketId || !target.songTurn || target.memberId === sender.memberId) return 'TURN_UNAVAILABLE';
    setSongTurn(room, { assignmentId: id(), memberId: target.memberId });
    room.revision++;
  }
  room.activityAt = now;
}

function pickTurn(room: Room, sender: Member, track: Track, now: number): string | undefined {
  const index = room.queue.findIndex((entry) => entry.videoId === track.videoId);
  if (index === -1 && room.queue.length >= maxQueueEntries) return 'QUEUE_FULL';
  const head = room.queue[0];
  const existing = room.queue[index];
  const pending = room.pending;
  // Leave time for clients to receive a replacement before their scheduled boundary.
  const changesPending = pending && pending.entryId !== existing?.entryId &&
    (room.natural || pending.entryId !== room.currentTrack?.entryId);
  if (room.trackChange || (changesPending &&
      (pending.effectiveAtServerMs - now <= 250 || (!room.natural && pending.entryId !== head?.entryId)))) {
    return 'TURN_TRANSITION';
  }
  const entry = existing ? { ...existing, pickedBy: credit(sender) } : attributedEntry(track, sender);
  const queue = room.queue.slice();
  if (existing) queue.splice(index, 1);
  queue.unshift(entry);
  if (!existing && encoder.encode(JSON.stringify(snapshot({ ...room, queue }))).length > queueBudget) {
    return 'QUEUE_METADATA_LIMIT';
  }
  room.queue = queue;
  queueChanged(room, head);
}

function fitsQueue(room: Room) {
  // Leave room for pending playback, current track metadata, and additional members.
  return encoder.encode(JSON.stringify(snapshot(room, room.trackChange?.senderId))).length <= queueBudget;
}

export function addCollection(room: Room, sender: Member, tracks: Track[], play: boolean, now: number) {
  const head = room.queue[0];
  if (play) {
    const entry = attributedEntry(tracks[0], sender);
    changeTrack(room, sender, anchor(entry, 0, now, true), entry, now);
  }
  const start = play ? 1 : 0;
  let addedTracks = start;
  let limit: 'QUEUE_FULL' | 'QUEUE_METADATA_LIMIT' | undefined;
  for (const track of tracks.slice(start)) {
    if (room.queue.length >= maxQueueEntries) {
      limit = 'QUEUE_FULL';
      break;
    }
    const index = play ? addedTracks - start : room.queue.length;
    room.queue.splice(index, 0, attributedEntry(track, sender));
    if (!fitsQueue(room)) {
      room.queue.splice(index, 1);
      limit = 'QUEUE_METADATA_LIMIT';
      break;
    }
    addedTracks++;
  }
  if (addedTracks === 0) return limit;
  if (addedTracks > start) queueChanged(room, head);
  room.activityAt = now;
  return { addedTracks };
}

export function applyCommand(room: Room, sender: Member, cmd: Command, now: number): string | { addedTracks: number } | undefined {
  if (isTurnAction(cmd.action)) return applyTurn(room, sender, cmd.action, cmd.data as TurnData, now);
  if (cmd.action === 'enqueueCollection') {
    return addCollection(room, sender, (cmd.data as CollectionData).tracks, false, now);
  }
  if (cmd.action === 'enqueue') {
    if (room.queue.length >= maxQueueEntries) return 'QUEUE_FULL';
    const head = room.queue[0];
    const entry = attributedEntry(cmd.data as Track, sender);
    room.queue.push(entry);
    if (!fitsQueue(room)) {
      room.queue.pop();
      return 'QUEUE_METADATA_LIMIT';
    }
    queueChanged(room, head);
  } else {
    if (sender.role !== 'host' && !room.guestControls) return 'HOST_ONLY';
    if (cmd.action === 'playNext' || cmd.action === 'removeEntry' || cmd.action === 'moveEntry' || cmd.action === 'clearUpNext') {
      const error = editQueue(room, cmd);
      if (!error) room.activityAt = now;
      return error;
    }
    const change = room.trackChange;
    const version = cmd.expectedPlaybackRevision;
    const switching = coalescesTrackChange(cmd.action) || cmd.action === 'playCollection';
    const rapidSwitch = switching && change && version !== undefined &&
      version >= change.firstRevision && version <= room.playbackRevision;
    if (version !== room.playbackRevision && !rapidSwitch) return 'STALE_PLAYBACK';
    if (change && !switching && change.senderId !== sender.memberId) return 'STALE_PLAYBACK';
    if (cmd.action === 'playCollection') {
      return addCollection(room, sender, (cmd.data as CollectionData).tracks, true, now);
    }
    const active = room.active;
    const current = room.currentTrack;
    const head = room.queue[0];
    const at = now + 750;
    const pos = active ? project(active, now) : 0;
    switch (cmd.action) {
      case 'playNow': {
        const { entryId } = cmd.data as { entryId: string };
        const index = room.queue.findIndex((entry) => entry.entryId === entryId);
        if (index === -1) return 'STALE_QUEUE';
        const entry = room.queue.splice(index, 1)[0];
        rememberCurrent(room);
        delete room.trackChange;
        replacePlayback(room, anchor(entry, 0, now, true), entry);
        break;
      }
      case 'previous': {
        const entry = room.history?.at(-1);
        if (!entry) return 'HISTORY_EMPTY';
        const blocked = previousBlocked(room);
        if (blocked) return blocked;
        if (current) room.queue.unshift(current);
        room.history!.pop();
        delete room.trackChange;
        replacePlayback(room, anchor(entry, 0, now, true), entry);
        break;
      }
      case 'playTrack': {
        const entry = attributedEntry(cmd.data as Track, sender);
        changeTrack(room, sender, anchor(entry, 0, now, true), entry, now);
        break;
      }
      case 'next':
        if (head) {
          room.queue.shift();
          changeTrack(room, sender, anchor(head, 0, now, true), head, now);
        } else if (current) {
          if (active?.playing || pos < current.durationMs) {
            changeTrack(room, sender, anchor(current, current.durationMs, now, false), current, now);
          }
        } else return 'QUEUE_EMPTY';
        break;
      case 'play':
        if (current && pos < current.durationMs) {
          const startPosition = active?.playing ? project(active, at) : pos;
          schedule(room, anchor(current, startPosition, at, true, active?.positionSyncId ?? active?.transitionId));
        }
        else if (head) schedule(room, anchor(head, 0, now + 1500, true));
        else return 'QUEUE_EMPTY';
        break;
      case 'pause':
        if (current && active) {
          schedule(room, anchor(current, project(active, at), at, false, active.positionSyncId ?? active.transitionId));
        } else if (room.pending?.playing) {
          schedule(room, null);
        } else return 'QUEUE_EMPTY';
        break;
      case 'seek':
        if (!current || !active) return 'QUEUE_EMPTY';
        schedule(room, anchor(current, (cmd.data as { positionMs: number }).positionMs, at, active.playing));
        break;
    }
  }
  room.activityAt = now;
}

export function takeRateSlot(times: number[], now: number, limit: number): boolean {
  while (times.length && times[0] <= now - 60_000) times.shift();
  if (times.length >= limit) return false;
  times.push(now);
  return true;
}

export function hasCommandOutcome(room: Room, sender: Member, commandId: string, now: number): boolean {
  return room.outcomes.some((item) =>
    item.memberId === sender.memberId && item.commandId === commandId && item.expires > now);
}

export function commandOutcome(room: Room, sender: Member, cmd: Command, now: number, payload = JSON.stringify(cmd)): Ack {
  room.outcomes = room.outcomes.filter((item) => item.expires > now);
  const existing = room.outcomes.find((item) => item.memberId === sender.memberId && item.commandId === cmd.commandId);
  if (existing?.payload === payload) return existing.ack;
  const result = existing ? 'COMMAND_ID_REUSED' : applyCommand(room, sender, cmd, now);
  const code = typeof result === 'string' ? result : undefined;
  const ack: Ack = {
    type: 'command_ack', commandId: cmd.commandId, accepted: !code, code,
    revision: room.revision, playbackRevision: room.playbackRevision,
    ...(typeof result === 'object' ? result : {}),
  };
  if (!existing) {
    room.outcomes.push({ memberId: sender.memberId, commandId: cmd.commandId, payload, ack, expires: now + 300_000 });
    if (room.outcomes.length > 256) room.outcomes.shift();
  }
  return ack;
}
