import assert from 'node:assert/strict';
import test from 'node:test';
import { type Command, RequestError, displayName, graceMs, idleMs, project, track, trackChangeQuietMs } from '../src/protocol';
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
