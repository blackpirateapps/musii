import {
  type Anchor, type Command, type Entry, type Role, type Snapshot, type Ack,
  changesTrack, encoder, maxMessageBytes, graceMs, idleMs, maxRoomMs, terminalMs, project, id, trackChangeQuietMs,
} from './protocol';

type Invite = { hash: string; expires: number; nonce?: string };
type PlaybackView = Pick<Room, 'active' | 'currentTrack'>;

export type Member = {
  memberId: string; role: Role; displayName: string; hash: string;
  socketId: string | null; deadline: number;
  tickets: { hash: string; expires: number }[];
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
  members: Member[];
  active: Anchor | null; pending: Anchor | null; natural: boolean;
  currentTrack: Entry | null; queue: Entry[];
  trackChange?: {
    senderId: string; publishAt: number; firstRevision: number;
    shared: PlaybackView; privateViews: { memberId: string; view: PlaybackView }[];
  };
  outcomes: { memberId: string; commandId: string; payload: string; expires: number; ack: Ack }[];
};
export type Terminal = { reason: string; until: number };
export type State = Room | Terminal;
export const isTerminal = (state: State): state is Terminal => 'reason' in state;

export function inviteVersion(room: Room, sender?: Member): number {
  return sender?.inviteVersion ?? room.inviteVersion ?? 0;
}

export function bumpInviteVersion(room: Room, sender: Member) {
  sender.inviteVersion = inviteVersion(room, sender) + 1;
}

export function snapshot(room: Room, memberId?: string): Snapshot {
  const change = room.trackChange;
  const view = change && change.senderId !== memberId
    ? change.privateViews.find((item) => item.memberId === memberId)?.view ?? change.shared
    : room;
  return {
    type: 'room_snapshot', roomId: room.roomId, clockEpoch: room.clockEpoch,
    revision: room.revision, playbackRevision: room.playbackRevision,
    guestControls: room.guestControls ?? false,
    inviteVersion: inviteVersion(room, room.members.find((item) => item.memberId === memberId)),
    active: view.active, pending: view === room ? room.pending : null,
    currentTrack: view.currentTrack, queue: room.queue,
    members: room.members.map(({ memberId, role, displayName, socketId }) => ({
      memberId, role, displayName, connected: socketId !== null,
    })),
  };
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
      if (index !== -1) room.currentTrack = room.queue.splice(index, 1)[0];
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
  room.active = next;
  room.currentTrack = entry;
  room.pending = null;
  room.natural = false;
  room.revision++;
  room.playbackRevision++;
}

export function applyCommand(room: Room, sender: Member, cmd: Command, now: number): string | undefined {
  if (cmd.action === 'enqueue') {
    if (room.queue.length >= 50) return 'QUEUE_FULL';
    const entry = { ...(cmd.data as Omit<Entry, 'entryId'>), entryId: id(9) };
    room.queue.push(entry);
    // Leave room for pending playback, current track metadata, and additional members.
    if (encoder.encode(JSON.stringify(snapshot(room, room.trackChange?.senderId))).length > maxMessageBytes - 2000) {
      room.queue.pop();
      return 'QUEUE_METADATA_LIMIT';
    }
    room.revision++;
    if (room.natural && room.pending && !room.pending.playing) {
      naturalTransition(room, room.pending.effectiveAtServerMs);
    }
  } else {
    if (sender.role !== 'host' && !room.guestControls) return 'HOST_ONLY';
    const change = room.trackChange;
    const version = cmd.expectedPlaybackRevision;
    const switching = changesTrack(cmd.action);
    const rapidSwitch = switching && change && version !== undefined &&
      version >= change.firstRevision && version <= room.playbackRevision;
    if (version !== room.playbackRevision && !rapidSwitch) return 'STALE_PLAYBACK';
    if (change && !switching && change.senderId !== sender.memberId) return 'STALE_PLAYBACK';
    const active = room.active;
    const current = room.currentTrack;
    const head = room.queue[0];
    const at = now + 750;
    const pos = active ? project(active, now) : 0;
    switch (cmd.action) {
      case 'playTrack': {
        const entry = { ...(cmd.data as Omit<Entry, 'entryId'>), entryId: id(9) };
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

export function commandOutcome(room: Room, sender: Member, cmd: Command, now: number): Ack {
  room.outcomes = room.outcomes.filter((item) => item.expires > now);
  const payload = JSON.stringify(cmd);
  const existing = room.outcomes.find((item) => item.memberId === sender.memberId && item.commandId === cmd.commandId);
  if (existing?.payload === payload) return existing.ack;
  const code = existing ? 'COMMAND_ID_REUSED' : applyCommand(room, sender, cmd, now);
  const ack: Ack = {
    type: 'command_ack', commandId: cmd.commandId, accepted: !code, code,
    revision: room.revision, playbackRevision: room.playbackRevision,
  };
  if (!existing) {
    room.outcomes.push({ memberId: sender.memberId, commandId: cmd.commandId, payload, ack, expires: now + 300_000 });
    if (room.outcomes.length > 256) room.outcomes.shift();
  }
  return ack;
}
