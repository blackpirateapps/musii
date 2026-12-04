import assert from 'node:assert/strict';
import test from 'node:test';
import { type Command, RequestError, displayName, graceMs, idleMs, project, track } from '../src/protocol';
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
  assert.equal(room.pending?.entryId, room.queue[0].entryId);
  assert.equal(room.pending?.effectiveAtServerMs, time + 1500);
  assert.equal(commandOutcome(room, host, seek, time + 1).code, 'STALE_PLAYBACK');
  assert.equal(room.queue.length, 2);
  advance(room, time + 1500);
  assert.equal(room.queue.length, 1);
  assert.equal(room.active?.positionMs, 0);
});

test('a newer accepted action uses the active baseline and schedules a projected pause', () => {
  const room = roomAt();
  const [host] = room.members;
  commandOutcome(room, host, command(room, 'play', 'play'), time + 100);
  assert.equal(room.pending?.positionMs, 850);
  commandOutcome(room, host, command(room, 'seek', 'seek', { positionMs: 4000 }), time + 500);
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
  room.members[0].deadline += 1000;
  advance(room, time + graceMs);
  assert.equal(room.members.length, 1);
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
