import {
  type Anchor, type Command, type Entry, type Role, type Snapshot, type Ack,
  encoder, maxMessageBytes, graceMs, idleMs, maxRoomMs, terminalMs, project, id,
} from './protocol';

export type Member = {
  memberId: string; role: Role; displayName: string; hash: string;
  socketId: string | null; deadline: number;
  tickets: { hash: string; expires: number }[];
  ticketUse: number[];
  commandUse: number[];
};
export type Room = {
  roomId: string; clockEpoch: string; revision: number; playbackRevision: number;
  createdAt: number; activityAt: number;
  invite: { hash: string; expires: number } | null;
  members: Member[];
  active: Anchor | null; pending: Anchor | null; natural: boolean;
  currentTrack: Entry | null; queue: Entry[];
  outcomes: { memberId: string; commandId: string; payload: string; expires: number; ack: Ack }[];
};
export type Terminal = { reason: string; until: number };
export type State = Room | Terminal;
export const isTerminal = (state: State): state is Terminal => 'reason' in state;

export function snapshot(room: Room): Snapshot {
  return {
    type: 'room_snapshot', roomId: room.roomId, clockEpoch: room.clockEpoch,
    revision: room.revision, playbackRevision: room.playbackRevision,
    active: room.active, pending: room.pending, currentTrack: room.currentTrack, queue: room.queue,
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

export function anchor(entry: Entry, positionMs: number, effectiveAtServerMs: number, playing: boolean): Anchor {
  return {
    transitionId: id(), entryId: entry.entryId, videoId: entry.videoId, durationMs: entry.durationMs,
    positionMs: Math.max(0, Math.min(entry.durationMs, positionMs)), effectiveAtServerMs, playing,
  };
}

function schedule(room: Room, next: Anchor, natural = false) {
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
    (state.active?.playing ? trackEnd(state.active) - 1500 : Infinity);
  return Math.min(
    state.createdAt + maxRoomMs,
    !state.active?.playing ? state.activityAt + idleMs : Infinity,
    playback, state.invite?.expires ?? Infinity,
    ...state.members.map((m) => m.deadline),
  );
}

function naturalTransition(room: Room, at: number) {
  const head = room.queue[0];
  schedule(room, head ? anchor(head, 0, at, true) : anchor(room.currentTrack!, room.active!.durationMs, at, false), true);
}

export function advance(room: Room, now: number): Room | Terminal {
  if (now >= room.createdAt + maxRoomMs) return end('ROOM_EXPIRED', now);
  if (room.members[0].deadline <= now) return end('HOST_DISCONNECTED', now);
  if (room.members[1]?.deadline <= now) {
    const guest = room.members.pop()!;
    room.outcomes = room.outcomes.filter((item) => item.memberId !== guest.memberId);
    room.revision++;
  }
  if (room.invite && room.invite.expires <= now) room.invite = null;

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
    } else if (!room.pending && room.active?.playing && trackEnd(room.active) - 1500 <= now) {
      naturalTransition(room, trackEnd(room.active));
    } else {
      break;
    }
  }
  if (!room.active?.playing && now >= room.activityAt + idleMs) return end('ROOM_IDLE', now);
  return room;
}

export function applyCommand(room: Room, sender: Member, cmd: Command, now: number): string | undefined {
  if (cmd.action === 'enqueue') {
    if (room.queue.length >= 50) return 'QUEUE_FULL';
    const entry = { ...(cmd.data as Omit<Entry, 'entryId'>), entryId: id(9) };
    room.queue.push(entry);
    // Reserve space for pending, metadata, and a second participant as the room evolves.
    if (encoder.encode(JSON.stringify(snapshot(room))).length > maxMessageBytes - 1400) {
      room.queue.pop();
      return 'QUEUE_FULL';
    }
    room.revision++;
    if (room.natural && room.pending && !room.pending.playing) {
      naturalTransition(room, room.pending.effectiveAtServerMs);
    }
  } else {
    if (sender.role !== 'host') return 'HOST_ONLY';
    if (cmd.expectedPlaybackRevision !== room.playbackRevision) return 'STALE_PLAYBACK';
    const active = room.active;
    const current = room.currentTrack;
    const head = room.queue[0];
    const at = now + 750;
    const pos = active ? project(active, now) : 0;
    switch (cmd.action) {
      case 'next':
        if (head) schedule(room, anchor(head, 0, now + 1500, true));
        else if (current) schedule(room, anchor(current, current.durationMs, now + 1500, false));
        else return 'QUEUE_EMPTY';
        break;
      case 'play':
        if (current && pos < current.durationMs) {
          const startPosition = active?.playing ? project(active, at) : pos;
          schedule(room, anchor(current, startPosition, at, true));
        }
        else if (head) schedule(room, anchor(head, 0, now + 1500, true));
        else return 'QUEUE_EMPTY';
        break;
      case 'pause':
        if (!current || !active) return 'QUEUE_EMPTY';
        schedule(room, anchor(current, project(active, at), at, false));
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
