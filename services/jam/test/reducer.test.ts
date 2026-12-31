import assert from 'node:assert/strict';
import test from 'node:test';
import { type Command, RequestError, displayName, entryCredits, graceMs, idleMs, project, track, trackChangeQuietMs } from '../src/protocol';
import { type Room, advance, anchor, commandOutcome, deadline, isTerminal, member, snapshot } from '../src/reducer';
import { fixtures } from '../web/fixtures';
import { RoomClock } from '../web/clock';
import { IFramePlayer, SimulatedPlayer, type YouTubePlayer } from '../web/player';

const time = 100_000;
const first = { ...fixtures[0], durationMs: 5000, entryId: 'first' };
const second = { ...first, entryId: 'second' };

function roomAt(now = time): Room {
  return {
    roomId: 'room', clockEpoch: 'clock', revision: 1, playbackRevision: 1,
    createdAt: now, activityAt: now,
    invite: { hash: 'invite', expires: now + idleMs },
    currentTrack: first, active: anchor(first, 0, now, true),
    pending: null, natural: false, queue: [], outcomes: [],
    members: [member('host', 'Alice', 'host', now), member('guest', 'Alice', 'guest', now)],
  };
}

function command(room: Room, action: Command['action'], id: string, data?: Command['data']): Command {
  return { type: 'command', commandId: id, action, expectedPlaybackRevision: room.playbackRevision, data };
}

test('a guest song-end timer follows a pause and seek, then leaves without stopping the queue', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  room.queue = [second];
  assert.ok(commandOutcome(room, guest, command(room, 'setSleepTimer', 'guest-sleep', {
    entryId: first.entryId,
  }), time).accepted);
  const timers = () => snapshot(room, undefined, false, true).sleepTimers;
  assert.equal(snapshot(room).sleepTimers, undefined);
  assert.equal(timers()?.[0].endsAtServerMs, time + 5000);
  assert.ok(commandOutcome(room, host, command(room, 'pause', 'pause'), time + 250).accepted);
  advance(room, time + 1000);
  assert.equal(timers()?.[0].endsAtServerMs, undefined);
  assert.equal(timers()?.[0].remainingMs, 4000);
  assert.ok(commandOutcome(room, host, command(room, 'seek', 'seek', { positionMs: 4000 }), time + 2000).accepted);
  advance(room, time + 2750);
  assert.equal(timers()?.[0].remainingMs, 1000);
  assert.ok(commandOutcome(room, host, command(room, 'play', 'play'), time + 6000).accepted);
  advance(room, time + 6750);
  assert.equal(timers()?.[0].endsAtServerMs, time + 7750);
  const departures = new Set<string>();
  advance(room, time + 7750, departures);
  assert.deepEqual([...departures], [guest.memberId]);
  assert.equal(room.active?.entryId, second.entryId);
  assert.equal(room.active?.playing, true);
  assert.deepEqual(timers(), []);
});

test('a host timer ends the room at the song boundary if the handoff guest has left', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  guest.socketId = 'guest-socket';
  room.queue = [second];
  assert.ok(commandOutcome(room, host, command(room, 'setSleepTimer', 'handoff', {
    entryId: first.entryId, successorId: guest.memberId,
  }), time).accepted);
  guest.socketId = null;
  advance(room, time + 3500);
  assert.deepEqual(advance(room, time + 5000), {
    reason: 'SLEEP_JAM_ENDED', until: time + 5000 + 24 * 60 * 60_000,
  });
  assert.equal(room.currentTrack, first);
});

test('a timed Jam ending finishes the active song without starting the queued song', () => {
  const room = roomAt();
  const host = room.members[0];
  const long = { ...first, durationMs: 310_000 };
  room.currentTrack = long;
  room.active = anchor(long, 0, time, true);
  room.queue = [second];
  assert.ok(commandOutcome(room, host, command(room, 'setSleepTimer', 'timed', {
    minutes: 5,
  }), time).accepted);
  const expires = time + 300_000;
  assert.equal(deadline(room), time + graceMs);
  advance(room, expires);
  const finishing = snapshot(room, undefined, false, true).sleepTimers?.[0];
  assert.equal(finishing?.finishingSong, true);
  assert.equal(finishing?.endsAtServerMs, time + long.durationMs);
  advance(room, time + long.durationMs - 1500);
  assert.equal(room.pending?.entryId, first.entryId);
  assert.equal(room.pending?.playing, false);
  assert.deepEqual(advance(room, time + long.durationMs), {
    reason: 'SLEEP_JAM_ENDED', until: time + long.durationMs + 24 * 60 * 60_000,
  });
  assert.deepEqual(room.queue, [second]);
});

test('a guest sleep timer can leave during a song while the room keeps playing', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  const long = { ...first, durationMs: 310_000 };
  host.deadline = time + long.durationMs;
  room.currentTrack = long;
  room.active = anchor(long, 0, time, true);
  room.queue = [second];
  assert.ok(commandOutcome(room, guest, command(room, 'setSleepTimer', 'immediate', {
    minutes: 5, finishCurrentSong: false,
  }), time).accepted);
  const departures = new Set<string>();
  assert.equal(advance(room, time + 300_000, departures), room);
  assert.deepEqual([...departures], [guest.memberId]);
  assert.deepEqual(snapshot(room, undefined, false, true).sleepTimers, []);
  assert.equal(room.active?.entryId, long.entryId);
  assert.equal(room.active?.playing, true);
  assert.deepEqual(room.queue, [second]);
});

function turnRoom() {
  const room = roomAt();
  const [host, guest] = room.members;
  host.displayName = 'Host';
  guest.displayName = 'Guest';
  for (const actor of room.members) {
    actor.socketId = actor.memberId;
    actor.songTurn = true;
  }
  room.guestControls = true;
  const give = () => {
    const result = commandOutcome(room, host, command(room, 'giveTurn', 'give', {
      assignmentId: null, expectedTurnRevision: room.songTurnRevision ?? 0, targetId: guest.memberId,
    }), time);
    assert.equal(result.accepted, true);
    return room.songTurn!.assignmentId;
  };
  return { room, host, guest, give };
}

test('Song Turn promotes the first matching occurrence with separate immutable credits', () => {
  const { room, host, guest, give } = turnRoom();
  const add = (actor: typeof host, id: string, song: typeof first) =>
    commandOutcome(room, actor, command(room, 'enqueue', id, song), time);
  add(host, 'head', { ...first, videoId: fixtures[1].videoId });
  add(host, 'first-match', first);
  add(guest, 'duplicate', first);
  const [head, original, duplicate] = room.queue;
  host.displayName = 'Renamed';
  const active = room.active;
  const playback = room.playbackRevision;
  const id = give();
  const picker = command(room, 'pickTurn', 'pick', { assignmentId: id, track: first });
  const ack = commandOutcome(room, guest, picker, time);
  assert.ok(ack.accepted);
  assert.equal(commandOutcome(room, guest, picker, time + 1), ack);
  assert.equal(room.songTurn, null);
  assert.equal(room.active, active);
  assert.equal(room.currentTrack, first);
  assert.equal(room.playbackRevision, playback);
  assert.deepEqual(room.queue.map((entry) => entry.entryId), [original.entryId, head.entryId, duplicate.entryId]);
  assert.deepEqual(entryCredits(room.queue[0]), ['Added by Host', 'Picked by Guest']);
  assert.deepEqual(entryCredits(duplicate), ['Added by Guest']);
  assert.deepEqual(entryCredits({ ...first, pickedBy: room.queue[0].pickedBy }), ['Added by unknown', 'Picked by Guest']);
  assert.deepEqual(entryCredits({ ...first, addedBy: 'system' }), ['Added automatically']);
  assert.equal(snapshot(room, guest.memberId).queue[0].addedBy, undefined);
  assert.deepEqual(snapshot(room, guest.memberId, true).queue[0].pickedBy, room.queue[0].pickedBy);
});

test('Song Turn preserves current playback, queue capacity and assignment on rejected picks', () => {
  const { room, guest, give } = turnRoom();
  const id = give();
  const pick = (commandId: string, now: number) => commandOutcome(room, guest, command(room, 'pickTurn', commandId, {
    assignmentId: id, track: fixtures[1],
  }), now);
  room.queue = Array.from({ length: 50 }, (_, i) => ({ ...first, entryId: 'entry-' + i }));
  assert.equal(pick('full', time).code, 'QUEUE_FULL');
  assert.equal(room.songTurn?.assignmentId, id);
  room.queue = [second];
  advance(room, time + 3500);
  const pending = room.pending;
  assert.ok(pending);
  assert.equal(pick('locked', time + 4800).code, 'TURN_TRANSITION');
  assert.equal(room.pending, pending);
  assert.equal(room.songTurn?.assignmentId, id);
  advance(room, time + 5000);
  const active = room.active;
  assert.ok(pick('after-boundary', time + 5001).accepted);
  assert.equal(room.active, active);
  assert.equal(room.queue[0].videoId, fixtures[1].videoId);
  assert.deepEqual(entryCredits(room.queue[0]), ['Added by Guest']);

  const paused = turnRoom();
  paused.room.active = anchor(first, 1500, time, false);
  const before = paused.room.active;
  const pausedId = paused.give();
  assert.ok(commandOutcome(paused.room, paused.guest, command(paused.room, 'pickTurn', 'paused', {
    assignmentId: pausedId, track: first,
  }), time).accepted);
  assert.equal(paused.room.active, before);
  assert.equal(paused.room.currentTrack, first);
  assert.notEqual(paused.room.queue[0].entryId, first.entryId);
  assert.equal(paused.room.pending, null);

  const mutable = turnRoom();
  const mutableId = mutable.give();
  advance(mutable.room, time + 3500);
  assert.ok(commandOutcome(mutable.room, mutable.guest, command(mutable.room, 'pickTurn', 'mutable', {
    assignmentId: mutableId, track: fixtures[1],
  }), time + 3600).accepted);
  assert.equal(mutable.room.pending?.entryId, mutable.room.queue[0].entryId);
  assert.equal(mutable.room.pending?.effectiveAtServerMs, time + 5000);
  assert.equal(mutable.room.currentTrack, first);
});

test('a turn survives a disconnect only while the seat remains valid', () => {
  const { room, guest, give } = turnRoom();
  const id = give();
  guest.socketId = null;
  room.members[0].deadline += graceMs;
  advance(room, time + graceMs - 1);
  assert.equal(room.songTurn?.assignmentId, id);
  advance(room, time + graceMs);
  assert.equal(room.songTurn, null);
  assert.equal(room.guestControls, true);
});

test('validates exact video IDs, durations, and Unicode names', () => {
  assert.equal(displayName('  Jose\u0301  '), 'José');
  assert.equal(displayName('🎵'.repeat(24)), '🎵'.repeat(24));
  for (const invalid of ['\nHi', '', 'a'.repeat(25), '\ud800']) {
    assert.throws(() => displayName(invalid), RequestError);
  }
  for (const invalid of [{ durationMs: 0 }, { durationMs: 7200001 }, { videoId: 'a'.repeat(12) }]) {
    assert.throws(() => track({ ...first, ...invalid }), RequestError);
  }
  assert.equal(track(first).videoId, first.videoId);
});

test('host transport is versioned and enqueues are ordered and idempotent', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  const firstEnqueue = command(room, 'enqueue', 'first', first);
  const accepted = commandOutcome(room, guest, firstEnqueue, time);
  assert.equal(commandOutcome(room, guest, firstEnqueue, time + 1), accepted);
  assert.equal(commandOutcome(room, guest, { ...firstEnqueue, data: fixtures[1] }, time).code, 'COMMAND_ID_REUSED');
  commandOutcome(room, host, command(room, 'enqueue', 'duplicate', first), time);
  assert.equal(room.queue.length, 2);
  assert.notEqual(room.queue[0].entryId, room.queue[1].entryId);
  assert.equal(room.queue[0].videoId, room.queue[1].videoId);
  assert.equal(room.playbackRevision, 1);
  assert.equal(commandOutcome(room, guest, command(room, 'next', 'guest'), time).code, 'HOST_ONLY');
  const seek = command(room, 'seek', 'seek', { positionMs: 3000 });
  assert.equal(commandOutcome(room, host, command(room, 'next', 'next'), time).accepted, true);
  assert.equal(room.currentTrack?.videoId, first.videoId);
  assert.equal(room.active?.effectiveAtServerMs, time);
  assert.equal(snapshot(room, guest.memberId).currentTrack?.entryId, first.entryId);
  assert.equal(commandOutcome(room, host, seek, time + 1).code, 'STALE_PLAYBACK');
  assert.equal(room.queue.length, 1);
  advance(room, time + trackChangeQuietMs);
  assert.equal(snapshot(room, guest.memberId).currentTrack?.entryId, room.currentTrack?.entryId);
  assert.equal(room.active?.positionMs, 0);
});

test('the queue distinguishes its entry limit from its serialized size limit', () => {
  const shortQueue = roomAt();
  const shortTrack = track({ ...first, title: 'A', artist: 'B' });
  for (let i = 0; i < 50; i++) {
    const ack = commandOutcome(shortQueue, shortQueue.members[0], command(shortQueue, 'enqueue', 'short-' + i, shortTrack), time);
    assert.equal(ack.accepted, true);
  }
  assert.equal(shortQueue.queue.length, 50);
  assert.equal(commandOutcome(shortQueue, shortQueue.members[0], command(shortQueue, 'enqueue', 'overflow', shortTrack), time).code, 'QUEUE_FULL');

  const longQueue = roomAt();
  const longTrack = track({ ...first, title: '🎵'.repeat(50), artist: '🎵'.repeat(30) });
  const errors = new Set<string>();
  for (let i = 0; i < 50; i++) {
    const ack = commandOutcome(longQueue, longQueue.members[0], command(longQueue, 'enqueue', 'long-' + i, longTrack), time);
    if (ack.code) errors.add(ack.code);
  }
  assert.deepEqual([...errors], ['QUEUE_METADATA_LIMIT']);
  assert.ok(longQueue.queue.length > 0 && longQueue.queue.length < 50);
});

test('collections return the accepted prefix at both room queue limits', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  const compact = { ...fixtures[0], title: 'A', artist: undefined };
  room.queue = Array.from({ length: 49 }, (_, i) => ({ ...compact, entryId: 'entry-' + i }));
  const play = command(room, 'playCollection', 'collection', { tracks: fixtures });
  const accepted = commandOutcome(room, host, play, time);
  assert.equal(accepted.addedTracks, 2);
  assert.equal(room.currentTrack?.videoId, fixtures[0].videoId);
  assert.equal(room.queue.length, 50);
  assert.equal(room.queue[0].videoId, fixtures[1].videoId);
  assert.equal(room.queue[1].entryId, 'entry-0');
  assert.equal(commandOutcome(room, host, play, time + 1), accepted);
  assert.equal(commandOutcome(room, guest, command(room, 'enqueueCollection', 'full', { tracks: fixtures }), time).code, 'QUEUE_FULL');

  const longRoom = roomAt();
  const longSong = { ...fixtures[0], title: 'é'.repeat(100), artist: 'é'.repeat(60) };
  const longTracks = Array.from({ length: 20 }, () => longSong);
  const queued = commandOutcome(longRoom, longRoom.members[1], command(longRoom, 'enqueueCollection', 'long', { tracks: longTracks }), time);
  assert.equal(queued.accepted, true);
  assert.ok(queued.addedTracks! > 0 && queued.addedTracks! < longTracks.length);
  assert.equal(longRoom.queue.length, queued.addedTracks);
  assert.equal(longRoom.currentTrack, first);
});

test('rapid shared skips keep each listener on their track and publish the final selection after quiet', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  const observer = member('guest', 'Listener', 'listener', time);
  room.members.push(observer);
  room.guestControls = true;
  const third = { ...second, entryId: 'third' };
  const fourth = { ...second, entryId: 'fourth' };
  room.queue.push(second, third, fourth);
  const skip = command(room, 'next', 'first-skip');
  assert.equal(commandOutcome(room, guest, skip, time).accepted, true);
  assert.equal(snapshot(room, guest.memberId).active?.entryId, second.entryId);
  assert.equal(commandOutcome(room, guest, { ...skip, commandId: 'second-skip' }, time + 100).accepted, true);
  assert.equal(snapshot(room, guest.memberId).active?.entryId, third.entryId);
  assert.equal(snapshot(room, host.memberId).active?.entryId, first.entryId);
  assert.equal(commandOutcome(room, host, { ...skip, commandId: 'host-skip' }, time + 200).accepted, true);
  assert.equal(snapshot(room, host.memberId).active?.entryId, fourth.entryId);
  assert.equal(snapshot(room, guest.memberId).active?.entryId, third.entryId);
  assert.equal(snapshot(room, observer.memberId).active?.entryId, first.entryId);
  assert.equal(commandOutcome(room, host, { ...skip, commandId: 'extra-skip' }, time + 300).accepted, true);
  assert.equal(snapshot(room, host.memberId).active?.playing, false);
  assert.equal(snapshot(room, host.memberId).active?.positionMs, fourth.durationMs);
  advance(room, time + 300 + trackChangeQuietMs - 1);
  assert.equal(snapshot(room, observer.memberId).active?.entryId, first.entryId);
  advance(room, time + 300 + trackChangeQuietMs);
  for (const { memberId } of room.members) {
    assert.equal(snapshot(room, memberId).active?.entryId, fourth.entryId);
    assert.equal(snapshot(room, memberId).active?.playing, false);
  }
});

test('Next with an empty queue finishes a direct selection before and after publication', () => {
  for (const delay of [1, trackChangeQuietMs]) {
    const room = roomAt();
    const [host] = room.members;
    commandOutcome(room, host, command(room, 'playTrack', 'play-now', first), time);
    advance(room, time + delay);
    const revision = room.playbackRevision;
    const ack = commandOutcome(room, host, command(room, 'next', 'next'), time + delay);
    assert.equal(ack.accepted, true);
    assert.equal(ack.playbackRevision, revision + 1);
    assert.equal(room.active?.positionMs, first.durationMs);
    assert.equal(room.active?.playing, false);
  }
});

test('a newer accepted action uses the active baseline and schedules a projected pause', () => {
  const room = roomAt();
  const [host] = room.members;
  commandOutcome(room, host, command(room, 'play', 'play'), time + 100);
  assert.equal(room.pending?.positionMs, 850);
  assert.equal(room.pending?.positionSyncId, room.active?.positionSyncId);
  commandOutcome(room, host, command(room, 'seek', 'seek', { positionMs: 4000 }), time + 500);
  assert.notEqual(room.pending?.positionSyncId, room.active?.positionSyncId);
  const superseded = room.pending?.transitionId;
  commandOutcome(room, host, command(room, 'pause', 'pause'), time + 600);
  assert.notEqual(room.pending?.transitionId, superseded);
  assert.equal(room.pending?.positionMs, 1350);
  assert.equal(room.active?.playing, true);
  advance(room, time + 1349);
  assert.equal(room.active?.playing, true);
  advance(room, time + 1350);
  assert.equal(room.active?.playing, false);
  assert.equal(project(room.active!, time + 1700), 1350);
});

test('Pause cancels the first scheduled start without consuming the queued track', () => {
  const room = roomAt();
  const [host] = room.members;
  room.currentTrack = null;
  room.active = null;
  room.queue.push(first);
  assert.equal(commandOutcome(room, host, command(room, 'play', 'start'), time).accepted, true);
  assert.equal(room.pending?.entryId, first.entryId);
  const revision = room.playbackRevision;
  const pause = commandOutcome(room, host, command(room, 'pause', 'cancel'), time + 100);
  assert.equal(pause.accepted, true);
  assert.equal(pause.playbackRevision, revision + 1);
  assert.equal(snapshot(room).pending, null);
  advance(room, time + 1500);
  assert.equal(snapshot(room).active, null);
  assert.deepEqual(room.queue, [first]);
  assert.equal(commandOutcome(room, host, command(room, 'play', 'restart'), time + 1600).accepted, true);
  advance(room, time + 3100);
  assert.equal(snapshot(room).active?.entryId, first.entryId);
  assert.equal(room.queue.length, 0);
});

test('preannouncement is persisted, an enqueue replaces the end pause, and a late alarm advances once', () => {
  const room = roomAt();
  assert.equal(deadline(room), time + 3500);
  advance(room, time + 3500);
  assert.equal(room.pending?.playing, false);
  assert.equal(room.pending?.effectiveAtServerMs, time + 5000);
  commandOutcome(room, room.members[1], command(room, 'enqueue', 'new', second), time + 4500);
  assert.equal(room.pending?.playing, true);
  assert.equal(room.pending?.effectiveAtServerMs, time + 5000);
  const wake = JSON.parse(JSON.stringify(room)) as Room;
  advance(wake, time + 9000);
  const revision = wake.revision;
  assert.equal(wake.active?.entryId, room.pending?.entryId);
  assert.equal(wake.queue.length, 0);
  assert.equal(wake.pending?.playing, false);
  advance(wake, time + 9000);
  assert.equal(wake.revision, revision);
  advance(wake, time + 10_200);
  assert.equal(wake.active?.playing, false);
  assert.equal(wake.active?.positionMs, 5000);
});

test('offline seats expire, a terminal state keeps no room data, and idle time is bounded', () => {
  const room = roomAt();
  room.members.push(member('guest', 'Also offline', 'offline', time), member('guest', 'Stays', 'stays', time + 500));
  room.members[0].deadline += 1000;
  advance(room, time + graceMs);
  assert.deepEqual(room.members.map((item) => item.displayName), ['Alice', 'Stays']);
  assert.equal(snapshot(room).members[0].connected, false);
  const ended = advance(room, time + graceMs + 1000);
  assert.ok(isTerminal(ended));
  assert.deepEqual(Object.keys(ended).sort(), ['reason', 'until']);
  const paused = roomAt();
  paused.active = null;
  paused.members.forEach((item) => { item.deadline = time + idleMs + 1000; });
  const expired = advance(paused, time + idleMs);
  assert.ok(isTerminal(expired));
  assert.equal(expired.reason, 'ROOM_IDLE');
});

test('clock estimates offset using the median of the three lowest RTT probes', () => {
  const clock = new RoomClock();
  clock.reset('epoch');
  for (const [i, rtt] of [25, 10, 20, 15, -1].entries()) {
    const t0 = 100 * (i + 1);
    const offset = [600, 510, 520, 530, 540][i];
    clock.probe(String(i), t0);
    clock.accept({
      type: 'clock_pong', probeId: String(i), clockEpoch: 'epoch',
      serverReceivedAtMs: t0 + offset + rtt / 2,
      serverSentAtMs: t0 + offset + rtt / 2,
    }, t0 + rtt);
  }
  assert.equal(clock.rtt, 15);
  assert.equal(clock.serverTime(1000), 1520);
  clock.reset('new');
  assert.equal(clock.serverTime(1000), undefined);
});

test('simulated and iframe adapters follow the same position without API access', () => {
  let t = 0;
  const simulated = new SimulatedPlayer(() => t);
  const start = anchor(first, 1000, time, true);
  simulated.follow(start, () => time);
  t = 300;
  assert.equal(simulated.position(), 1300);
  simulated.buffer(0);
  simulated.follow(start, () => time + 450, true);
  assert.equal(simulated.position(), 1450);

  const calls: unknown[] = [];
  const fake: YouTubePlayer = {
    cueVideoById: (data) => calls.push(['cue', data]),
    loadVideoById: (data) => calls.push(['load', data]),
    playVideo: () => calls.push('play'),
    pauseVideo: () => calls.push('pause'),
    seekTo: (seconds) => calls.push(['seek', seconds]),
    getCurrentTime: () => 1.45, getDuration: () => 5, getPlayerState: () => 1,
  };
  const iframe = new IFramePlayer();
  iframe.follow(start, () => time + 450);
  iframe.ready(fake);
  assert.deepEqual(calls, [['load', { videoId: first.videoId, startSeconds: 1.45 }]]);
  iframe.autoplayBlocked();
  iframe.enable();
  assert.deepEqual(calls.slice(1), [['seek', 1.45], 'play']);
  assert.equal(iframe.position(), 1450);
  iframe.error(101);
  assert.match(iframe.state, /unavailable/);
});

test('both players preserve sub-five-second offsets on pause and play and honor explicit seeks', () => {
  let elapsed = 0;
  const simulated = new SimulatedPlayer(() => elapsed);
  const start = anchor(first, 0, time, true);
  simulated.follow(start, () => time);
  elapsed = 500;
  const pause = anchor(first, 2500, time + 2500, false, start.positionSyncId);
  simulated.follow(pause, () => time + 2500);
  assert.equal(simulated.position(), 500);
  const resume = anchor(first, 2500, time + 3000, true, pause.positionSyncId);
  simulated.follow(resume, () => time + 3000);
  assert.equal(simulated.position(), 500);
  const seek = anchor(first, 3000, time + 3500, true);
  simulated.follow(seek, () => time + 3500);
  assert.equal(simulated.position(), 3000);

  const calls: string[] = [];
  const iframe = new IFramePlayer();
  iframe.ready({
    cueVideoById: () => calls.push('cue'),
    loadVideoById: () => calls.push('load'),
    playVideo: () => calls.push('play'),
    pauseVideo: () => calls.push('pause'),
    seekTo: (seconds) => calls.push('seek ' + seconds),
    getCurrentTime: () => 0.5, getDuration: () => 5, getPlayerState: () => 1,
  });
  iframe.follow(start, () => time);
  iframe.follow(pause, () => time + 2500);
  iframe.follow(resume, () => time + 3000);
  iframe.follow(seek, () => time + 3500);
  assert.deepEqual(calls, ['load', 'pause', 'play', 'seek 3']);
});

test('queue edits are authorized and act on single occurrences against the latest queue', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  const third = { ...second, entryId: 'third' };
  const fourth = { ...second, entryId: 'fourth' };
  room.queue.push(second, third, fourth);
  const move = command(room, 'moveEntry', 'move', { entryId: fourth.entryId, neighborId: second.entryId, placement: 'before' });
  assert.equal(commandOutcome(room, guest, move, time).code, 'HOST_ONLY');
  room.guestControls = true;
  const playNext = command(room, 'playNext', 'play-next', { entryId: third.entryId });
  const active = room.active;
  assert.equal(commandOutcome(room, guest, playNext, time).accepted, true);
  assert.deepEqual(room.queue, [third, second, fourth]);
  assert.equal(commandOutcome(room, host, move, time).accepted, true);
  assert.deepEqual(room.queue, [third, fourth, second]);
  assert.equal(room.active, active);
  assert.equal(room.playbackRevision, 1);

  const remove = command(room, 'removeEntry', 'remove', { entryId: second.entryId });
  const ack = commandOutcome(room, guest, remove, time);
  assert.equal(ack.accepted, true);
  assert.equal(commandOutcome(room, guest, remove, time + 1), ack);
  assert.equal(commandOutcome(room, host, { ...move, commandId: 'stale-move' }, time).code, 'STALE_QUEUE');
  room.guestControls = false;
  const guestRemoval = command(room, 'removeEntry', 'guest-removal', { entryId: fourth.entryId });
  assert.equal(commandOutcome(room, guest, guestRemoval, time).code, 'HOST_ONLY');
  assert.deepEqual(room.queue, [third, fourth]);
  assert.equal(room.currentTrack, first);
});

test('a Play Next selection inserts its songs together without changing the active song', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  room.queue.push(second);
  const originalAnchor = room.active;
  const tracks = [fixtures[1], fixtures[2], fixtures[1]];
  const selection = command(room, 'enqueueNext', 'selection', { tracks });
  assert.equal(commandOutcome(room, guest, selection, time).code, 'HOST_ONLY');
  assert.deepEqual(room.queue, [second]);
  room.guestControls = true;
  const next = { ...selection, commandId: 'allowed-selection' };
  assert.equal(commandOutcome(room, guest, next, time).addedTracks, 3);
  assert.equal(commandOutcome(room, guest, next, time + 1).addedTracks, 3);
  assert.deepEqual(room.queue.map((entry) => entry.videoId), [...tracks, second].map((entry) => entry.videoId));
  assert.equal(room.queue.at(-1), second);
  assert.equal(room.active, originalAnchor);
  assert.equal(room.currentTrack, first);
  assert.equal(room.playbackRevision, 1);
  assert.equal(snapshot(room, host.memberId).enqueueNext, true);
});

test('Play now consumes the requested duplicate atomically and Previous can walk actual history', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  const third = { ...second, entryId: 'third' };
  const fourth = { ...second, entryId: 'fourth' };
  room.queue.push(second, third, fourth);
  assert.equal(snapshot(room, host.memberId).canGoPrevious, false);
  const play = command(room, 'playNow', 'play-now', { entryId: third.entryId });
  assert.equal(commandOutcome(room, host, play, time).accepted, true);
  assert.deepEqual(room.queue, [second, fourth]);
  for (const participant of room.members) {
    const view = snapshot(room, participant.memberId);
    assert.equal(view.currentTrack, third);
    assert.equal(view.active?.entryId, third.entryId);
    assert.deepEqual(view.queue, [second, fourth]);
    assert.equal(view.canGoPrevious, true);
  }
  const previous = command(room, 'previous', 'previous');
  const ack = commandOutcome(room, host, previous, time + 10);
  assert.equal(ack.accepted, true);
  assert.equal(commandOutcome(room, host, previous, time + 11), ack);
  assert.equal(snapshot(room, guest.memberId).currentTrack, first);
  assert.deepEqual(room.queue, [third, second, fourth]);
  assert.equal(commandOutcome(room, host, command(room, 'previous', 'no-history'), time + 12).code, 'HISTORY_EMPTY');
  assert.equal(commandOutcome(room, host, command(room, 'next', 'next'), time + 13).accepted, true);
  assert.equal(room.currentTrack, third);
  assert.equal(commandOutcome(room, host, play, time + 14).accepted, true);
  assert.deepEqual(room.queue, [second, fourth]);
});

test('editing the head retargets a scheduled natural transition and records the outgoing entry', () => {
  const room = roomAt();
  const [host] = room.members;
  const third = { ...second, entryId: 'third' };
  room.queue.push(second, third);
  advance(room, time + 3600);
  const scheduledAt = room.pending!.effectiveAtServerMs;
  assert.equal(room.pending!.entryId, second.entryId);
  const next = command(room, 'playNext', 'promote', { entryId: third.entryId });
  assert.equal(commandOutcome(room, host, next, time + 3700).accepted, true);
  assert.equal(room.pending!.entryId, third.entryId);
  assert.equal(room.pending!.effectiveAtServerMs, scheduledAt);
  advance(room, scheduledAt);
  assert.equal(room.currentTrack, third);
  assert.deepEqual(room.history, [first]);
  assert.deepEqual(room.queue, [second]);
});

test('shuffle changes the shared next song and restores the remaining order around queue edits', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  const original = [second, ...['third', 'fourth', 'fifth'].map((entryId) => ({ ...second, entryId }))];
  room.queue = original.slice();
  advance(room, time + 3600);
  const current = room.active;
  const at = room.pending!.effectiveAtServerMs;
  const shuffle = command(room, 'setShuffle', 'shuffle', { enabled: true });
  assert.equal(commandOutcome(room, guest, shuffle, time + 3610).code, 'HOST_ONLY');
  assert.equal(commandOutcome(room, host, shuffle, time + 3610).accepted, true);
  assert.notDeepEqual(room.queue, original);
  assert.deepEqual(new Set(room.queue), new Set(original));
  assert.equal(room.active, current);
  assert.equal(room.pending?.entryId, room.queue[0].entryId);
  assert.equal(room.pending?.effectiveAtServerMs, at);
  assert.equal(snapshot(room, guest.memberId).shuffle, true);

  const promoted = room.queue.at(-1)!;
  const removed = original.find((entry) => entry !== promoted)!;
  commandOutcome(room, host, command(room, 'playNext', 'promote', { entryId: promoted.entryId }), time + 3620);
  commandOutcome(room, host, command(room, 'removeEntry', 'remove', { entryId: removed.entryId }), time + 3630);
  commandOutcome(room, guest, command(room, 'enqueue', 'enqueue', fixtures[1]), time + 3640);
  const appended = room.queue.at(-1)!;
  room.guestControls = true;
  const restore = command(room, 'setShuffle', 'restore', { enabled: false });
  assert.equal(commandOutcome(room, guest, restore, time + 3650).accepted, true);
  assert.deepEqual(room.queue, [promoted, ...original.filter((entry) => entry !== promoted && entry !== removed), appended]);
  assert.equal(snapshot(room).shuffle, false);
  assert.equal(room.pending?.entryId, promoted.entryId);
});

test('repeat one restarts at the song boundary while Next still advances', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  room.queue = [second];
  room.reactionRoundId = 'before-repeat';
  advance(room, time + 3600);
  const at = room.pending!.effectiveAtServerMs;
  assert.ok(commandOutcome(room, host, command(room, 'setRepeat', 'one', { mode: 'one' }), time + 3610).accepted);
  assert.ok(commandOutcome(room, guest, command(room, 'setSleepTimer', 'finish', { entryId: first.entryId }), time + 3620).accepted);
  assert.equal(room.pending?.entryId, first.entryId);
  assert.equal(room.pending?.replay, true);
  assert.equal(room.pending?.effectiveAtServerMs, at);
  const positionSync = room.active?.positionSyncId;
  const departed = new Set<string>();
  advance(room, at, departed);
  assert.deepEqual([...departed], [guest.memberId]);
  assert.equal(room.currentTrack, first);
  assert.equal(room.active?.positionMs, 0);
  assert.notEqual(room.active?.positionSyncId, positionSync);
  assert.notEqual(room.reactionRoundId, 'before-repeat');
  assert.deepEqual(room.queue, [second]);
  assert.ok(commandOutcome(room, host, command(room, 'next', 'skip'), at + 10).accepted);
  assert.equal(room.currentTrack, second);
  assert.deepEqual(room.queue, []);
});

test('repeat all keeps a rotating queue and Previous reuses the queued occurrence', () => {
  const room = roomAt();
  const [host] = room.members;
  const third = { ...second, entryId: 'third' };
  room.queue = [second, third];
  assert.ok(commandOutcome(room, host, command(room, 'setRepeat', 'all', { mode: 'all' }), time).accepted);
  advance(room, time + 5000);
  assert.equal(room.currentTrack, second);
  assert.deepEqual(room.queue, [third, first]);
  assert.ok(commandOutcome(room, host, command(room, 'previous', 'previous'), time + 10 + 5000).accepted);
  assert.equal(room.currentTrack, first);
  assert.deepEqual(room.queue, [second, third]);
  assert.ok(commandOutcome(room, host, command(room, 'next', 'next'), time + 20 + 5000).accepted);
  assert.equal(room.currentTrack, second);
  assert.deepEqual(room.queue, [third, first]);
  assert.ok(commandOutcome(room, host, command(room, 'clearUpNext', 'clear'), time + 6000).accepted);
  advance(room, time + 11_000);
  assert.equal(room.active?.replay, true);
  assert.equal(room.currentTrack, second);
  assert.deepEqual(room.queue, []);
  assert.ok(commandOutcome(room, host, command(room, 'setRepeat', 'off', { mode: 'off' }), time + 11_100).accepted);
  advance(room, time + 16_000);
  assert.equal(room.active?.playing, false);
});

test('Clear Up Next preserves active playback and cancels the queued transition', () => {
  const room = roomAt();
  const [host, guest] = room.members;
  room.queue = [second, { ...second, entryId: 'duplicate' }];
  advance(room, time + 4000);
  assert.equal(room.pending?.entryId, second.entryId);
  const active = room.active;
  const clear = command(room, 'clearUpNext', 'clear');
  assert.equal(commandOutcome(room, guest, clear, time + 4001).code, 'HOST_ONLY');
  assert.equal(room.queue.length, 2);

  const cleared = commandOutcome(room, host, clear, time + 4002);
  assert.equal(cleared.accepted, true);
  assert.deepEqual(room.queue, []);
  assert.equal(room.active, active);
  assert.equal(room.currentTrack, first);
  assert.equal(room.pending?.entryId, first.entryId);
  assert.equal(room.pending?.playing, false);

  commandOutcome(room, guest, command(room, 'enqueue', 'new-song', fixtures[2]), time + 4003);
  assert.equal(commandOutcome(room, host, clear, time + 4004), cleared);
  assert.equal(room.queue.length, 1);
  room.guestControls = true;
  assert.equal(commandOutcome(room, guest, command(room, 'clearUpNext', 'shared-clear'), time + 4005).accepted, true);
  assert.deepEqual(room.queue, []);
  assert.equal(room.active, active);
});

test('queued moment offsets follow entries through scheduling, reordering, and resume', () => {
  const room = roomAt();
  const host = room.members[0];
  const a = {...second, initialPositionMs: 1800};
  const b = {...second, entryId: 'third', initialPositionMs: 2700};
  room.queue = [a, b];
  advance(room, time + 3500);
  assert.equal(room.pending?.positionMs, 1800);
  assert.ok(commandOutcome(room, host, command(room, 'moveEntry', 'swap', {
    entryId: b.entryId, neighborId: a.entryId, placement: 'before',
  }), time + 3550).accepted);
  assert.equal(room.pending?.positionMs, 2700);
  const persisted = JSON.parse(JSON.stringify(room)) as Room;
  advance(persisted, time + 5000);
  assert.equal(persisted.active?.entryId, b.entryId);
  assert.equal(persisted.active?.positionMs, 2700);
  assert.ok(commandOutcome(persisted, host, command(persisted, 'pause', 'pause-offset'), time + 5100).accepted);
  advance(persisted, time + 5850);
  assert.equal(persisted.active?.positionMs, 3550);
  assert.ok(commandOutcome(persisted, host, command(persisted, 'play', 'resume-offset'), time + 6000).accepted);
  advance(persisted, time + 6750);
  assert.equal(persisted.active?.positionMs, 3550);
});
