import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import test from 'node:test';
import { build } from 'esbuild';
import { convertV4MiniflareOptions, Miniflare } from 'miniflare';
import {
  type Ack, type ChatEvent, type ChatMessage, type ServerMessage, type Snapshot, type Session, type SongReactionEvent, type SongReactionState,
  chatCleanupDelayMs, chatRateWindowMs, chatRetentionMs, chatRoomLimit, maxMessageBytes, protocol,
} from '../src/protocol';
import { fixtures } from '../web/fixtures';

const bundles = await Promise.all(['src/worker.ts', 'test/clock-worker.ts'].map(async (entry) =>
  (await build({
    entryPoints: [entry], bundle: true, format: 'esm', write: false, external: ['cloudflare:workers'],
  })).outputFiles[0].text,
));
const testOrigin = 'http://musii.test';

function worker(persist?: string, clocked = false) {
  return new Miniflare(convertV4MiniflareOptions({
    name: 'musii-test', compatibilityDate: '2026-06-30',
    modules: [{ type: 'ESModule', path: 'worker.mjs', contents: bundles[clocked ? 1 : 0] }],
    durableObjects: { ROOMS: { className: 'JamRoom', useSQLite: true } },
    resourcePersistencePath: persist,
    ratelimits: {
      CREATE_LIMIT: { namespace_id: '1', simple: { limit: 5, period: 60 } },
      JOIN_LIMIT: { namespace_id: '2', simple: { limit: 15, period: 60 } },
    },
    serviceBindings: { ASSETS: () => new Response('Browser harness') },
  }));
}

function post(mf: Miniflare, path: string, body?: unknown, session?: Session) {
  return mf.dispatchFetch(testOrigin + '/api/v1/rooms' + path, {
    method: 'POST',
    headers: {
      ...(session ? { Authorization: 'Bearer ' + session.credential } : {}),
      ...(body ? { 'Content-Type': 'application/json' } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
}

async function ticket(mf: Miniflare, session: Session, songTurn = false, sleepTimer = false, largeQueue = false,
                      songReactions = false): Promise<string> {
  const response = await post(mf, '/' + session.roomId + '/socket-ticket',
    songTurn || sleepTimer || largeQueue || songReactions ? { songTurn, sleepTimer, largeQueue, songReactions } : undefined, session);
  assert.equal(response.status, 200);
  return (await response.json() as { ticket: string }).ticket;
}

function upgrade(mf: Miniflare, session: Session, ticket: string, origin?: string) {
  return mf.dispatchFetch(testOrigin + '/api/v1/rooms/' + session.roomId + '/ws', {
    headers: {
      Upgrade: 'websocket', 'Sec-WebSocket-Protocol': protocol + ', ticket.' + ticket,
      ...(origin ? { Origin: origin } : {}),
    },
  });
}

async function attach(mf: Miniflare, session: Session, selectedTicket?: string) {
  const response = await upgrade(mf, session, selectedTicket ?? await ticket(mf, session), testOrigin);
  assert.equal(response.status, 101);
  assert.equal(response.headers.get('Sec-WebSocket-Protocol'), protocol);
  const socket = response.webSocket;
  assert.ok(socket);
  const messages: ServerMessage[] = [];
  socket.addEventListener('message', (event) => messages.push(JSON.parse(String(event.data)) as ServerMessage));
  socket.accept();
  return {
    socket, messages,
    send: (message: unknown) => socket.send(JSON.stringify(message)),
    async until<T extends ServerMessage>(match: (message: ServerMessage) => message is T): Promise<T> {
      for (let i = 0; i < 150; i++) {
        const item = messages.find(match);
        if (item) return item;
        await sleep(20);
      }
      throw new Error('Timed out waiting for room event');
    },
  };
}

const snapshot = (msg: ServerMessage): msg is Snapshot => msg.type === 'room_snapshot';

test('a large playlist starts with one song and appends the other 99 ahead of the old queue', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host', initialQueue: [fixtures[1]] })).json() as Session;
  const leader = await attach(mf, host, await ticket(mf, host, true, true, true));
  const invite = new URLSearchParams(new URL(host.inviteUrl!).hash.slice(1)).get('invite');
  const guest = await (await post(mf, '/' + host.roomId + '/join', { displayName: 'Guest', invite })).json() as Session;
  const legacy = await attach(mf, guest);
  const first = await leader.until(snapshot);
  assert.equal(first.collectionQueueLimit, 200);
  assert.deepEqual(first.queue.map((entry) => entry.videoId), [fixtures[1].videoId]);
  const tracks = Array.from({ length: 100 }, (_, index) => ({
    videoId: 'video' + String(index).padStart(6, '0'), title: `Song ${index} ${'🎵'.repeat(45)}`,
    artist: 'é'.repeat(60), durationMs: 180_000,
  }));
  const collectionId = host.roomId;
  const send = async (command: Record<string, unknown>) => {
    leader.send({ type: 'command', ...command });
    return leader.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === command.commandId);
  };
  const started = await send({
    action: 'playCollection', commandId: 'start', expectedPlaybackRevision: first.playbackRevision,
    data: { tracks: tracks.slice(0, 1), collectionId },
  });
  assert.equal(started.addedTracks, 1);
  const playing = await leader.until((msg): msg is Snapshot =>
    snapshot(msg) && msg.currentTrack?.videoId === tracks[0].videoId);
  assert.equal(playing.queue.length, 1);

  for (let i = 1; i < tracks.length; i += 25) {
    const batch = tracks.slice(i, i + 25);
    const command = { action: 'appendCollection', commandId: 'append-' + i, data: { tracks: batch, collectionId } };
    assert.equal((await send(command)).addedTracks, batch.length);
    leader.send({ type: 'command', ...command });
  }
  const full = await leader.until((msg): msg is Snapshot => snapshot(msg) && msg.queue.length === 100);
  assert.deepEqual(full.queue.map((entry) => entry.videoId), [...tracks.slice(1).map((item) => item.videoId), fixtures[1].videoId]);
  assert.equal(full.active?.transitionId, playing.active?.transitionId);
  const limited = await legacy.until((msg): msg is Snapshot => snapshot(msg) && msg.revision === full.revision);
  assert.equal(limited.collectionQueueLimit, undefined);
  assert.ok(limited.queue.length < full.queue.length);
  assert.ok(Buffer.byteLength(JSON.stringify(limited)) < maxMessageBytes);
  assert.deepEqual(limited.queue.map((entry) => entry.videoId), full.queue.slice(0, limited.queue.length).map((entry) => entry.videoId));

  const largerPlaylist = Array.from({ length: 105 }, (_, index) => ({
    ...tracks[0], videoId: 'video' + String(index + 100).padStart(6, '0'),
  }));
  assert.equal((await send({
    action: 'appendCollection', commandId: 'fill-room', data: { tracks: largerPlaylist, collectionId },
  })).addedTracks, 100);
  const capacity = await leader.until((msg): msg is Snapshot => snapshot(msg) && msg.queue.length === 200);
  assert.equal(capacity.queue[199].videoId, fixtures[1].videoId);
  assert.equal((await send({
    action: 'appendCollection', commandId: 'over-capacity', data: { tracks: [tracks[0]], collectionId },
  })).code, 'QUEUE_FULL');

  assert.equal((await send({ action: 'clearUpNext', commandId: 'clear' })).accepted, true);
  assert.equal((await send({
    action: 'appendCollection', commandId: 'late-batch', data: { tracks: tracks.slice(1, 2), collectionId },
  })).code, 'COLLECTION_STOPPED');
  await leader.until((msg): msg is Snapshot => snapshot(msg) && msg.revision > capacity.revision && msg.queue.length === 0);
});

test('sleep timers are shared, cancelable, and hand off a room when the host goes offline', async (t) => {
  const mf = worker(undefined, true);
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', {
    displayName: 'Host', initialTrack: { ...fixtures[0], durationMs: 600_000 },
    initialPlaying: true, initialQueue: [fixtures[1]],
  })).json() as Session;
  const now = host.snapshot.active!.effectiveAtServerMs;
  const path = '/' + host.roomId;
  const guest = await (await post(mf, path + '/join', {
    displayName: 'Guest', invite: new URL(host.inviteUrl!).hash.split('invite=')[1],
  })).json() as Session;
  const leader = await attach(mf, host, await ticket(mf, host, false, true));
  const listener = await attach(mf, guest, await ticket(mf, guest, false, true));
  await setClock(mf, host, now + 1000);
  const send = async (peer: typeof leader, action: string, commandId: string, data?: unknown) => {
    peer.send({ type: 'command', action, commandId, data });
    return peer.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === commandId);
  };
  assert.equal((await send(listener, 'setSleepTimer', 'guest-forged', {
    minutes: 5, successorId: host.memberId,
  })).code, 'HOST_ONLY');
  assert.ok((await send(listener, 'setSleepTimer', 'guest-timer', {
    minutes: 5, finishCurrentSong: false,
  })).accepted);
  const withTimer = await leader.until((msg): msg is Snapshot =>
    snapshot(msg) && msg.sleepTimers?.[0]?.memberId === guest.memberId);
  const timer = withTimer.sleepTimers?.[0];
  assert.ok(timer && 'minutes' in timer);
  assert.equal(timer.endsAtServerMs, now + 301_000);
  assert.equal(timer.finishCurrentSong, false);
  assert.equal(withTimer.sleepTimerFinishSongOptional, true);
  const canceled = await send(listener, 'cancelSleepTimer', 'guest-cancel');
  assert.ok(canceled.accepted);
  await leader.until((msg): msg is Snapshot =>
    snapshot(msg) && msg.revision >= canceled.revision && msg.sleepTimers?.length === 0);

  assert.ok((await send(listener, 'setSleepTimer', 'guest-later', { minutes: 15 })).accepted);
  assert.ok((await send(leader, 'setSleepTimer', 'host-handoff', {
    minutes: 5, successorId: guest.memberId,
  })).accepted);
  await listener.until((msg): msg is Snapshot =>
    snapshot(msg) && msg.sleepTimers?.[0]?.successorId === guest.memberId);
  leader.socket.close(1000, 'test');
  await listener.until((msg): msg is Snapshot =>
    snapshot(msg) && msg.members.some((item) => item.role === 'host' && !item.connected));
  for (let elapsed = 40_000; elapsed < 600_000; elapsed += 40_000) {
    await setClock(mf, host, now + elapsed);
    const probeId = 'guest-' + elapsed;
    listener.send({ type: 'clock_ping', probeId });
    await listener.until((msg): msg is Extract<ServerMessage, { type: 'clock_pong' }> =>
      msg.type === 'clock_pong' && msg.probeId === probeId);
    if (elapsed === 320_000) {
      const finishing = await listener.until((msg): msg is Snapshot =>
        snapshot(msg) && msg.sleepTimers?.[0]?.finishingSong === true);
      assert.equal(finishing.sleepTimers?.[0].endsAtServerMs, now + 600_000);
      assert.equal(finishing.currentTrack?.entryId, host.snapshot.currentTrack?.entryId);
      assert.equal(finishing.members.length, 2);
    }
  }
  await setClock(mf, host, now + 600_000, true);
  const handedOff = await listener.until((msg): msg is Snapshot =>
    snapshot(msg) && msg.members.length === 1 && msg.members[0]?.role === 'host');
  assert.equal(handedOff.members[0].memberId, guest.memberId);
  assert.deepEqual(handedOff.sleepTimers, []);
  assert.ok(handedOff.playbackRevision > host.snapshot.playbackRevision);
  assert.deepEqual(handedOff.queue, []);
  assert.equal(handedOff.active?.entryId, host.snapshot.queue[0].entryId);
  assert.equal(handedOff.active?.playing, true);
  assert.equal((await post(mf, path + '/settings', { guestControls: true }, guest)).status, 200);
  assert.equal((await post(mf, path + '/socket-ticket', undefined, host)).status, 401);
});

test('creation carries over active playback and the queue while joining keeps the room state', async (t) => {
  const mf = worker(undefined, true);
  t.after(() => mf.dispose());
  const [fixture, next, guestSong] = fixtures;
  const current = { ...fixture, durationMs: 20_000 };
  const positionMs = 12_000;
  const created = await post(mf, '', {
    displayName: 'Host', initialTrack: current, positionMs, initialPlaying: true, initialQueue: [next, next],
  });
  assert.equal(created.status, 201);
  const host = await created.json() as Session;
  assert.equal(host.snapshot.active?.playing, true);
  assert.equal(host.snapshot.active.positionMs, positionMs);
  assert.equal(host.snapshot.currentTrack?.videoId, current.videoId);
  assert.deepEqual(host.snapshot.queue.map((entry) => entry.videoId), [next.videoId, next.videoId]);
  const [first, second] = host.snapshot.queue.map((entry) => entry.entryId);
  assert.notEqual(first, second);

  const leader = await attach(mf, host);
  await leader.until(snapshot);
  const invite = new URLSearchParams(new URL(host.inviteUrl!).hash.slice(1)).get('invite');
  const joined = await post(mf, '/' + host.roomId + '/join', {
    displayName: 'Guest', invite, initialTrack: guestSong, initialPlaying: false, initialQueue: [guestSong],
  });
  assert.equal(joined.status, 200);
  const guest = await joined.json() as Session;
  assert.deepEqual(guest.snapshot.active, host.snapshot.active);
  assert.deepEqual(guest.snapshot.queue, host.snapshot.queue);
  const listener = await attach(mf, guest);
  assert.deepEqual((await listener.until(snapshot)).currentTrack, host.snapshot.currentTrack);

  const end = host.snapshot.active.effectiveAtServerMs + current.durationMs - positionMs;
  await setClock(mf, host, end, true);
  const advanced = await listener.until((event): event is Snapshot => snapshot(event) && event.active?.entryId === first);
  assert.equal(advanced.active?.playing, true);
  assert.equal(advanced.currentTrack?.videoId, next.videoId);
  assert.deepEqual(advanced.queue.map((entry) => entry.entryId), [second]);
});

test('shared song offers an app-only destination and validates the video ID', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const url = testOrigin + '/song/dQw4w9WgXcQ';
  const page = await mf.dispatchFetch(url);
  assert.equal(page.status, 200);
  assert.match(page.headers.get('Content-Type') ?? '', /text\/html/);
  const markup = await page.text();
  assert.match(markup, /href="musii:\/\/song\/dQw4w9WgXcQ"/);
  assert.doesNotMatch(markup, /youtube\.com|youtu\.be/);
  assert.equal((await mf.dispatchFetch(url, { method: 'POST' })).status, 405);
  const head = await mf.dispatchFetch(url, { method: 'HEAD' });
  assert.equal(head.status, 200);
  assert.equal(await head.text(), '');
  assert.equal((await mf.dispatchFetch(testOrigin + '/song/dQw4w9WgXcQ/extra')).status, 404);
  assert.equal((await mf.dispatchFetch(testOrigin + '/song/invalid')).status, 404);
});

test('collection commands preserve order and enforce playback permissions on the wire', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const guest = await (await post(mf, '/' + host.roomId + '/join', {
    displayName: 'Guest', invite: new URL(host.inviteUrl!).hash.split('invite=')[1],
  })).json() as Session;
  const leader = await attach(mf, host);
  const listener = await attach(mf, guest);
  const room = await listener.until(snapshot);
  assert.equal(room.collectionPlayback, true);
  const ack = (peer: typeof leader, commandId: string) => peer.until((message): message is Ack =>
    message.type === 'command_ack' && message.commandId === commandId);
  const tracks = fixtures.slice().reverse();
  const play = { type: 'command', commandId: 'play-collection', action: 'playCollection',
    expectedPlaybackRevision: room.playbackRevision, data: { tracks } };
  listener.send(play);
  assert.equal((await ack(listener, play.commandId)).code, 'HOST_ONLY');
  listener.send({ type: 'command', commandId: 'queue-collection', action: 'enqueueCollection', data: { tracks } });
  assert.equal((await ack(listener, 'queue-collection')).addedTracks, tracks.length);
  const queued = await leader.until((event): event is Snapshot => snapshot(event) && event.queue.length === tracks.length);
  assert.equal(queued.currentTrack, null);
  assert.deepEqual(queued.queue.map(({ videoId }) => videoId), tracks.map(({ videoId }) => videoId));

  leader.send(play);
  assert.equal((await ack(leader, play.commandId)).addedTracks, tracks.length);
  const playing = await leader.until((event): event is Snapshot => snapshot(event) && event.currentTrack?.videoId === tracks[0].videoId);
  assert.deepEqual(playing.queue.map(({ videoId }) => videoId), [...tracks.slice(1), ...tracks].map(({ videoId }) => videoId));
  assert.deepEqual(playing.queue.slice(tracks.length - 1), queued.queue);
  leader.send({ ...play, data: { tracks: fixtures } });
  await leader.until((event): event is Ack => event.type === 'command_ack' &&
    event.commandId === play.commandId && event.code === 'COMMAND_ID_REUSED');
});

test('the production Jam hostname associates with the Android release signer', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const path = '/.well-known/assetlinks.json';
  const association = await mf.dispatchFetch('https://jam.blackpiratex.com' + path);
  assert.equal(association.status, 200);
  assert.deepEqual(await association.json(), [{
    relation: ['delegate_permission/common.handle_all_urls'],
    target: {
      namespace: 'android_app',
      package_name: 'com.blackpirateapps.musii',
      sha256_cert_fingerprints: ['2A:8D:5F:B4:78:EC:41:47:7A:9C:5B:AD:AB:30:A4:2F:E6:D8:D5:C8:7E:35:73:22:96:87:4F:B9:BB:62:FA:32'],
    },
  }]);
  assert.deepEqual(await (await mf.dispatchFetch(testOrigin + path)).json(), []);
});

test('invite preview, atomic redemption, ticket replay, socket replacement, guest controls and leave', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const created = await post(mf, '', { displayName: 'Alex' });
  assert.equal(created.status, 201);
  assert.equal(created.headers.get('Cache-Control'), 'no-store');
  const host = await created.json() as Session;
  const firstTicket = await ticket(mf, host);
  assert.equal((await upgrade(mf, host, firstTicket, 'https://different.test')).status, 403);
  const old = await attach(mf, host, firstTicket);
  await old.until(snapshot);
  assert.equal((await upgrade(mf, host, firstTicket)).status, 401);
  const hostSocket = await attach(mf, host);
  await hostSocket.until(snapshot);
  old.socket.close();
  const invite = new URLSearchParams(new URL(host.inviteUrl!).hash.slice(1)).get('invite');
  assert.equal((await mf.dispatchFetch(testOrigin + '/join')).status, 200);
  const submissions = await Promise.all([1, 2].map(() => post(mf, '/' + host.roomId + '/join', { displayName: 'Alex', invite })));
  assert.deepEqual(submissions.map((reply) => reply.status).sort(), [200, 410]);
  const guest = await submissions.find((reply) => reply.status === 200)!.json() as Session;
  assert.equal(guest.snapshot.members[0].connected, true);
  const guestSocket = await attach(mf, guest);
  await guestSocket.until(snapshot);
  assert.equal((await post(mf, '/' + host.roomId + '/invite', undefined, host)).status, 200);
  guestSocket.send({ type: 'command', commandId: 'guest-next', action: 'next', expectedPlaybackRevision: 0 });
  const denied = await guestSocket.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === 'guest-next');
  assert.equal(denied.code, 'HOST_ONLY');
  const payload = { type: 'command', commandId: 'enqueue', action: 'enqueue', data: fixtures[0] };
  guestSocket.send(payload);
  guestSocket.send(payload);
  await hostSocket.until((msg): msg is Snapshot => snapshot(msg) && msg.queue.length === 1);
  await guestSocket.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === 'enqueue');
  assert.equal((await post(mf, '/' + host.roomId + '/leave', undefined, guest)).status, 200);
  assert.equal((await post(mf, '/' + host.roomId + '/socket-ticket', undefined, guest)).status, 401);
  assert.equal((await post(mf, '/' + host.roomId + '/join', { displayName: 'Alex', invite })).status, 410);
  assert.equal((await post(mf, '/' + host.roomId + '/invite', undefined, host)).status, 200);
  const next = { type: 'command', commandId: 'next', action: 'next', expectedPlaybackRevision: 0 };
  hostSocket.send(next);
  await hostSocket.until((msg): msg is Snapshot => snapshot(msg) && msg.active?.videoId === fixtures[0].videoId);
  hostSocket.send({ ...next, commandId: 'stale', action: 'seek', data: { positionMs: 20 } });
  const stale = await hostSocket.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === 'stale');
  assert.equal(stale.code, 'STALE_PLAYBACK');
  assert.equal((await post(mf, '/' + host.roomId + '/leave', undefined, host)).status, 200);
  await hostSocket.until((msg) => msg.type === 'room_ended');
  assert.equal((await post(mf, '/' + host.roomId + '/socket-ticket', undefined, host)).status, 410);
});

test('five seats, guest invitations and shared playback, and host-only moderation', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0] })).json() as Session;
  const room = '/' + host.roomId;
  const joinWith = (link: string, displayName: string) =>
    post(mf, room + '/join', { displayName, invite: new URLSearchParams(new URL(link).hash.slice(1)).get('invite') });
  const inviteFrom = async (session: Session) => {
    const response = await post(mf, room + '/invite', undefined, session);
    assert.equal(response.status, 200);
    return (await response.json() as { inviteUrl: string }).inviteUrl;
  };
  const guests = [await (await joinWith(host.inviteUrl!, 'Guest 1')).json() as Session];
  for (let number = 2; number <= 4; number++) {
    const response = await joinWith(await inviteFrom(guests.at(-1)!), 'Guest ' + number);
    assert.equal(response.status, 200);
    guests.push(await response.json() as Session);
  }
  const [guest, secondGuest] = guests;
  assert.equal(guests.at(-1)!.snapshot.members.length, 5);
  assert.equal((await joinWith(host.inviteUrl!, 'Overflow')).status, 409);
  assert.equal((await post(mf, room + '/invite', undefined, guest)).status, 409);
  assert.equal((await post(mf, room + '/settings', { guestControls: true }, guest)).status, 403);
  assert.equal((await post(mf, room + '/remove', { memberId: secondGuest.memberId }, guest)).status, 403);
  assert.equal((await post(mf, room + '/remove', { memberId: host.memberId }, host)).status, 404);
  const peer = await attach(mf, host);
  const actor = await attach(mf, guest);
  const removed = await attach(mf, secondGuest);
  const playTrack = { type: 'command', action: 'playTrack', expectedPlaybackRevision: 1, data: fixtures[2] };
  actor.send({ ...playTrack, commandId: 'play-denied' });
  const denied = await actor.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === 'play-denied');
  assert.equal(denied.code, 'HOST_ONLY');
  assert.equal((await post(mf, room + '/settings', { guestControls: true }, host)).status, 200);
  await actor.until((msg): msg is Snapshot => snapshot(msg) && msg.guestControls === true);
  for (const [index, fixture] of fixtures.slice(1, 3).entries()) {
    actor.send({ type: 'command', commandId: 'enqueue-' + index, action: 'enqueue', data: fixture });
  }
  await actor.until((msg): msg is Snapshot => snapshot(msg) && msg.queue.length === 2);
  actor.send({ type: 'command', commandId: 'next-1', action: 'next', expectedPlaybackRevision: 1 });
  const first = await actor.until((msg): msg is Snapshot => snapshot(msg) && msg.active?.videoId === fixtures[1].videoId);
  actor.send({ ...playTrack, commandId: 'play-now' });
  await actor.until((msg): msg is Snapshot => snapshot(msg) && msg.active?.videoId === fixtures[2].videoId);
  const final = await peer.until((msg): msg is Snapshot => snapshot(msg) && msg.active?.videoId === fixtures[2].videoId);
  assert.equal(final.active?.playing, true);
  assert.equal(final.queue.length, 1);
  assert.notEqual(final.queue[0].entryId, final.currentTrack?.entryId);
  assert.ok(!peer.messages.filter(snapshot).some((msg) => msg.active?.transitionId === first.active?.transitionId));
  assert.equal((await post(mf, room + '/remove', { memberId: secondGuest.memberId }, host)).status, 200);
  const ended = await removed.until((msg) => msg.type === 'room_ended');
  assert.equal(ended.reason, 'REMOVED');
  assert.equal((await post(mf, room + '/socket-ticket', undefined, secondGuest)).status, 401);
  assert.equal((await joinWith(await inviteFrom(guest), 'New guest')).status, 200);
});

test('copying an invite preserves it across other joins and a temporarily full room', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const room = '/' + host.roomId;
  const joinWith = (link: string) => post(mf, room + '/join', {
    displayName: 'Guest', invite: new URLSearchParams(new URL(link).hash.slice(1)).get('invite'),
  });
  const copy = async (owner: Session, rotate = false) => {
    const response = await post(mf, room + (rotate ? '/rotate-invite' : '/invite'), undefined, owner);
    assert.equal(response.status, 200);
    return await response.json() as { inviteUrl: string; inviteVersion: number; inviteTtlMs: number };
  };
  assert.equal((await copy(host)).inviteUrl, host.inviteUrl);
  const guest = await (await joinWith(host.inviteUrl!)).json() as Session;
  const outstanding = await copy(host);
  assert.notEqual(outstanding.inviteUrl, host.inviteUrl);
  let inviter = guest;
  for (let i = 0; i < 3; i++) {
    const response = await joinWith((await copy(inviter)).inviteUrl);
    assert.equal(response.status, 200);
    inviter = await response.json() as Session;
    if (i < 2) {
      const repeated = await copy(host);
      assert.equal(repeated.inviteUrl, outstanding.inviteUrl);
      assert.equal(repeated.inviteVersion, outstanding.inviteVersion);
      assert.ok(repeated.inviteTtlMs <= outstanding.inviteTtlMs);
    }
  }
  assert.equal((await joinWith(outstanding.inviteUrl)).status, 409);
  assert.equal((await post(mf, room + '/leave', undefined, inviter)).status, 200);
  assert.equal((await copy(host)).inviteUrl, outstanding.inviteUrl);
  const redeemed = await joinWith(outstanding.inviteUrl);
  assert.equal(redeemed.status, 200);
  assert.equal((await post(mf, room + '/leave', undefined, await redeemed.json() as Session)).status, 200);
  assert.equal((await joinWith(outstanding.inviteUrl)).status, 410);
  const beforeRotation = await copy(host);
  const rotated = await copy(host, true);
  assert.equal(rotated.inviteVersion, beforeRotation.inviteVersion + 1);
  assert.equal((await joinWith(beforeRotation.inviteUrl)).status, 410);
  assert.equal((await joinWith(rotated.inviteUrl)).status, 200);
});

test('the ordinary command limit counts queue rejections and exempts authorized track changes', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const room = '/' + host.roomId;
  const invite = new URLSearchParams(new URL(host.inviteUrl!).hash.slice(1)).get('invite');
  const guest = await (await post(mf, room + '/join', { displayName: 'Guest', invite })).json() as Session;
  assert.equal((await post(mf, room + '/settings', { guestControls: true }, host)).status, 200);
  const actor = await attach(mf, guest);
  await actor.until(snapshot);
  const ack = (commandId: string) => actor.until((message): message is Ack =>
    message.type === 'command_ack' && message.commandId === commandId);
  for (let i = 1; i <= 61; i++) {
    actor.send({ type: 'command', action: 'enqueue', commandId: 'queue-' + i, data: fixtures[0] });
  }
  assert.equal((await ack('queue-50')).accepted, true);
  assert.equal((await ack('queue-60')).code, 'QUEUE_FULL');
  assert.equal((await ack('queue-61')).code, 'RATE_LIMITED');
  actor.send({ type: 'command', action: 'next', commandId: 'next', expectedPlaybackRevision: 0 });
  const next = await ack('next');
  assert.equal(next.accepted, true);
  actor.send({ type: 'command', action: 'playTrack', commandId: 'play-now', expectedPlaybackRevision: next.playbackRevision, data: fixtures[1] });
  assert.equal((await ack('play-now')).accepted, true);
});

test('a committed transition and alarm survive a runtime restart', async (t) => {
  const directory = await mkdtemp(join(tmpdir(), 'musii-jam-'));
  let mf = worker(directory);
  t.after(async () => { await mf.dispose(); await rm(directory, { recursive: true, force: true }); });
  const created = await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0] });
  assert.equal(created.status, 201);
  const host = await created.json() as Session;
  const connection = await attach(mf, host);
  await connection.until(snapshot);
  connection.send({ type: 'command', commandId: 'play', action: 'play', expectedPlaybackRevision: 1 });
  const before = await connection.until((msg): msg is Snapshot => snapshot(msg) && msg.pending !== null);
  const transition = before.pending!.transitionId;
  await mf.dispose();
  mf = worker(directory);
  const restored = await attach(mf, host);
  const after = await restored.until((msg): msg is Snapshot => snapshot(msg) && msg.active?.transitionId === transition);
  assert.equal(after.active?.playing, true);
  assert.equal(after.clockEpoch, host.snapshot.clockEpoch);
  assert.equal(after.pending, null);
});

test('oversized bodies, invalid names and public request rate are bounded', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  assert.equal((await post(mf, '', { displayName: 'Hi', padding: 'a'.repeat(8192) })).status, 413);
  assert.equal((await post(mf, '', { displayName: 'Invalid\n' })).status, 400);
  const remaining = await Promise.all([1, 2, 3, 4, 5].map(() => post(mf, '', { displayName: 'Host' })));
  assert.ok(remaining.some((response) => response.status === 429));
});

test('queue commands enforce current permissions and reject stale targets across sockets', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const invite = new URLSearchParams(new URL(host.inviteUrl!).hash.slice(1)).get('invite');
  const guest = await (await post(mf, '/' + host.roomId + '/join', { displayName: 'Guest', invite })).json() as Session;
  const hostPeer = await attach(mf, host);
  const guestPeer = await attach(mf, guest);

  const send = async (peer: typeof hostPeer, commandId: string, action: string, data: unknown) => {
    peer.send({ type: 'command', commandId, action, data });
    return await peer.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === commandId);
  };

  assert.equal((await send(guestPeer, 'enqueue-one', 'enqueue', fixtures[0])).accepted, true);
  assert.equal((await send(guestPeer, 'enqueue-two', 'enqueue', fixtures[0])).accepted, true);
  assert.equal((await send(guestPeer, 'enqueue-three', 'enqueue', fixtures[0])).accepted, true);
  const queued = await guestPeer.until((msg): msg is Snapshot => snapshot(msg) && msg.queue.length === 3);
  const [first, second, third] = queued.queue.map(({ entryId }) => entryId);
  assert.equal((await send(guestPeer, 'unauthorized', 'removeEntry', { entryId: second })).code, 'HOST_ONLY');
  const settings = '/' + host.roomId + '/settings';
  assert.equal((await post(mf, settings, { guestControls: true }, host)).status, 200);

  // Both clients base their requests on the same order. The move remains valid
  // against the newest queue whichever request reaches the Worker first.
  const move = { entryId: third, neighborId: first, placement: 'before' };
  const [moved, removed] = await Promise.all([
    send(guestPeer, 'move', 'moveEntry', move),
    send(hostPeer, 'remove', 'removeEntry', { entryId: second }),
  ]);
  assert.ok(moved.accepted && removed.accepted);
  for (const peer of [hostPeer, guestPeer]) {
    await peer.until((msg): msg is Snapshot => snapshot(msg) &&
      msg.queue.length === 2 && msg.queue[0].entryId === third && msg.queue[1].entryId === first);
  }
  assert.equal((await send(guestPeer, 'stale-target', 'moveEntry', { ...move, neighborId: second })).code, 'STALE_QUEUE');
  assert.equal((await post(mf, settings, { guestControls: false }, host)).status, 200);
  assert.equal((await send(guestPeer, 'permission-changed', 'removeEntry', { entryId: first })).code, 'HOST_ONLY');

  assert.equal((await send(hostPeer, 'invalid-payload', 'moveEntry', { ...move, placement: 'beside' })).code, 'INVALID_COMMAND');
  const currentRevision = Math.max(moved.revision, removed.revision);
  guestPeer.socket.close();
  const guestAgain = await attach(mf, guest);
  const confirmed = await guestAgain.until(snapshot);
  assert.ok(confirmed.revision > currentRevision);
  assert.deepEqual(confirmed.queue.map(({ entryId }) => entryId), [third, first]);
  assert.equal(confirmed.guestControls, false);
});

type Peer = Awaited<ReturnType<typeof attach>>;
type ChatAck = Extract<ChatEvent, { type: 'chat_ack' }>;
type ChatError = Extract<ChatEvent, { type: 'chat_error' }>;
type ReplayComplete = Extract<ChatEvent, { complete: true }>;

async function syncChat(peer: Peer, after?: number) {
  peer.send({ type: 'chat_sync', after });
  return peer.until((event): event is ReplayComplete => event.type === 'chat_replay' && 'complete' in event);
}

function replayed(peer: Peer): ChatMessage[] {
  return peer.messages.flatMap((event) => event.type === 'chat_replay' && 'messages' in event ? event.messages : []);
}

function chatAck(peer: Peer, clientId: string, sequence?: number) {
  return peer.until((event): event is ChatAck =>
    event.type === 'chat_ack' && event.clientId === clientId && (sequence === undefined || event.sequence === sequence));
}

function chatError(peer: Peer, clientId: string | undefined, code: ChatError['code']) {
  return peer.until((event): event is ChatError => event.type === 'chat_error' && event.clientId === clientId && event.code === code);
}

async function setClock(mf: Miniflare, session: Session, now: number, alarm = false) {
  const ns = await mf.getDurableObjectNamespace('ROOMS');
  const stub = ns.get(ns.idFromName(session.roomId));
  const response = await stub.fetch('http://internal/test-clock?now=' + now + (alarm ? '&alarm=1' : ''));
  assert.equal(response.status, 200);
  return await response.json() as { alarm: number | null; metadata?: { sequence: number; cleanupAt: number | null }; rows: number | null; songReactions?: unknown };
}

async function heartbeat(peer: Peer, now: number) {
  const probeId = 'ping-' + now;
  peer.send({ type: 'clock_ping', probeId });
  await peer.until((event): event is Extract<ServerMessage, { type: 'clock_pong' }> =>
    event.type === 'clock_pong' && event.probeId === probeId);
}

const say = (peer: Peer, clientId: string, body: string) => peer.send({ type: 'chat_send', clientId, body });

test('chat is opt-in, room-scoped, independent of playback, and deduplicated across socket replacement', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Alex' })).json() as Session;
  const guest = await (await post(mf, '/' + host.roomId + '/join', {
    displayName: 'Alex', invite: new URL(host.inviteUrl!).hash.split('invite=')[1],
  })).json() as Session;
  const other = await (await post(mf, '', { displayName: 'Elsewhere' })).json() as Session;
  const hostPeer = await attach(mf, host);
  const legacy = await attach(mf, guest);
  const isolated = await attach(mf, other);
  assert.equal((await hostPeer.until(snapshot)).chat, true);
  await syncChat(isolated);
  assert.equal((await syncChat(hostPeer)).highWater, 0);
  await heartbeat(hostPeer, 0);
  const snapshotCount = hostPeer.messages.filter(snapshot).length;
  say(hostPeer, 'lost-ack', '  <script>𝄞</script>\r\nhello  ');
  const first = await chatAck(hostPeer, 'lost-ack', 1);
  assert.equal(first.sequence, 1);
  await heartbeat(hostPeer, 1);
  assert.equal(hostPeer.messages.filter(snapshot).length, snapshotCount);
  await heartbeat(legacy, 1);
  await heartbeat(isolated, 1);
  assert.ok(!legacy.messages.some((event) => event.type.startsWith('chat_')));
  assert.deepEqual(replayed(isolated), []);
  assert.ok(!isolated.messages.some((event) => event.type === 'chat_message'));

  const superseded = new Promise<string>((resolve) =>
    hostPeer.socket.addEventListener('close', (event) => resolve(event.reason)));
  const replacement = await attach(mf, host);
  assert.equal(await superseded, 'MEMBERSHIP_REPLACED');
  replacement.send({ type: 'chat_sync', after: -1 });
  await chatError(replacement, undefined, 'CHAT_INVALID_CURSOR');
  say(replacement, 'unsynced', 'hello');
  await chatError(replacement, 'unsynced', 'CHAT_NOT_SYNCED');
  await syncChat(replacement, 0);
  assert.deepEqual(replayed(replacement).map(({ body, senderId }) => [body, senderId]), [
    ['<script>𝄞</script>\nhello', host.memberId],
  ]);
  say(replacement, 'lost-ack', '<script>𝄞</script>\nhello');
  await chatAck(replacement, 'lost-ack', 1);
  say(replacement, 'lost-ack', 'other body');
  await chatError(replacement, 'lost-ack', 'CHAT_ID_REUSED');
  await assert.rejects(() => ticket(mf, { ...host, credential: guest.credential + 'bad' }));

  const guestPeer = await attach(mf, guest);
  // The ordered room path serializes concurrent replay and live delivery.
  const catchup = syncChat(guestPeer);
  say(replacement, 'host-parallel', 'hi');
  await catchup;
  await chatAck(replacement, 'host-parallel', 2);
  say(replacement, 'host-also', 'hello too');
  say(guestPeer, 'guest-parallel', 'hello');
  await Promise.all([chatAck(replacement, 'host-also'), chatAck(guestPeer, 'guest-parallel')]);
  await heartbeat(replacement, 2);
  await heartbeat(guestPeer, 2);
  for (const peer of [replacement, guestPeer]) {
    const chatFrames = peer.messages.filter((event) => event.type === 'chat_message');
    const all = [...replayed(peer), ...chatFrames.map((event) => event.message)];
    assert.deepEqual(all.map((item) => item.sequence), [1, 2, 3, 4]);
    assert.deepEqual(all.slice(0, 2).map((item) => item.senderId), [host.memberId, host.memberId]);
    assert.deepEqual(new Set(all.slice(2).map((item) => item.senderId)), new Set([host.memberId, guest.memberId]));
    assert.ok(all.every((item) => item.senderName === 'Alex'));
    const latest = peer.messages.filter(snapshot).at(-1)!;
    assert.equal(latest.playbackRevision, 0);
    assert.equal(latest.guestControls, false);
    assert.deepEqual(latest.queue, []);
  }
  assert.equal((await post(mf, '/' + host.roomId + '/remove', { memberId: guest.memberId }, host)).status, 200);
  assert.equal((await post(mf, '/' + guest.roomId + '/socket-ticket', undefined, guest)).status, 401);
});

test('chat quotes survive replay and deduplication after the original expires', async (t) => {
  const mf = worker(undefined, true);
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const base = Date.now() + 1000;
  await setClock(mf, host, base);
  let peer = await attach(mf, host);
  assert.equal((await peer.until(snapshot)).chatReplies, true);
  await syncChat(peer);
  const original = '🎵'.repeat(500);
  say(peer, 'original', original);
  await chatAck(peer, 'original', 1);

  await setClock(mf, host, base + 5000);
  const reply = { type: 'chat_send', clientId: 'reply', body: original, replyTo: 1 };
  peer.send({ ...reply, quote: { senderName: 'Forged name', body: 'Forged text' } });
  await chatAck(peer, 'reply', 2);
  const quote = { sequence: 1, senderName: 'Host', body: '🎵'.repeat(120) + '…' };
  const live = await peer.until((event): event is Extract<ChatEvent, { type: 'chat_message' }> =>
    event.type === 'chat_message' && event.message.clientId === 'reply');
  assert.deepEqual(live.message.quote, quote);
  say(peer, 'reply', original);
  await chatError(peer, 'reply', 'CHAT_ID_REUSED');
  peer.send({ ...reply, clientId: 'invalid', replyTo: 0 });
  await chatError(peer, 'invalid', 'CHAT_INVALID_QUOTE');
  peer.send({ ...reply, clientId: 'missing', replyTo: 100 });
  await chatError(peer, 'missing', 'CHAT_QUOTE_UNAVAILABLE');

  const expiry = base + chatRetentionMs;
  for (let now = base + 20_000; now < expiry; now += 20_000) {
    await setClock(mf, host, now);
    await heartbeat(peer, now);
  }
  await setClock(mf, host, expiry);
  peer = await attach(mf, host);
  assert.equal((await syncChat(peer, 0)).expiredGap, true);
  assert.deepEqual(replayed(peer), [live.message]);
  peer.send(reply);
  await chatAck(peer, 'reply', 2);
  peer.send({ ...reply, clientId: 'expired' });
  await chatError(peer, 'expired', 'CHAT_QUOTE_UNAVAILABLE');
  say(peer, 'new-plain', 'The room can still chat.');
  await chatAck(peer, 'new-plain', 3);
});

test('chat applies durable limits, strict replay expiry, bounded cleanup, and resets on teardown', async (t) => {
  const directory = await mkdtemp(join(tmpdir(), 'musii-chat-'));
  let mf = worker(directory, true);
  t.after(async () => { await mf.dispose(); await rm(directory, { recursive: true, force: true }); });
  const host = await (await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0] })).json() as Session;
  const base = Date.now() + 1000;
  await setClock(mf, host, base);
  let peer = await attach(mf, host);
  await syncChat(peer);
  for (const [clientId, body] of [
    ['empty', '  \n '], ['control', 'hello\x00'], ['tab', 'hello\troom'], ['surrogate', '\ud800'], ['long', '😀'.repeat(501)],
  ]) {
    say(peer, clientId, body);
    await chatError(peer, clientId, 'CHAT_INVALID_BODY');
  }
  say(peer, 'not a valid id', 'text');
  await chatError(peer, undefined, 'CHAT_INVALID_ID');
  const body = '😀'.repeat(500);
  for (let index = 0; index < 5; index++) say(peer, 'first-' + index, body);
  assert.equal((await chatAck(peer, 'first-4')).sequence, 5);
  assert.equal((await setClock(mf, host, base)).rows, 5);
  await mf.dispose();
  mf = worker(directory, true);
  await setClock(mf, host, base + 1);
  peer = await attach(mf, host);
  assert.equal((await syncChat(peer, 0)).highWater, 5);
  assert.equal(replayed(peer).length, 5);
  assert.ok(peer.messages.filter((event) => event.type === 'chat_replay').length > 2);
  assert.ok(peer.messages.filter((event) => event.type === 'chat_replay')
    .every((event) => Buffer.byteLength(JSON.stringify(event)) <= maxMessageBytes));
  say(peer, 'first-0', body);
  await chatAck(peer, 'first-0', 1);
  say(peer, 'rate', 'limited');
  assert.equal((await chatError(peer, 'rate', 'CHAT_RATE_LIMIT')).retryAt, base + chatRateWindowMs);

  for (let batch = 1; batch < chatRoomLimit / 5; batch++) {
    const now = base + batch * chatRateWindowMs;
    await setClock(mf, host, now);
    await heartbeat(peer, now);
    for (let index = 0; index < 5; index++) say(peer, 'batch-' + batch + '-' + index, 'test');
    await chatAck(peer, 'batch-' + batch + '-4');
  }
  const fullAt = base + chatRoomLimit / 5 * chatRateWindowMs;
  await setClock(mf, host, fullAt);
  say(peer, 'full', 'waiting for space');
  assert.equal((await chatError(peer, 'full', 'CHAT_BUFFER_FULL')).retryAt, base + chatRetentionMs);

  const expiry = base + chatRetentionMs;
  for (let now = fullAt + 20_000; now < expiry; now += 20_000) {
    await setClock(mf, host, now);
    await heartbeat(peer, now);
  }
  await setClock(mf, host, expiry);
  peer = await attach(mf, host);
  assert.equal((await syncChat(peer, 2)).expiredGap, true);
  assert.equal(replayed(peer).length, 295);
  assert.equal(replayed(peer)[0].sequence, 6);
  assert.equal((await setClock(mf, host, expiry)).rows, 300);
  say(peer, 'full', 'now there is space');
  await chatAck(peer, 'full', 301);

  const cleanup = expiry + chatCleanupDelayMs;
  await setClock(mf, host, cleanup - 1);
  await heartbeat(peer, cleanup - 1);
  peer.send({ type: 'command', commandId: 'play', action: 'play', expectedPlaybackRevision: 1 });
  const pending = await peer.until((event): event is Snapshot => snapshot(event) && event.pending !== null);
  assert.equal((await setClock(mf, host, cleanup - 1)).alarm, cleanup);
  const cleaned = await setClock(mf, host, cleanup, true);
  assert.equal(cleaned.rows, 281);
  assert.equal(cleaned.alarm, pending.pending!.effectiveAtServerMs);
  await setClock(mf, host, cleaned.alarm!, true);
  await peer.until((event): event is Snapshot => snapshot(event) && event.active?.playing === true && event.pending === null);

  const lastCleanup = expiry + chatRetentionMs + chatCleanupDelayMs;
  for (let now = cleaned.alarm! + 20_000; now < lastCleanup; now += 20_000) {
    await setClock(mf, host, now);
    await heartbeat(peer, now);
  }
  const empty = await setClock(mf, host, lastCleanup, true);
  assert.equal(empty.rows, 0);
  assert.deepEqual(empty.metadata, { sequence: 301, cleanupAt: null });
  say(peer, 'after-empty', 'still here');
  await chatAck(peer, 'after-empty', 302);

  assert.equal((await post(mf, '/' + host.roomId + '/leave', undefined, host)).status, 200);
  const ended = await setClock(mf, host, lastCleanup + 3000);
  assert.equal(ended.rows, null);
  assert.equal(ended.metadata, undefined);
  assert.equal((await post(mf, '/' + host.roomId + '/socket-ticket', undefined, host)).status, 410);
});

test('a guest returning after the membership grace period cannot replay chat', async (t) => {
  const mf = worker(undefined, true);
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const base = Date.now() + 1000;
  await setClock(mf, host, base);
  const guest = await (await post(mf, '/' + host.roomId + '/join', {
    displayName: 'Guest', invite: new URL(host.inviteUrl!).hash.split('invite=')[1],
  })).json() as Session;
  const hostPeer = await attach(mf, host);
  const guestPeer = await attach(mf, guest);
  await syncChat(hostPeer);
  await syncChat(guestPeer);
  const closed = new Promise<void>((resolve) => guestPeer.socket.addEventListener('close', () => resolve()));
  guestPeer.socket.close();
  await closed;
  await hostPeer.until((event): event is Snapshot => snapshot(event) &&
    event.members.some((member) => member.memberId === guest.memberId && !member.connected));
  await setClock(mf, host, base + 40_000);
  await heartbeat(hostPeer, base + 40_000);
  say(hostPeer, 'only-host', 'Host remains connected');
  await chatAck(hostPeer, 'only-host', 1);
  await setClock(mf, host, base + 60_001, true);
  assert.equal((await post(mf, '/' + guest.roomId + '/socket-ticket', undefined, guest)).status, 401);
  assert.equal((await setClock(mf, host, base + 60_001)).rows, 1);
});

test('oversized chat frames close the socket without storing a message', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const peer = await attach(mf, host);
  await syncChat(peer);
  const closed = new Promise<number>((resolve) => peer.socket.addEventListener('close', (event) => resolve(event.code)));
  say(peer, 'over-cap', '😀'.repeat(maxMessageBytes));
  assert.equal(await closed, 1009);
  const replacement = await attach(mf, host);
  assert.equal((await syncChat(replacement)).highWater, 0);
});

test('Song Turn gates legacy sockets, orders assignments and preserves a committed pick across restart', async (t) => {
  const directory = await mkdtemp(join(tmpdir(), 'musii-turn-'));
  let mf = worker(directory);
  t.after(async () => { await mf.dispose(); await rm(directory, { recursive: true, force: true }); });
  const host = await (await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0] })).json() as Session;
  const room = '/' + host.roomId;
  const invite = new URLSearchParams(new URL(host.inviteUrl!).hash.slice(1)).get('invite');
  const guest = await (await post(mf, room + '/join', { displayName: 'Guest', invite })).json() as Session;
  const capable = async (session: Session) => attach(mf, session, await ticket(mf, session, true));
  const actor = await capable(host);
  const legacy = await attach(mf, guest);
  await legacy.until(snapshot);
  const ack = (peer: Awaited<ReturnType<typeof attach>>, commandId: string) =>
    peer.until((event): event is Ack => event.type === 'command_ack' && event.commandId === commandId);
  const send = (peer: Awaited<ReturnType<typeof attach>>, commandId: string, action: string, data: unknown) =>
    peer.send({ type: 'command', commandId, action, data });
  const wait = (peer: Awaited<ReturnType<typeof attach>>, match: (state: Snapshot) => boolean) =>
    peer.until((event): event is Snapshot => snapshot(event) && match(event));
  const empty = { assignmentId: null, targetId: guest.memberId, expectedTurnRevision: 0 };
  assert.equal((await actor.until(snapshot)).songTurn, null);
  assert.equal((await legacy.until(snapshot)).songTurn, undefined);
  send(actor, 'off', 'giveTurn', empty);
  assert.equal((await ack(actor, 'off')).code, 'TURN_DISABLED');
  assert.equal((await post(mf, room + '/settings', { guestControls: true }, guest)).status, 403);
  await post(mf, room + '/settings', { guestControls: true }, host);
  const enabled = await wait(actor, (state) => state.guestControls === true);
  const original = { ...empty, expectedTurnRevision: enabled.songTurnRevision! };
  send(actor, 'legacy', 'giveTurn', original);
  assert.equal((await ack(actor, 'legacy')).code, 'TURN_UNAVAILABLE');
  send(legacy, 'queue', 'enqueue', { ...fixtures[1], addedBy: { memberId: host.memberId, displayName: 'Forged' } });
  assert.ok((await ack(legacy, 'queue')).accepted);
  const queued = await wait(actor, (state) => state.queue.length === 1);
  assert.deepEqual(queued.queue[0].addedBy, { memberId: guest.memberId, displayName: 'Guest' });

  let peer = await capable(guest);
  await wait(actor, (state) => state.members.some((member) => member.memberId === guest.memberId && member.songTurn === true));
  send(actor, 'give', 'giveTurn', original);
  const given = await wait(peer, (state) => state.songTurn?.memberId === guest.memberId);
  const first = given.songTurn!.assignmentId;
  send(actor, 'occupied', 'giveTurn', original);
  assert.equal((await ack(actor, 'occupied')).code, 'TURN_STALE');
  send(actor, 'same', 'giveTurn', { ...original, assignmentId: first });
  assert.equal((await ack(actor, 'same')).revision, given.revision);
  peer.socket.close();
  await wait(actor, (state) => state.songTurn?.assignmentId === first &&
    state.members.some((member) => member.memberId === guest.memberId && !member.connected));
  peer = await capable(guest);
  assert.equal((await wait(peer, (state) => state.songTurn?.assignmentId === first)).songTurn?.memberId, guest.memberId);
  send(peer, 'pass', 'passTurn', { assignmentId: first, targetId: host.memberId });
  send(peer, 'racing-pick', 'pickTurn', { assignmentId: first, track: fixtures[2] });
  const passed = await wait(actor, (state) => state.songTurn?.memberId === host.memberId);
  assert.equal((await ack(peer, 'racing-pick')).code, 'TURN_STALE');
  assert.notEqual(passed.songTurn!.assignmentId, first);
  assert.equal(passed.playbackRevision, given.playbackRevision);
  send(actor, 'invalid', 'pickTurn', { assignmentId: passed.songTurn!.assignmentId, track: { ...fixtures[1], durationMs: 0 } });
  assert.equal((await ack(actor, 'invalid')).code, 'TURN_INVALID_TRACK');

  const forged = { memberId: guest.memberId, displayName: 'Forged picker' };
  const pick = {
    assignmentId: passed.songTurn!.assignmentId,
    track: { ...fixtures[1], addedBy: forged, pickedBy: forged },
    pickedBy: forged,
  };
  send(actor, 'pick', 'pickTurn', pick);
  const picked = await wait(peer, (state) => state.songTurn === null && state.queue[0].pickedBy !== undefined);
  const accepted = await ack(actor, 'pick');
  assert.ok(accepted.accepted);
  assert.equal(picked.queue[0].entryId, queued.queue[0].entryId);
  assert.deepEqual(picked.queue[0].pickedBy, { memberId: host.memberId, displayName: 'Host' });
  assert.equal(picked.active?.transitionId, given.active?.transitionId);
  assert.equal(picked.playbackRevision, given.playbackRevision);

  await mf.dispose();
  mf = worker(directory);
  const restored = await capable(host);
  assert.deepEqual((await restored.until(snapshot)).queue, picked.queue);
  send(restored, 'pick', 'pickTurn', pick);
  assert.deepEqual(await ack(restored, 'pick'), accepted);
  peer = await capable(guest);
  const afterRestart = await restored.until(snapshot);
  send(restored, 'old-empty-slot', 'giveTurn', original);
  assert.equal((await ack(restored, 'old-empty-slot')).code, 'TURN_STALE');
  send(restored, 'give-again', 'giveTurn', { ...empty, expectedTurnRevision: afterRestart.songTurnRevision });
  const another = await wait(peer, (state) => state.songTurn?.memberId === guest.memberId);
  await post(mf, room + '/settings', { guestControls: false }, host);
  const disabled = await wait(peer, (state) => state.revision > another.revision && state.guestControls === false);
  assert.equal(disabled.songTurn, null);
  assert.deepEqual(disabled.queue, picked.queue);
  await post(mf, room + '/settings', { guestControls: true }, host);
  send(peer, 'stale-pick', 'pickTurn', { assignmentId: another.songTurn!.assignmentId, track: fixtures[0] });
  assert.equal((await ack(peer, 'stale-pick')).code, 'TURN_STALE');
  const reenabled = await wait(restored, (state) => state.revision > disabled.revision && state.guestControls === true);
  send(restored, 'give-before-leave', 'giveTurn', { ...empty, expectedTurnRevision: reenabled.songTurnRevision });
  const departing = await wait(restored, (state) => state.revision > disabled.revision && state.songTurn?.memberId === guest.memberId);
  await post(mf, room + '/leave', undefined, guest);
  const departed = await wait(restored, (state) => state.revision > departing.revision && state.members.length === 1);
  assert.equal(departed.songTurn, null);
  assert.deepEqual(departed.queue, picked.queue);
});

const reactionPeer = async (mf: Miniflare, session: Session) =>
  attach(mf, session, await ticket(mf, session, false, true, false, true));

function react(peer: Peer, state: SongReactionState, commandId: string, reaction: unknown, overrides = {}) {
  peer.send({
    type: 'song_react', commandId, reaction, entryId: state.entryId, roundId: state.roundId,
    expectedVersion: state.version, ...overrides,
  });
  return peer.until((event): event is SongReactionEvent =>
    (event.type === 'song_reaction_state' || event.type === 'song_reaction_error') && event.commandId === commandId);
}

function reactionState(event: SongReactionEvent) {
  assert.equal(event.type, 'song_reaction_state', JSON.stringify(event));
  return event;
}

test('song reactions are independent, idempotent and limited to capable authenticated members', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0] })).json() as Session;
  const path = '/' + host.roomId;
  assert.equal((await post(mf, path + '/socket-ticket', { songReactions: true })).status, 401);
  assert.equal((await upgrade(mf, host, 'x'.repeat(43))).status, 401);
  const guest = await (await post(mf, path + '/join', {
    displayName: 'Guest', invite: new URL(host.inviteUrl!).hash.split('invite=')[1],
  })).json() as Session;
  const legacy = await attach(mf, guest);
  assert.equal((await legacy.until(snapshot)).songReactions, undefined);
  const leader = await reactionPeer(mf, host);
  const first = (await leader.until(snapshot)).songReactionState!;
  assert.ok(first);
  legacy.send({ type: 'song_react', commandId: 'unsupported', ...first, expectedVersion: 0, reaction: 'love' });
  await heartbeat(legacy, Date.now());
  assert.ok(legacy.messages.every((event) => !event.type.startsWith('song_reaction')));
  assert.ok(leader.messages.every((event) => !event.type.startsWith('song_reaction')));

  const listener = await reactionPeer(mf, guest);
  const initial = await listener.until(snapshot);
  assert.equal(initial.guestControls, false);
  const guestState = initial.songReactionState!;
  assert.deepEqual(guestState.counts, {});
  const rejected = await react(listener, guestState, 'emoji', '❤️');
  assert.equal(rejected.type === 'song_reaction_error' && rejected.code, 'REACTION_INVALID');
  for (const overrides of [{ entryId: 'wrong' }, { roundId: 'wrong' }]) {
    const stale = await react(listener, guestState, 'wrong-' + Object.keys(overrides)[0], 'love', overrides);
    assert.equal(stale.type === 'song_reaction_error' && stale.code, 'REACTION_STALE_ROUND');
  }

  const guestLove = reactionState(await react(listener, guestState, 'love', 'love', { memberId: host.memberId }));
  assert.deepEqual(guestLove.counts, { love: 1 });
  assert.deepEqual(guestLove.change, { memberId: guest.memberId, displayName: 'Guest', reaction: 'love' });
  const leaderLove = reactionState(await react(leader, first, 'another-love', 'love'));
  assert.deepEqual(leaderLove.counts, { love: 2 });
  listener.send({
    type: 'song_react', commandId: 'love', roundId: guestState.roundId, entryId: guestState.entryId,
    expectedVersion: 0, reaction: 'love',
  });
  await listener.until((event): event is SongReactionEvent =>
    event.type === 'song_reaction_state' && event.commandId === 'love' && event.counts.love === 2 && !event.change);
  const replace = reactionState(await react(listener, guestLove, 'replace', 'fire'));
  assert.deepEqual(replace.counts, { love: 1, fire: 1 });
  listener.send({
    type: 'song_react', commandId: 'love', roundId: guestState.roundId, entryId: guestState.entryId,
    expectedVersion: 0, reaction: 'love',
  });
  await listener.until((event): event is SongReactionEvent =>
    event.type === 'song_reaction_error' && event.commandId === 'love' && event.code === 'REACTION_STALE_VERSION');
  const removed = reactionState(await react(listener, replace, 'remove', null));
  assert.deepEqual(removed.counts, { love: 1 });
  assert.equal(removed.selected, null);
  assert.equal(removed.change?.reaction, null);
  assert.equal(listener.messages.filter(snapshot).at(-1)?.revision, initial.revision);
  assert.equal(listener.messages.filter(snapshot).at(-1)?.playbackRevision, initial.playbackRevision);

  for (let i = 0; i < 15; i++) {
    listener.send({ type: 'song_react', commandId: 'burst-' + i, reaction: 'fire',
      roundId: guestState.roundId, entryId: guestState.entryId, expectedVersion: removed.version });
  }
  listener.send({ type: 'command', commandId: 'enqueue', action: 'enqueue', data: fixtures[1] });
  await listener.until((event): event is SongReactionEvent =>
    event.type === 'song_reaction_error' && event.code === 'REACTION_RATE_LIMITED');
  await listener.until((event): event is Ack => event.type === 'command_ack' && event.commandId === 'enqueue' && event.accepted);
  const queued = await listener.until((event): event is Snapshot => snapshot(event) && event.queue.length === 1);
  assert.equal(queued.playbackRevision, initial.playbackRevision);
  assert.equal(queued.active?.transitionId, initial.active?.transitionId);
  assert.deepEqual(queued.songReactionState?.counts, { love: 1, fire: 1 });
});

test('reaction rounds follow committed playback and reset on repeats and Previous', async (t) => {
  const mf = worker(undefined, true);
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', {
    displayName: 'Host', initialTrack: fixtures[0], initialQueue: [fixtures[0], fixtures[1]],
  })).json() as Session;
  const base = host.snapshot.active!.effectiveAtServerMs;
  await setClock(mf, host, base);
  const guest = await (await post(mf, '/' + host.roomId + '/join', {
    displayName: 'Guest', invite: new URL(host.inviteUrl!).hash.split('invite=')[1],
  })).json() as Session;
  const leader = await reactionPeer(mf, host);
  const listener = await reactionPeer(mf, guest);
  let current = (await leader.until(snapshot));
  const first = current.songReactionState!;
  const guestFirst = (await listener.until(snapshot)).songReactionState!;
  reactionState(await react(leader, first, 'love', 'love'));
  const command = async (action: string, data?: unknown) => {
    leader.send({ type: 'command', action, commandId: action, expectedPlaybackRevision: current.playbackRevision, data });
    const ack = await leader.until((event): event is Ack => event.type === 'command_ack' && event.commandId === action);
    assert.ok(ack.accepted, ack.code);
    current = await leader.until((event): event is Snapshot => snapshot(event) && event.revision === ack.revision);
  };
  for (const [action, data] of [['play', undefined], ['seek', { positionMs: 5000 }], ['pause', undefined]] as const) {
    await command(action, data);
    assert.equal(current.songReactionState?.roundId, first.roundId);
    const pending = current.pending!;
    await setClock(mf, host, pending.effectiveAtServerMs, true);
    current = await leader.until((event): event is Snapshot =>
      snapshot(event) && event.active?.transitionId === pending.transitionId);
    assert.equal(current.songReactionState?.roundId, first.roundId);
    assert.deepEqual(current.songReactionState?.counts, { love: 1 });
  }

  await command('next');
  const repeat = current.songReactionState!;
  assert.equal(current.currentTrack?.videoId, host.snapshot.currentTrack?.videoId);
  assert.notEqual(repeat.entryId, first.entryId);
  assert.notEqual(repeat.roundId, first.roundId);
  assert.deepEqual(repeat.counts, {});
  await listener.until((event): event is Snapshot =>
    snapshot(event) && event.currentTrack?.entryId === first.entryId && event.songReactionState === null);
  const stale = await react(listener, guestFirst, 'during-skip', 'fire');
  assert.equal(stale.type === 'song_reaction_error' && stale.code, 'REACTION_STALE_ROUND');
  await setClock(mf, host, current.active!.effectiveAtServerMs + 900, true);
  current = await leader.until((event): event is Snapshot =>
    snapshot(event) && event.revision > current.revision && event.canGoPrevious === true);
  await listener.until((event): event is Snapshot => snapshot(event) && event.songReactionState?.roundId === repeat.roundId);
  await command('previous');
  const previous = current.songReactionState!;
  assert.equal(previous.entryId, first.entryId);
  assert.notEqual(previous.roundId, first.roundId);
  assert.deepEqual(previous.counts, {});
  const past = await react(leader, first, 'old-round', 'love');
  assert.equal(past.type === 'song_reaction_error' && past.code, 'REACTION_STALE_ROUND');
  reactionState(await react(leader, previous, 'new-round', 'chill'));

  const pendingAdvanceAt = current.active!.effectiveAtServerMs + current.active!.durationMs;
  // Renew both memberships while the deterministic clock approaches the natural advance.
  for (let now = current.active!.effectiveAtServerMs + 40_000; now < pendingAdvanceAt; now += 40_000) {
    await setClock(mf, host, now);
    await heartbeat(leader, now);
    await heartbeat(listener, now);
  }
  await setClock(mf, host, pendingAdvanceAt, true);
  const advanced = await leader.until((event): event is Snapshot =>
    snapshot(event) && event.currentTrack?.entryId === repeat.entryId && event.songReactionState?.roundId !== repeat.roundId);
  assert.deepEqual(advanced.songReactionState?.counts, {});
});

test('reconnects and runtime eviction keep selections until departure, handoff, or termination', async (t) => {
  const directory = await mkdtemp(join(tmpdir(), 'musii-reactions-'));
  let mf = worker(directory, true);
  t.after(async () => { await mf.dispose(); await rm(directory, { recursive: true, force: true }); });
  const host = await (await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0] })).json() as Session;
  const base = host.snapshot.active!.effectiveAtServerMs;
  await setClock(mf, host, base);
  const path = '/' + host.roomId;
  const joinGuest = async (link: string, displayName: string) =>
    (await post(mf, path + '/join', {
      displayName, invite: new URL(link).hash.split('invite=')[1],
    })).json() as Promise<Session>;
  const guest = await joinGuest(host.inviteUrl!, 'Guest');
  const { inviteUrl } = await (await post(mf, path + '/invite', undefined, guest)).json() as { inviteUrl: string };
  const observer = await joinGuest(inviteUrl, 'Observer');
  let leader = await reactionPeer(mf, host);
  let listener = await reactionPeer(mf, guest);
  const observerPeer = await reactionPeer(mf, observer);
  const guestState = (await listener.until(snapshot)).songReactionState!;
  const hostState = (await leader.until(snapshot)).songReactionState!;
  reactionState(await react(leader, hostState, 'host-love', 'love'));
  reactionState(await react(listener, guestState, 'guest-fire', 'fire'));
  reactionState(await react(observerPeer, (await observerPeer.until(snapshot)).songReactionState!, 'observer-love', 'love'));

  const connected = await leader.until((event): event is Snapshot => snapshot(event) &&
    event.members.some((member) => member.memberId === guest.memberId && member.connected));
  listener.socket.close();
  const offline = await leader.until((event): event is Snapshot => snapshot(event) && event.revision > connected.revision &&
    event.members.some((member) => member.memberId === guest.memberId && !member.connected));
  assert.deepEqual(offline.songReactionState?.counts, { love: 2, fire: 1 });
  listener = await reactionPeer(mf, guest);
  assert.equal((await listener.until(snapshot)).songReactionState?.selected, 'fire');

  await mf.dispose();
  mf = worker(directory, true);
  await setClock(mf, host, base + 1000);
  leader = await reactionPeer(mf, host);
  listener = await reactionPeer(mf, guest);
  const restored = (await listener.until(snapshot)).songReactionState!;
  assert.equal(restored.roundId, guestState.roundId);
  assert.equal(restored.selected, 'fire');
  assert.deepEqual(restored.counts, { love: 2, fire: 1 });
  const replay = reactionState(await react(listener, guestState, 'guest-fire', 'fire'));
  assert.equal(replay.change, undefined);
  assert.equal(replay.version, restored.version);

  assert.equal((await post(mf, path + '/remove', { memberId: observer.memberId }, host)).status, 200);
  await listener.until((event): event is Snapshot => snapshot(event) && event.members.length === 2 &&
    event.songReactionState?.counts.love === 1);
  assert.equal((await post(mf, path + '/socket-ticket', { songReactions: true }, observer)).status, 401);
  leader.send({ type: 'command', commandId: 'handoff', action: 'setSleepTimer',
    data: { minutes: 5, finishCurrentSong: false, successorId: guest.memberId } });
  await leader.until((event): event is Ack => event.type === 'command_ack' && event.commandId === 'handoff' && event.accepted);
  for (let now = base + 41_000; now < base + 301_000; now += 40_000) {
    await setClock(mf, host, now);
    await heartbeat(leader, now);
    await heartbeat(listener, now);
  }
  await setClock(mf, host, base + 301_000, true);
  const handoff = await listener.until((event): event is Snapshot =>
    snapshot(event) && event.members[0].memberId === guest.memberId && event.members[0].role === 'host');
  assert.deepEqual(handoff.songReactionState, { ...restored, counts: { fire: 1 } });
  assert.equal((await post(mf, path + '/leave', undefined, guest)).status, 200);
  await listener.until((event): event is Extract<ServerMessage, { type: 'room_ended' }> => event.type === 'room_ended');
  assert.equal((await setClock(mf, host, base + 301_000)).songReactions, undefined);
});
