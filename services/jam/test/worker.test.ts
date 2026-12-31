import assert from 'node:assert/strict';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import test from 'node:test';
import { deflateSync, inflateSync } from 'node:zlib';
import { randomBytes } from 'node:crypto';
import { build } from 'esbuild';
import { convertV4MiniflareOptions, Miniflare } from 'miniflare';
import {
  type ProfileRoster, type PublicProfile, type Ack, type ChatEvent, type ChatMessage, type ServerMessage, type Snapshot, type Session, type SongReactionEvent, type SongReactionState,
  chatCleanupDelayMs, chatRateWindowMs, chatRetentionMs, chatRoomLimit, maxMessageBytes, protocol,
} from '../src/protocol';
import { fixtures } from '../web/fixtures';

const bundles = await Promise.all(['src/worker.ts', 'test/clock-worker.ts'].map(async (entry) =>
  (await build({
    entryPoints: [entry], bundle: true, format: 'esm', write: false, external: ['cloudflare:workers', '*.wasm'],
  })).outputFiles[0].text,
));
const photon = await readFile(new URL(import.meta.resolve('@cf-wasm/photon/photon.wasm')));
const testOrigin = 'http://musii.test';

function worker(persist?: string, clocked = false, profiles = false, media?: Record<string, string>) {
  return new Miniflare(convertV4MiniflareOptions({
    name: 'musii-test', compatibilityDate: '2026-06-30',
    modules: [
      { type: 'ESModule', path: 'worker.mjs', contents: bundles[clocked ? 1 : 0] },
      { type: 'CompiledWasm', path: 'lib/photon_rs_bg.wasm', contents: photon },
    ],
    durableObjects: {
      ROOMS: { className: 'JamRoom', useSQLite: true },
      ...(profiles ? { PROFILE_COMPUTE: { className: 'ProfileCompute', useSQLite: true } } : {}),
    },
    resourcePersistencePath: persist,
    bindings: { ...(profiles && { MUSII_PROFILES: 'enabled' }), ...(media && { JAM_CHAT_IMAGES: 'enabled', ...media }) },
    r2Buckets: [...(profiles ? ['PROFILE_AVATARS'] : []), ...(media ? ['JAM_MEDIA_BUCKET'] : [])],
    ...(profiles ? { unsafeTriggerHandlers: true, d1Databases: ['ACCOUNT_DB'] } : {}),
    ratelimits: {
      CREATE_LIMIT: { namespace_id: '1', simple: { limit: 5, period: 60 } },
      JOIN_LIMIT: { namespace_id: '2', simple: { limit: 15, period: 60 } },
      ...(profiles ? {
        PROFILE_LIMIT: { namespace_id: '3', simple: { limit: 180, period: 60 } },
        PROFILE_AUTH_LIMIT: { namespace_id: '4', simple: { limit: 8, period: 60 } },
      } : {}),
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
                      songReactions = false, chatTyping = false): Promise<string> {
  const response = await post(mf, '/' + session.roomId + '/socket-ticket',
    songTurn || sleepTimer || largeQueue || songReactions || chatTyping ? { songTurn, sleepTimer, largeQueue, songReactions, chatTyping } : undefined, session);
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
  await syncChat(listener, undefined, 0);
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
  assert.deepEqual(listener.messages.filter((event) => event.type === 'chat_activity').map(({ activity }) => activity.text), [
    'Guest set a sleep timer', 'Guest canceled their sleep timer', 'Guest set a sleep timer',
    'Host set a sleep timer · Guest will take over when the timer ends',
    'Host left when their sleep timer ended · Guest is now host',
    `Now playing “${fixtures[1].title}” · ${fixtures[1].artist}`,
  ]);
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

  assert.equal(playing.enqueueNext, true);
  const next = { type: 'command', commandId: 'queue-next', action: 'enqueueNext', data: { tracks } };
  listener.send(next);
  assert.equal((await ack(listener, next.commandId)).code, 'HOST_ONLY');
  leader.send(next);
  const nextAck = await ack(leader, next.commandId);
  assert.equal(nextAck.addedTracks, tracks.length);
  const afterNext = await leader.until((event): event is Snapshot => snapshot(event) && event.revision === nextAck.revision);
  assert.deepEqual(afterNext.active, playing.active);
  assert.deepEqual(afterNext.queue.slice(tracks.length), playing.queue);
  assert.deepEqual(afterNext.queue.slice(0, tracks.length).map(({ videoId }) => videoId), tracks.map(({ videoId }) => videoId));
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

test('a permanent invite survives joins, a full room and temporary expiry until reset or room end', async (t) => {
  const mf = worker(undefined, true);
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', {
    displayName: 'Host', initialTrack: { ...fixtures[0], durationMs: 3_600_000 }, initialPlaying: true,
  })).json() as Session;
  const now = host.snapshot.active!.effectiveAtServerMs;
  const room = '/' + host.roomId;
  const read = async (sender: Session, reset = false) => {
    const response = await post(mf, room + (reset ? '/reset-permanent-invite' : '/permanent-invite'), undefined, sender);
    assert.equal(response.status, 200);
    return await response.json() as { inviteUrl: string; permanentInviteVersion: number };
  };
  const join = (link: string, displayName: string) => post(mf, room + '/join', {
    displayName, invite: new URLSearchParams(new URL(link).hash.slice(1)).get('invite'),
  });
  assert.equal(host.snapshot.permanentInviteVersion, 0);
  assert.equal((await post(mf, room + '/permanent-invite')).status, 401);
  const leader = await attach(mf, host);
  const [first, concurrent] = await Promise.all([read(host), read(host)]);
  assert.deepEqual(concurrent, first);
  assert.equal(first.permanentInviteVersion, 1);
  const advertised = await leader.until((msg): msg is Snapshot => snapshot(msg) && msg.permanentInviteVersion === 1);
  assert.ok(!JSON.stringify(advertised).includes(new URL(first.inviteUrl).hash.split('invite=')[1]));
  const guestResponse = await join(first.inviteUrl, 'Guest');
  assert.equal(guestResponse.status, 200);
  const guest = await guestResponse.json() as Session;
  assert.deepEqual(await read(guest), first);
  assert.equal((await post(mf, room + '/reset-permanent-invite', undefined, guest)).status, 403);
  for (const name of ['Third', 'Fourth', 'Fifth']) assert.equal((await join(first.inviteUrl, name)).status, 200);
  assert.equal((await join(first.inviteUrl, 'Overflow')).status, 409);
  assert.deepEqual(await read(guest), first);
  assert.equal((await post(mf, room + '/leave', undefined, guest)).status, 200);
  assert.equal((await join(first.inviteUrl, 'Guest')).status, 200);

  // Keep the host online while the temporary invite and disconnected guests expire.
  for (let elapsed = 50_000; elapsed <= 1_850_000; elapsed += 50_000) {
    await setClock(mf, host, now + elapsed);
    await heartbeat(leader, now + elapsed);
  }
  assert.equal((await join(host.inviteUrl!, 'Expired temporary')).status, 410);
  assert.deepEqual(await read(host), first);
  const returning = await join(first.inviteUrl, 'Returning guest');
  assert.equal(returning.status, 200);
  const participant = await returning.json() as Session;
  const peer = await attach(mf, participant);
  const temporary = await (await post(mf, room + '/invite', undefined, host)).json() as { inviteUrl: string };
  const replacement = await read(host, true);
  assert.notEqual(replacement.inviteUrl, first.inviteUrl);
  assert.equal(replacement.permanentInviteVersion, 2);
  await peer.until((msg): msg is Snapshot => snapshot(msg) && msg.permanentInviteVersion === 2);
  assert.equal((await join(first.inviteUrl, 'Old link')).status, 410);
  assert.deepEqual(await read(participant), replacement);
  assert.equal((await join(temporary.inviteUrl, 'Temporary link')).status, 200);
  assert.equal((await post(mf, room + '/remove', { memberId: participant.memberId }, host)).status, 200);
  assert.equal((await join(replacement.inviteUrl, 'New link')).status, 200);
  assert.equal((await post(mf, room + '/leave', undefined, host)).status, 200);
  const expired = await join(replacement.inviteUrl, 'Ended room');
  assert.equal(expired.status, 410);
  assert.equal((await expired.json() as { code: string }).code, 'ROOM_ENDED');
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

async function syncChat(peer: Peer, after?: number, activityAfter?: number) {
  peer.send({ type: 'chat_sync', after, activityAfter });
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

async function setClock(mf: Miniflare, session: Session, now: number, alarm = false, failDelete = false) {
  const ns = await mf.getDurableObjectNamespace('ROOMS');
  const stub = ns.get(ns.idFromName(session.roomId));
  const response = await stub.fetch('http://internal/test-clock?now=' + now + (alarm ? '&alarm=1' : '') + (failDelete ? '&failDelete=1' : ''));
  assert.equal(response.status, 200);
  return await response.json() as {
    alarm: number | null; metadata?: { sequence: number; cleanupAt: number | null }; rows: number | null;
    activityRows: number | null; songReactions?: unknown;
  };
}

async function heartbeat(peer: Peer, now: number) {
  const probeId = 'ping-' + now;
  peer.send({ type: 'clock_ping', probeId });
  await peer.until((event): event is Extract<ServerMessage, { type: 'clock_pong' }> =>
    event.type === 'clock_pong' && event.probeId === probeId);
}

const say = (peer: Peer, clientId: string, body: string) => peer.send({ type: 'chat_send', clientId, body });

test('room activity follows confirmed changes and replays between chat messages in commit order', async (t) => {
  const mf = worker(undefined, true);
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Alex' })).json() as Session;
  const base = Date.now() + 1000;
  await setClock(mf, host, base);
  const leader = await attach(mf, host, await ticket(mf, host, true, true, true));
  assert.equal((await leader.until(snapshot)).chatActivity, true);
  assert.equal((await syncChat(leader, undefined, 0)).activityHighWater, 0);
  say(leader, 'before', 'Welcome');
  await chatAck(leader, 'before', 1);

  const guest = await (await post(mf, '/' + host.roomId + '/join', {
    displayName: 'Maya', invite: new URLSearchParams(new URL(host.inviteUrl!).hash.slice(1)).get('invite'),
  })).json() as Session;
  const legacy = await attach(mf, guest, await ticket(mf, guest, true, true));
  assert.equal((await syncChat(legacy)).activityHighWater, undefined);
  await post(mf, '/' + host.roomId + '/settings', { guestControls: true }, host);
  await post(mf, '/' + host.roomId + '/settings', { guestControls: true }, host);

  const command = async (peer: Peer, commandId: string, action: string, data?: unknown, expectedPlaybackRevision?: number) => {
    peer.send({ type: 'command', commandId, action, data, expectedPlaybackRevision });
    return peer.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === commandId);
  };
  const controls = await leader.until((msg): msg is Snapshot => snapshot(msg) && msg.guestControls === true);
  assert.equal((await command(leader, 'turn', 'giveTurn', {
    assignmentId: null, expectedTurnRevision: controls.songTurnRevision, targetId: guest.memberId,
  })).accepted, true);
  const assigned = await legacy.until((msg): msg is Snapshot => snapshot(msg) && msg.songTurn?.memberId === guest.memberId);
  assert.equal((await command(legacy, 'pick', 'pickTurn', {
    assignmentId: assigned.songTurn!.assignmentId, track: fixtures[0],
  })).accepted, true);
  assert.equal((await command(leader, 'start-batch', 'enqueueCollection', {
    collectionId: host.roomId, tracks: [fixtures[1]], reportsCompletion: true,
  })).addedTracks, 1);
  const batch = { collectionId: host.roomId, tracks: [fixtures[2]] };
  assert.equal((await command(leader, 'more-batch', 'appendCollection', batch)).addedTracks, 1);
  leader.send({ type: 'command', commandId: 'more-batch', action: 'appendCollection', data: batch });
  await command(leader, 'finish', 'finishCollection', { collectionId: host.roomId });
  say(legacy, 'between', 'Good picks');
  await chatAck(legacy, 'between', 2);
  const first = await command(leader, 'skip-first', 'next', undefined, controls.playbackRevision);
  assert.equal(first.accepted, true);
  assert.equal((await command(leader, 'skip-final', 'next', undefined, first.playbackRevision)).accepted, true);
  await setClock(mf, host, base + 1000, true);
  const playing = await leader.until((msg): msg is Snapshot => snapshot(msg) && msg.currentTrack?.videoId === fixtures[1].videoId);
  assert.equal((await command(legacy, 'sleep', 'setSleepTimer', { entryId: playing.currentTrack!.entryId })).accepted, true);
  assert.equal((await command(legacy, 'cancel-sleep', 'cancelSleepTimer')).accepted, true);
  assert.equal((await command(leader, 'clear', 'clearUpNext')).accepted, true);

  const replacement = await attach(mf, guest, await ticket(mf, guest, true, true));
  assert.equal(await (await post(mf, '/' + guest.roomId + '/leave', undefined, guest)).status, 200);
  await heartbeat(leader, base + 1000);
  const activities = leader.messages.filter((event) => event.type === 'chat_activity').map((event) => event.activity);
  assert.deepEqual(activities.map(({ text }) => text), [
    'Maya joined the Jam', 'Alex enabled guest playback controls', 'Alex gave Maya the Song Turn',
    `Maya picked “${fixtures[0].title}” to play next`, 'Alex added 2 songs to Up Next',
    `Alex skipped to “${fixtures[1].title}” · ${fixtures[1].artist}`, 'Maya set a sleep timer',
    'Maya canceled their sleep timer', 'Alex cleared 1 song from Up Next', 'Maya left the Jam',
  ]);
  assert.deepEqual(legacy.messages.filter((event) => event.type === 'chat_activity'), []);
  assert.deepEqual(replacement.messages.filter((event) => event.type === 'chat_activity'), []);

  const returning = await attach(mf, host);
  const catchUp = await syncChat(returning, 1, 4);
  assert.equal(catchUp.highWater, 2);
  assert.equal(catchUp.activityHighWater, 10);
  assert.deepEqual(returning.messages.flatMap((event) => {
    if (event.type !== 'chat_replay') return [];
    if ('activities' in event) return event.activities.map((activity) => activity.text);
    if ('messages' in event) return event.messages.map((message) => message.body);
    return [];
  }), [activities[4].text, 'Good picks', ...activities.slice(5).map((activity) => activity.text)]);
  returning.send({ type: 'chat_send', clientId: 'bad-activity-reply', body: 'Reply', replyTo: 10 });
  await chatError(returning, 'bad-activity-reply', 'CHAT_QUOTE_UNAVAILABLE');
});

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

test('typing is live, capability-gated, and attributed to the authenticated room seat', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const other = await (await post(mf, '', { displayName: 'Other' })).json() as Session;
  const room = '/' + host.roomId;
  const join = async (name: string, link: string) => (await post(mf, room + '/join', {
    displayName: name, invite: new URLSearchParams(new URL(link).hash.slice(1)).get('invite'),
  })).json() as Promise<Session>;
  const guest = await join('Guest', host.inviteUrl!);
  const { inviteUrl } = await (await post(mf, room + '/invite', undefined, host)).json() as { inviteUrl: string };
  const legacy = await join('Legacy', inviteUrl);
  const typingPeer = async (session: Session) => attach(mf, session, await ticket(mf, session, false, false, false, false, true));
  const [leader, typer, oldClient, isolated] = await Promise.all([
    typingPeer(host), typingPeer(guest), attach(mf, legacy), typingPeer(other),
  ]);
  assert.equal((await leader.until(snapshot)).chatTyping, true);
  assert.equal((await oldClient.until(snapshot)).chatTyping, undefined);
  await Promise.all([syncChat(leader), syncChat(oldClient), syncChat(isolated)]);
  const typing = (event: ServerMessage): event is Extract<ChatEvent, { type: 'chat_typing' }> => event.type === 'chat_typing';
  typer.send({ type: 'chat_typing', active: true });
  await heartbeat(typer, 1);
  await heartbeat(leader, 1);
  assert.deepEqual(leader.messages.filter(typing), []);
  await syncChat(typer);
  oldClient.send({ type: 'chat_typing', active: true });
  await heartbeat(oldClient, 1);
  typer.send({ type: 'chat_typing', active: true, memberId: host.memberId, body: 'private draft' });
  assert.deepEqual(await leader.until(typing), { type: 'chat_typing', memberId: guest.memberId, active: true });
  for (let i = 0; i < 12; i++) typer.send({ type: 'chat_typing', active: true });
  say(typer, 'normal-message', 'Sent normally');
  await chatAck(typer, 'normal-message', 1);
  await heartbeat(leader, 2);
  assert.equal(leader.messages.filter(typing).length, 8);
  await Promise.all([heartbeat(oldClient, 2), heartbeat(isolated, 2)]);
  for (const peer of [typer, oldClient, isolated]) assert.deepEqual(peer.messages.filter(typing), []);

  const replacement = await typingPeer(guest);
  await leader.until((event): event is Extract<ChatEvent, { type: 'chat_typing' }> =>
    typing(event) && event.memberId === guest.memberId && !event.active);
  await syncChat(replacement);
  assert.deepEqual(replacement.messages.filter(typing), []);
  assert.deepEqual(replayed(replacement).map((message) => message.body), ['Sent normally']);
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
  assert.equal((await post(mf, '/' + host.roomId + '/settings', { guestControls: true }, host)).status, 200);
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
  const restored = await syncChat(peer, 0, 0);
  assert.equal(restored.highWater, 5);
  assert.equal(restored.activityHighWater, 1);
  assert.ok(peer.messages.some((event) => event.type === 'chat_replay' && 'activities' in event &&
    event.activities[0].text === 'Host enabled guest playback controls'));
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
  const expired = await syncChat(peer, 2, 0);
  assert.equal(expired.expiredGap, true);
  assert.equal(expired.activityHighWater, 1);
  assert.ok(!peer.messages.some((event) => event.type === 'chat_replay' && 'activities' in event));
  assert.equal(replayed(peer).length, 295);
  assert.equal(replayed(peer)[0].sequence, 6);
  assert.equal((await setClock(mf, host, expiry)).rows, 300);
  assert.equal((await setClock(mf, host, expiry)).activityRows, 1);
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
  assert.equal(cleaned.activityRows, 0);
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
  assert.equal(ended.activityRows, null);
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
  await syncChat(hostPeer, undefined, 0);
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
  const departure = await hostPeer.until((event): event is Extract<ChatEvent, { type: 'chat_activity' }> =>
    event.type === 'chat_activity' && event.activity.text === 'Guest left the Jam');
  assert.equal(departure.activity.sequence, 2);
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

test('room playback modes negotiate through snapshots and respect guest controls', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', {
    displayName: 'Host', initialTrack: fixtures[0], initialQueue: [fixtures[1], fixtures[2]],
  })).json() as Session;
  const path = '/' + host.roomId;
  const guest = await (await post(mf, path + '/join', {
    displayName: 'Guest', invite: new URL(host.inviteUrl!).hash.split('invite=')[1],
  })).json() as Session;
  const leader = await attach(mf, host);
  const listener = await attach(mf, guest);
  const initial = await listener.until(snapshot);
  const request = { type: 'command', expectedPlaybackRevision: initial.playbackRevision };
  const ack = (commandId: string) => (event: ServerMessage): event is Ack =>
    event.type === 'command_ack' && event.commandId === commandId;
  assert.equal(initial.shuffle, false);
  assert.equal(initial.repeatMode, 'off');
  listener.send({ ...request, commandId: 'denied', action: 'setShuffle', data: { enabled: true } });
  assert.equal((await listener.until(ack('denied'))).code, 'HOST_ONLY');
  leader.send({ ...request, commandId: 'shuffle', action: 'setShuffle', data: { enabled: true } });
  assert.ok((await leader.until(ack('shuffle'))).accepted);
  const shuffled = await listener.until((event): event is Snapshot => snapshot(event) && event.shuffle === true);
  assert.deepEqual(shuffled.queue.map((entry) => entry.entryId), initial.queue.map((entry) => entry.entryId).reverse());

  assert.equal((await post(mf, path + '/settings', { guestControls: true }, host)).status, 200);
  const shared = await listener.until((event): event is Snapshot => snapshot(event) && event.guestControls === true);
  const repeat = { ...request, action: 'setRepeat', expectedPlaybackRevision: shared.playbackRevision };
  listener.send({ ...repeat, commandId: 'bad-mode', data: { mode: 'loop' } });
  assert.equal((await listener.until(ack('bad-mode'))).code, 'INVALID_COMMAND');
  listener.send({ ...repeat, commandId: 'repeat', data: { mode: 'all' } });
  assert.ok((await listener.until(ack('repeat'))).accepted);
  await leader.until((event): event is Snapshot => snapshot(event) && event.repeatMode === 'all');
  const reconnected = await attach(mf, guest);
  const restored = await reconnected.until(snapshot);
  assert.equal(restored.shuffle, true);
  assert.equal(restored.repeatMode, 'all');
  assert.deepEqual(restored.queue, shuffled.queue);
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

const accountOrigin = 'https://musii.test';
type AccountResponse = { profile: PublicProfile & { hasPassword: boolean }; token: string };
let ipSuffix = 0;
async function installProfileSchema(mf: Miniflare) {
  const database = await mf.getD1Database('ACCOUNT_DB');
  const schema = await readFile('migrations/0001_profiles.sql', 'utf8');
  await database.batch(schema.split(/;\s*(?=CREATE |$)/).filter(Boolean).map((statement) => database.prepare(statement)));
  return database;
}

async function profileWorker() {
  const mf = worker(undefined, false, true);
  return { mf, database: await installProfileSchema(mf) };
}

function account(mf: Miniflare, path: string, data?: object | Uint8Array, token?: string, headers: Record<string, string> = {}) {
  const bytes = data instanceof Uint8Array;
  return mf.dispatchFetch(accountOrigin + '/api/v1/profiles/' + path, {
    method: data ? 'POST' : 'GET',
    headers: {
      'CF-Connecting-IP': '198.51.100.' + (++ipSuffix % 200 + 1),
      ...(token ? { Authorization: 'Bearer ' + token } : {}),
      ...(data ? { 'Content-Type': bytes ? 'image/png' : 'application/json' } : {}),
      ...headers,
    },
    body: bytes ? Buffer.from(data) : data ? JSON.stringify(data) : undefined,
  });
}

async function newProfile(mf: Miniflare, name: string) {
  const room = await (await post(mf, '', { displayName: name })).json() as Session;
  const intent = randomBytes(32).toString('base64url');
  const admission = { roomId: room.roomId, credential: room.credential };
  const response = await account(mf, 'provision', { intent, ...admission });
  assert.equal(response.status, 201, await response.clone().text());
  return { room, intent, admission, ...await response.json() as AccountResponse };
}

test('admission proof gates idempotent provisioning and recovery across a lost response', async (t) => {
  const { mf, database } = await profileWorker();
  t.after(() => mf.dispose());
  const caps = await account(mf, 'capabilities');
  assert.deepEqual(await caps.json(), { musiiProfiles: true });
  const nonexistent = { roomId: randomBytes(16).toString('base64url'), credential: randomBytes(32).toString('base64url') };
  const denied = await account(mf, 'provision', { intent: randomBytes(32).toString('base64url'), ...nonexistent });
  assert.equal(denied.status, 410);
  const room = await (await post(mf, '', { displayName: '  سُدِيب 👋  ' })).json() as Session;
  const badInvite = await post(mf, '/' + room.roomId + '/join', { displayName: 'Guest', invite: nonexistent.credential });
  assert.equal(badInvite.status, 410);
  assert.equal(await database.prepare('SELECT COUNT(*) FROM users').first('COUNT(*)'), 0);
  const attempt = { intent: randomBytes(32).toString('base64url'), roomId: room.roomId, credential: room.credential };
  const responses = await Promise.all([account(mf, 'provision', attempt), account(mf, 'provision', attempt)]);
  for (const response of responses) assert.equal(response.status, 201, await response.clone().text());
  const [created, retry] = await Promise.all(responses.map((response) => response.json() as Promise<AccountResponse>));
  assert.equal(retry.token, created.token);
  assert.equal(retry.profile.userId, created.profile.userId);
  assert.equal(created.profile.displayName, 'سُدِيب 👋');
  assert.match(created.profile.username, /^listener_[a-z0-9_]+$/);
  assert.equal(await database.prepare('SELECT COUNT(*) FROM users').first('COUNT(*)'), 1);
  assert.equal((await account(mf, 'provision', { ...attempt, intent: randomBytes(32).toString('base64url') })).status, 409);
  await post(mf, '/' + room.roomId + '/leave', undefined, room);
  const recovered = await account(mf, 'provision', attempt);
  assert.equal((await recovered.json() as AccountResponse).token, created.token);
  const signedOut = await account(mf, 'sign-out', {}, created.token);
  assert.equal(signedOut.status, 200);
  assert.equal((await account(mf, 'provision', attempt)).status, 409);
});

test('password lifecycle, session rotation policy, generic login errors and deletion receipts', async (t) => {
  const { mf, database } = await profileWorker();
  t.after(() => mf.dispose());
  const owner = await newProfile(mf, 'Password owner');
  const password = 'Museums and moonlight 𝄞';
  const second = 'Another long passphrase ⚓';
  assert.equal((await account(mf, 'password', { password }, owner.token)).status, 200);
  const stored = await database.prepare('SELECT verifier FROM passwords').first<string>('verifier');
  assert.match(stored!, /^argon2id-v1-m19456-t2-p1:/);
  assert.ok(!stored!.includes(password));
  const login = await account(mf, 'sign-in', { username: '@' + owner.profile.username.toUpperCase(), password });
  assert.equal(login.status, 200, await login.clone().text());
  const device = await login.json() as AccountResponse;
  assert.notEqual(device.token, owner.token);
  assert.equal(device.profile.userId, owner.profile.userId);
  const wrong = await account(mf, 'sign-in', { username: owner.profile.username, password: second });
  const unknown = await account(mf, 'sign-in', { username: 'unknownaccount', password: second });
  assert.equal(wrong.status, 401);
  assert.deepEqual(await wrong.json(), await unknown.json());
  assert.equal((await account(mf, 'password', { password: second, currentPassword: second }, owner.token)).status, 403);
  assert.equal((await account(mf, 'password', { password: second, currentPassword: password }, owner.token)).status, 200);
  assert.equal((await account(mf, 'me', undefined, device.token)).status, 401);
  assert.equal((await account(mf, 'renew', {}, owner.token)).status, 200);
  const fresh = await account(mf, 'sign-in', { username: owner.profile.username, password: second });
  const { token } = await fresh.json() as AccountResponse;
  assert.equal((await account(mf, 'delete', { username: owner.profile.username, currentPassword: password }, owner.token)).status, 403);
  assert.equal((await account(mf, 'delete', { username: owner.profile.username, currentPassword: second }, owner.token)).status, 200);
  assert.equal((await account(mf, 'delete', { username: owner.profile.username, currentPassword: second }, owner.token)).status, 200);
  assert.equal((await account(mf, 'me', undefined, token)).status, 401);
  assert.equal((await account(mf, 'sign-in', { username: owner.profile.username, password: second })).status, 401);
  assert.equal(await database.prepare('SELECT COUNT(*) AS total FROM passwords').first('total'), 0);
  assert.equal(await database.prepare('SELECT display_name FROM users WHERE id = ?').bind(owner.profile.userId).first('display_name'), null);
});

test('concurrent username claims, reserved names, expiry, and authenticated edits', async (t) => {
  const { mf, database } = await profileWorker();
  t.after(() => mf.dispose());
  const a = await newProfile(mf, 'Listener');
  const b = await newProfile(mf, 'Listener');
  assert.notEqual(a.profile.userId, b.profile.userId);
  assert.notEqual(a.profile.username, b.profile.username);
  assert.equal((await account(mf, 'display-name', { displayName: 'Someone' })).status, 401);
  assert.equal((await account(mf, 'display-name', { displayName: 'hidden\u202e' }, a.token)).status, 400);
  assert.equal((await account(mf, 'username', { username: 'Admin' }, b.token)).status, 400);
  const claims = await Promise.all([a, b].map(({ token }) => account(mf, 'username', { username: ' New_Identity ' }, token)));
  assert.deepEqual(claims.map(({ status }) => status).sort(), [200, 409]);
  const winner = claims.findIndex(({ status }) => status === 200) ? b : a;
  assert.equal((await account(mf, 'username', { username: 'another_change' }, winner.token)).status, 429);
  await database.prepare('UPDATE sessions SET expires_at = 0 WHERE user_id = ?').bind(a.profile.userId).run();
  assert.equal((await account(mf, 'renew', {}, a.token)).status, 401);
  assert.equal((await account(mf, 'me', undefined, b.token)).status, 200);
});

test('browser session is HttpOnly and cookie-authenticated mutations require same-origin requests', async (t) => {
  const { mf } = await profileWorker();
  t.after(() => mf.dispose());
  const client = { Origin: accountOrigin, 'X-Musii-Profile': '1' };
  const room = await (await post(mf, '', { displayName: 'Browser' })).json() as Session;
  const prepared = await account(mf, 'prepare', {}, undefined, client);
  const intent = prepared.headers.get('Set-Cookie')!;
  assert.match(intent, /^__Host-musii_intent=[\w-]{43};/);
  assert.match(intent, /Path=\/; HttpOnly; SameSite=Strict; Secure/);
  const browser = await account(mf, 'provision', room, undefined, { ...client, Cookie: intent.split(';')[0] });
  assert.equal(browser.status, 201, await browser.clone().text());
  const result = await browser.json() as Record<string, unknown>;
  assert.ok(result.profile);
  assert.ok(!('token' in result));
  const session = browser.headers.getSetCookie().find((value) => value.startsWith('__Host-musii_session'))!;
  const Cookie = session.split(';')[0];
  assert.equal((await account(mf, 'display-name', { displayName: 'Untrusted' }, undefined,
    { ...client, Origin: 'https://other.test', Cookie })).status, 403);
  assert.equal((await account(mf, 'display-name', { displayName: 'No origin' }, undefined,
    { 'X-Musii-Profile': '1', Cookie })).status, 403);
  assert.equal((await account(mf, 'display-name', { displayName: 'Browser profile' }, undefined,
    { ...client, Cookie })).status, 200);
});

function pngChunk(kind: string, data: Buffer) {
  const type = Buffer.from(kind);
  const content = Buffer.concat([type, data]);
  let crc = 0xffffffff;
  for (const byte of content) {
    crc ^= byte;
    for (let i = 0; i < 8; i++) crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
  }
  const size = Buffer.alloc(4);
  size.writeUInt32BE(data.length);
  const checksum = Buffer.alloc(4);
  checksum.writeUInt32BE((crc ^ 0xffffffff) >>> 0);
  return Buffer.concat([size, content, checksum]);
}

function avatarPng(width = 256, rows = Buffer.alloc(256 * 769)) {
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width);
  header.writeUInt32BE(256, 4);
  header[8] = 8;
  header[9] = 2;
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    pngChunk('IHDR', header),
    pngChunk('tEXt', Buffer.from('Private\0Sensitive metadata')),
    pngChunk('IDAT', deflateSync(rows)),
    pngChunk('IEND', Buffer.alloc(0)),
  ]);
}

test('private sanitized avatar access, versioned replacement, and recoverable cleanup', async (t) => {
  const { mf, database } = await profileWorker();
  t.after(() => mf.dispose());
  const owner = await newProfile(mf, 'Avatar owner');
  const other = await newProfile(mf, 'Another listener');
  const { token, profile, admission } = owner;
  assert.equal((await account(mf, 'avatar', avatarPng(4096), token)).status, 422);
  const malformed = avatarPng();
  malformed[malformed.length - 1] ^= 1;
  assert.equal((await account(mf, 'avatar', malformed, token)).status, 422);
  assert.equal((await account(mf, 'avatar', avatarPng(256, Buffer.alloc(900_000)), token)).status, 422);
  assert.equal((await account(mf, 'avatar', Buffer.alloc(290_000), token)).status, 413);
  const image = avatarPng();
  const upload = await account(mf, 'avatar', image, token);
  assert.equal(upload.status, 200, await upload.clone().text());
  const first = (await upload.json() as AccountResponse).profile;
  const path = `avatars/${profile.userId}/${first.avatarRevision}`;
  assert.equal((await account(mf, path)).status, 401);
  assert.equal((await account(mf, path, undefined, other.token)).status, 404);
  assert.equal((await account(mf, path, undefined, admission.credential, { 'X-Musii-Room': admission.roomId })).status, 404);
  assert.equal((await account(mf, 'link', admission, token)).status, 200);
  const allowed = await account(mf, path, undefined, admission.credential, { 'X-Musii-Room': admission.roomId });
  assert.equal(allowed.status, 200);
  const sanitized = Buffer.from(await allowed.arrayBuffer());
  assert.ok(!sanitized.includes('Sensitive metadata'));
  assert.equal(inflateSync(sanitized.subarray(41, sanitized.length - 16)).length, 256 * 769);
  const next = await account(mf, 'avatar', image, token);
  const nextProfile = (await next.json() as AccountResponse).profile;
  assert.equal(nextProfile.avatarRevision, first.avatarRevision + 1);
  assert.equal((await account(mf, path, undefined, token)).status, 404);
  const bucket = await mf.getR2Bucket('PROFILE_AVATARS');
  const prefix = 'musii/profiles/avatars/';
  assert.equal((await bucket.list({ prefix })).objects.length, 2);
  assert.equal((await account(mf, 'remove-avatar', {}, token)).status, 200);
  assert.equal((await account(mf, `avatars/${profile.userId}/${nextProfile.avatarRevision}`, undefined, token)).status, 404);
  assert.equal(await database.prepare("SELECT COUNT(*) AS total FROM avatar_cleanup").first('total'), 2);
  await database.prepare('UPDATE avatar_cleanup SET due_at = 0').run();
  const scheduled = await mf.dispatchFetch(accountOrigin + '/cdn-cgi/local/scheduled?cron=*/5%20*%20*%20*%20*');
  assert.equal(scheduled.status, 200, await scheduled.clone().text());
  assert.equal(await scheduled.text(), 'ok');
  assert.equal((await bucket.list({ prefix })).objects.length, 0);
});

test('compatible roster updates coexist with legacy snapshots and preserve queue and chat credits', async (t) => {
  const { mf } = await profileWorker();
  t.after(() => mf.dispose());
  const host = await newProfile(mf, 'Host profile');
  const ticketReply = await post(mf, '/' + host.room.roomId + '/socket-ticket', { musiiProfiles: true }, host.room);
  const leader = await attach(mf, host.room, (await ticketReply.json() as { ticket: string }).ticket);
  const roster = (name: string) => (message: ServerMessage): message is ProfileRoster =>
    message.type === 'musii_profiles' && message.members.some((member) => member.profile?.displayName === name);
  assert.equal((await account(mf, 'link', host.admission, host.token)).status, 200);
  await leader.until(roster('Host profile'));
  const invite = new URLSearchParams(new URL(host.room.inviteUrl!).hash.slice(1)).get('invite');
  const guest = await (await post(mf, '/' + host.room.roomId + '/join', { displayName: 'Legacy guest', invite })).json() as Session;
  const legacy = await attach(mf, guest);
  await legacy.until(snapshot);
  leader.send({ type: 'command', commandId: 'first-track', action: 'playTrack', expectedPlaybackRevision: 0, data: fixtures[0] });
  const playing = await legacy.until((message): message is Snapshot => message.type === 'room_snapshot' && !!message.active);
  await syncChat(leader, 0);
  leader.send({ type: 'chat_send', clientId: 'before-profile-edit', body: 'Before profile edit' });
  await chatAck(leader, 'before-profile-edit', 1);
  const change = await account(mf, 'display-name', { displayName: 'Renamed host' }, host.token);
  assert.equal(change.status, 200, await change.clone().text());
  await leader.until(roster('Renamed host'));
  const legacyUpdate = await legacy.until((message): message is Snapshot =>
    message.type === 'room_snapshot' && message.members.some((member) => member.displayName === 'Renamed host'));
  assert.equal(legacyUpdate.playbackRevision, playing.playbackRevision);
  assert.deepEqual(legacyUpdate.active, playing.active);
  assert.ok(!legacy.messages.some((message) => message.type === 'musii_profiles'));
  assert.ok(legacyUpdate.members.every((member) => !('profile' in member)));
  await syncChat(legacy, 0);
  assert.equal(replayed(legacy)[0].senderName, 'Host profile');
  leader.send({ type: 'chat_send', clientId: 'after-profile-edit', body: 'After profile edit' });
  const newMessage = await legacy.until((message): message is Extract<ChatEvent, { type: 'chat_message' }> =>
    message.type === 'chat_message' && message.message.clientId === 'after-profile-edit');
  assert.equal(newMessage.message.senderName, 'Renamed host');
  const forged = await mf.dispatchFetch(accountOrigin + '/api/v1/rooms/' + host.room.roomId + '/profile-sync', { method: 'POST' });
  assert.equal(forged.status, 404);
  const newRoom = await mf.dispatchFetch(accountOrigin + '/api/v1/rooms', {
    method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Musii-Account': host.token },
    body: JSON.stringify({ displayName: 'Forged display name' }),
  });
  assert.equal(newRoom.status, 201);
  assert.equal((await newRoom.json() as Session).snapshot.members[0].displayName, 'Renamed host');
  await account(mf, 'delete', { username: host.profile.username }, host.token);
  await legacy.until((message): message is Snapshot =>
    message.type === 'room_snapshot' && message.members.some((member) => member.displayName === 'Former member'));
  const ns = await mf.getDurableObjectNamespace('ROOMS');
  const stale = await ns.get(ns.idFromName(host.room.roomId)).fetch(accountOrigin + '/api/v1/rooms/' + host.room.roomId + '/profile-sync', {
    method: 'POST',
    body: JSON.stringify({ memberId: host.room.memberId, profile: host.profile }),
  });
  assert.equal(stale.status, 200);
  const reconnect = await attach(mf, host.room, (await (await post(mf, '/' + host.room.roomId + '/socket-ticket',
    { musiiProfiles: true }, host.room)).json() as { ticket: string }).ticket);
  const reconciled = await reconnect.until((message): message is ProfileRoster => message.type === 'musii_profiles');
  assert.ok(reconciled.members.some((member) => member.displayName === 'Former member' && !member.profile));
});

test('enabling profiles on a persisted legacy room preserves its membership and playback during D1 maintenance', async (t) => {
  const persist = await mkdtemp(join(tmpdir(), 'musii-profile-upgrade-'));
  const before = worker(persist);
  let session: Session;
  let initial: Snapshot;
  try {
    assert.deepEqual(await (await account(before, 'capabilities')).json(), { musiiProfiles: false });
    session = await (await post(before, '', {
      displayName: 'Saved listener\u202e', initialTrack: fixtures[0], initialPlaying: true,
    })).json() as Session;
    const peer = await attach(before, session);
    initial = await peer.until(snapshot);
    assert.ok(initial.active?.playing);
  } finally {
    await before.dispose();
  }
  const after = worker(persist, false, true);
  t.after(async () => {
    await after.dispose();
    await rm(persist, { recursive: true, force: true });
  });
  const peer = await attach(after, session);
  const restored = await peer.until(snapshot);
  assert.equal(restored.clockEpoch, initial.clockEpoch);
  assert.equal(restored.playbackRevision, initial.playbackRevision);
  assert.deepEqual(restored.active, initial.active);
  const admitted = await mfAdmissionDuringMaintenance(after);
  assert.equal(admitted.status, 503);
  assert.deepEqual(await admitted.json(), { code: 'PROFILE_ADMISSION_UNAVAILABLE' });

  const data = { roomId: session.roomId, credential: session.credential, intent: randomBytes(32).toString('base64url') };
  assert.equal((await account(after, 'provision', data)).status, 500);
  peer.send({ type: 'command', commandId: 'during-maintenance', action: 'pause', expectedPlaybackRevision: initial.playbackRevision });
  await peer.until((frame): frame is Ack => frame.type === 'command_ack' && frame.commandId === 'during-maintenance' && frame.accepted);
  await installProfileSchema(after);
  const invalidName = await account(after, 'provision', data);
  assert.deepEqual(await invalidName.json(), { code: 'INVALID_NAME' });
  const fixed = await account(after, 'provision', { ...data, displayName: 'Saved listener' });
  assert.equal(fixed.status, 201, await fixed.clone().text());
  assert.equal((await fixed.json() as AccountResponse).profile.displayName, 'Saved listener');
});

function mfAdmissionDuringMaintenance(mf: Miniflare) {
  return mf.dispatchFetch(accountOrigin + '/api/v1/rooms', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'X-Musii-Account': randomBytes(32).toString('base64url') },
    body: JSON.stringify({ displayName: 'Cached account name' }),
  });
}

test('provisioning and password entry have separate IP rate buckets', async (t) => {
  const { mf } = await profileWorker();
  t.after(() => mf.dispose());
  const headers = { 'CF-Connecting-IP': '192.0.2.55' };
  for (let index = 0; index < 8; index++) {
    assert.equal((await account(mf, 'provision', {}, undefined, headers)).status, 400);
  }
  assert.equal((await account(mf, 'provision', {}, undefined, headers)).status, 429);
  assert.equal((await account(mf, 'sign-in', {}, undefined, headers)).status, 401);
});

async function photoSocket(mf: Miniflare, session: Session) {
  const response = await post(mf, '/' + session.roomId + '/socket-ticket', { chatImages: true, sleepTimer: true }, session);
  assert.equal(response.status, 200);
  return attach(mf, session, (await response.json() as { ticket: string }).ticket);
}

function mediaRequest(mf: Miniflare, room: Session, method: string, path = '', data?: Buffer | object,
                      sender: Session | null = room, mime = 'image/png', epoch = room.snapshot.clockEpoch) {
  return mf.dispatchFetch(`${testOrigin}/api/v1/rooms/${room.roomId}/media${path}`, {
    method,
    headers: {
      ...(sender && { Authorization: 'Bearer ' + sender.credential }),
      'X-Jam-Instance': epoch,
      ...(data && { 'Content-Type': Buffer.isBuffer(data) ? mime : 'application/json' }),
    },
    body: Buffer.isBuffer(data) ? new Uint8Array(data) : data && JSON.stringify(data),
  });
}

async function reservePhoto(mf: Miniflare, session: Session, clientId: string, size: number) {
  const response = await mediaRequest(mf, session, 'POST', '', { clientId, bytes: size });
  assert.equal(response.status, 200, await response.clone().text());
  return await response.json() as { id: string; state: string; sequence?: number };
}

async function joinMediaRoom(mf: Miniflare, host: Session) {
  const invite = new URLSearchParams(new URL(host.inviteUrl!).hash.slice(1)).get('invite');
  const response = await post(mf, '/' + host.roomId + '/join', { displayName: 'Guest', invite });
  assert.equal(response.status, 200);
  return await response.json() as Session;
}

test('shared chat songs replay, deduplicate and use existing room playback permissions', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', {
    displayName: 'Host', initialTrack: fixtures[0], initialQueue: [fixtures[1]],
  })).json() as Session;
  const guest = await joinMediaRoom(mf, host);
  const connectSongs = async (session: Session) => {
    const response = await post(mf, '/' + session.roomId + '/socket-ticket', { chatSongs: true }, session);
    assert.equal(response.status, 200);
    return attach(mf, session, (await response.json() as { ticket: string }).ticket);
  };
  const legacy = await attach(mf, host);
  const author = await connectSongs(guest);
  assert.equal((await legacy.until(snapshot)).chatSongs, undefined);
  assert.equal((await author.until(snapshot)).chatSongs, true);
  await Promise.all([syncChat(legacy), syncChat(author)]);
  say(legacy, 'before-song', 'Pick something');
  await chatAck(legacy, 'before-song', 1);
  const song = fixtures[2];
  const shared = { type: 'chat_send', clientId: 'shared-song', body: '', song, replyTo: 1 };
  author.send({ ...shared, clientId: 'invalid-song', song: { ...song, videoId: 'bad' } });
  await chatError(author, 'invalid-song', 'CHAT_INVALID_SONG');
  author.send(shared);
  await chatAck(author, shared.clientId, 2);
  const songEvent = (event: ServerMessage): event is Extract<ChatEvent, { type: 'chat_message' }> =>
    event.type === 'chat_message' && event.message.clientId === shared.clientId;
  const received = (await author.until(songEvent)).message;
  assert.equal(received.kind, 'song');
  assert.deepEqual(received.song, song);
  assert.equal(received.quote?.body, 'Pick something');
  const projected = (await legacy.until(songEvent)).message;
  assert.equal(projected.sequence, received.sequence);
  assert.equal(projected.song, undefined);
  assert.equal(projected.body, '♫ ' + song.title);

  const returning = await connectSongs(guest);
  await syncChat(returning);
  assert.deepEqual(replayed(returning)[1], received);
  returning.send(shared);
  await chatAck(returning, shared.clientId, 2);
  returning.send({ ...shared, song: fixtures[1] });
  await chatError(returning, shared.clientId, 'CHAT_ID_REUSED');
  returning.send({ type: 'chat_send', clientId: 'quote-song', body: 'Good pick', replyTo: 2 });
  await chatAck(returning, 'quote-song', 3);
  const reply = await legacy.until((event): event is Extract<ChatEvent, { type: 'chat_message' }> =>
    event.type === 'chat_message' && event.message.clientId === 'quote-song');
  assert.equal(reply.message.quote?.body, song.title);

  const leader = await connectSongs(host);
  const initial = await leader.until(snapshot);
  const enqueue = { type: 'command', action: 'enqueueNext', data: { tracks: [song] } };
  const commandAck = (peer: Peer, id: string) =>
    peer.until((event): event is Ack => event.type === 'command_ack' && event.commandId === id);
  returning.send({ ...enqueue, commandId: 'guest-next' });
  assert.equal((await commandAck(returning, 'guest-next')).code, 'HOST_ONLY');
  leader.send({ ...enqueue, commandId: 'play-next' });
  assert.equal((await commandAck(leader, 'play-next')).accepted, true);
  const queued = await leader.until((event): event is Snapshot => snapshot(event) && event.queue.length === 2);
  assert.deepEqual(queued.queue.map(({ videoId }) => videoId), [song.videoId, fixtures[1].videoId]);
  assert.equal(queued.currentTrack?.entryId, initial.currentTrack?.entryId);
  leader.send({
    type: 'command', commandId: 'play-now', action: 'playTrack',
    expectedPlaybackRevision: queued.playbackRevision, data: song,
  });
  assert.equal((await commandAck(leader, 'play-now')).accepted, true);
  await leader.until((event): event is Snapshot => snapshot(event) && event.currentTrack?.videoId === song.videoId);
});

test('temporary photos negotiate legacy projection, preserve chat order and expire exactly with R2 retry', async (t) => {
  const mf = worker(undefined, true, false, {});
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0] })).json() as Session;
  const guest = await joinMediaRoom(mf, host);
  const base = Date.now() + 2000;
  await setClock(mf, host, base);
  const author = await photoSocket(mf, guest);
  const legacy = await attach(mf, host);
  assert.equal((await author.until(snapshot)).chatImages, true);
  assert.equal((await legacy.until(snapshot)).chatImages, undefined);
  await Promise.all([syncChat(author), syncChat(legacy)]);
  say(legacy, 'before-photo', 'Before');
  await chatAck(legacy, 'before-photo', 1);

  const image = avatarPng();
  const reserved = await reservePhoto(mf, guest, 'guest-photo', image.length);
  assert.deepEqual(await reservePhoto(mf, guest, 'guest-photo', image.length), reserved);
  const path = '/' + reserved.id;
  const key = `jam-media/${host.snapshot.clockEpoch}/${reserved.id}`;
  const bucket = await mf.getR2Bucket('JAM_MEDIA_BUCKET');
  assert.equal((await mediaRequest(mf, guest, 'GET', path)).status, 404);
  assert.equal((await mediaRequest(mf, guest, 'POST', path + '/finalize', { caption: '' })).status, 409);
  assert.equal((await mediaRequest(mf, host, 'PUT', path, image)).status, 404);

  const upload = await mediaRequest(mf, guest, 'PUT', path, image);
  assert.equal(upload.status, 200, await upload.clone().text());
  assert.equal((await mediaRequest(mf, guest, 'PUT', path, image)).status, 200);
  assert.equal((await bucket.list()).objects.length, 1);
  assert.equal((await mediaRequest(mf, guest, 'GET', path)).status, 404);
  assert.equal((await mediaRequest(mf, host, 'POST', path + '/finalize', {})).status, 404);

  await setClock(mf, host, base + 1000);
  const finish = () => mediaRequest(mf, guest, 'POST', path + '/finalize', { caption: '  Found it  ', replyTo: 1 });
  for (const result of await Promise.all([finish(), finish()])) {
    assert.equal(result.status, 200, await result.clone().text());
    assert.deepEqual(await result.json(), { sequence: 2 });
  }
  const photoEvent = (event: ServerMessage): event is Extract<ChatEvent, { type: 'chat_message' }> =>
    event.type === 'chat_message' && event.message.sequence === 2;
  const received = (await author.until(photoEvent)).message;
  const projected = (await legacy.until(photoEvent)).message;
  const expiry = base + 1000 + chatRetentionMs;
  assert.equal(received.kind, 'image');
  assert.equal(received.body, 'Found it');
  assert.deepEqual(received.quote, { sequence: 1, senderName: 'Host', body: 'Before' });
  assert.deepEqual(received.media && [received.media.id, received.media.width, received.media.height, received.media.expiresAt],
    [reserved.id, 256, 256, expiry]);
  assert.equal(projected.body, '📷 Photo — update Musii to view');
  assert.equal(projected.media, undefined);
  assert.equal(projected.clientId, received.clientId);
  assert.equal(author.messages.filter(photoEvent).length, 1);

  const result = await mediaRequest(mf, host, 'GET', path);
  assert.equal(result.status, 200);
  assert.equal(result.headers.get('cache-control'), 'private, no-store');
  assert.equal(result.headers.get('x-content-type-options'), 'nosniff');
  const stored = Buffer.from(await result.arrayBuffer());
  assert.ok(!stored.includes('Sensitive metadata'));
  assert.equal(stored.length, received.media?.size);
  assert.equal((await mediaRequest(mf, host, 'GET', path, undefined, null)).status, 401);
  assert.equal((await mediaRequest(mf, host, 'GET', path, undefined, host, 'image/png', 'different-instance')).status, 404);
  const secondRoom = await (await post(mf, '', { displayName: 'Other room' })).json() as Session;
  assert.equal((await mediaRequest(mf, secondRoom, 'GET', path)).status, 404);
  assert.equal((await mediaRequest(mf, host, 'GET', path, undefined, secondRoom)).status, 401);

  await setClock(mf, host, base + 5000);
  legacy.send({ type: 'chat_send', clientId: 'reply-photo', body: 'Nice photo', replyTo: 2 });
  await chatAck(legacy, 'reply-photo', 3);
  const reply = await author.until((event): event is Extract<ChatEvent, { type: 'chat_message' }> =>
    event.type === 'chat_message' && event.message.sequence === 3);
  assert.deepEqual(reply.message.quote,
    { sequence: 2, senderName: 'Guest', body: 'Photo', photoExpiresAt: expiry });
  for (let now = base + 30_000; now < expiry; now += 30_000) {
    await setClock(mf, host, now);
    await Promise.all([heartbeat(legacy, now), heartbeat(author, now)]);
  }
  await setClock(mf, host, expiry - 1);
  assert.equal((await mediaRequest(mf, host, 'GET', path)).status, 200);
  await setClock(mf, host, expiry);
  assert.equal((await mediaRequest(mf, host, 'GET', path)).status, 410);
  const replay = await photoSocket(mf, host);
  const replayResult = await syncChat(replay, 0);
  assert.equal(replayResult.highWater, 3);
  assert.equal(replayResult.expiredGap, true);
  assert.deepEqual(replayed(replay).map(({ sequence }) => sequence), [3]);
  const failed = await setClock(mf, host, expiry, true, true);
  assert.equal(failed.rows, 1);
  assert.ok(await bucket.head(key));
  await setClock(mf, host, expiry + 5000, true);
  assert.equal(await bucket.head(key), null);
  const oldId = await mediaRequest(mf, guest, 'POST', '', { clientId: 'guest-photo', bytes: image.length });
  assert.equal(oldId.status, 410);
});

test('temporary photos enforce real image formats, reservation size, concurrent limits and abandonment', async (t) => {
  const mf = worker(undefined, true, false, { JAM_MEDIA_ROOM_LIMIT: '2', JAM_MEDIA_ROOM_BYTES: '4500000' });
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const guest = await joinMediaRoom(mf, host);
  const base = Date.now() + 2000;
  await setClock(mf, host, base);
  const leader = await photoSocket(mf, host);
  const listener = await photoSocket(mf, guest);
  const checkReserve = (name: string, bytes: number, sender: Session | null = host) =>
    mediaRequest(mf, host, 'POST', '', { clientId: name, bytes }, sender);
  assert.equal((await checkReserve('unauthorized', 100, null)).status, 401);
  assert.equal((await checkReserve('large', 2_000_001)).status, 413);
  const simultaneous = await Promise.all(['one', 'two', 'three'].map((id) => checkReserve(id, 2_000_000)));
  assert.deepEqual(simultaneous.map((response) => response.status).sort(), [200, 200, 429]);
  const limit = simultaneous.find((response) => response.status === 429)!;
  assert.equal((await limit.json() as { code: string }).code, 'MEDIA_CONCURRENT_LIMIT');
  const excess = await mediaRequest(mf, guest, 'POST', '', { clientId: 'extra', bytes: 100 });
  assert.equal((await excess.json() as { code: string }).code, 'MEDIA_ROOM_LIMIT');
  for (const response of simultaneous.filter((item) => item.ok)) {
    const { id } = await response.json() as { id: string };
    assert.equal((await mediaRequest(mf, host, 'DELETE', '/' + id)).status, 200);
  }

  const png = avatarPng();
  const chunks = Buffer.concat([png.subarray(0, 33), pngChunk('acTL', Buffer.alloc(8)), png.subarray(33)]);
  for (const [index, [source, mime, label]] of ([
    [avatarPng(1601), 'image/png', 'MEDIA_DIMENSIONS'],
    [png, 'image/jpeg', 'MEDIA_INVALID_IMAGE'],
    [chunks, 'image/png', 'MEDIA_INVALID_IMAGE'],
  ] as const).entries()) {
    const { id } = await reservePhoto(mf, host, 'bad-' + index, source.length);
    const upload = await mediaRequest(mf, host, 'PUT', '/' + id, source, host, mime);
    assert.equal(upload.status, 422);
    assert.equal((await upload.json() as { code: string }).code, label);
  }
  const limited = await checkReserve('rate', 100);
  assert.equal((await limited.json() as { code: string }).code, 'MEDIA_RATE_LIMIT');
  const invalid = await mediaRequest(mf, guest, 'PUT', '/aaaaaaaaaaaaaaaaaaaaaa', png);
  assert.equal(invalid.status, 404);

  const jpeg = Buffer.from('/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAACAAMDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAL/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFAEBAAAAAAAAAAAAAAAAAAAABv/EABQRAQAAAAAAAAAAAAAAAAAAAAD/2gAMAwEAAhEDEQA/AKAHiZ//2Q==', 'base64');
  const webp = Buffer.from('UklGRjYAAABXRUJQVlA4ICoAAADQAQCdASoDAAIAAUAmJaACdLoB+AADsACb/8gvVvm27f/M0THMfr0AAAA=', 'base64');
  const paths: string[] = [];
  for (const [index, [source, mime]] of ([[jpeg, 'image/jpeg'], [webp, 'image/webp']] as const).entries()) {
    const { id } = await reservePhoto(mf, guest, 'valid-' + index, source.length);
    const response = await mediaRequest(mf, guest, 'PUT', '/' + id, source, guest, mime);
    assert.equal(response.status, 200, await response.clone().text());
    paths.push(`jam-media/${guest.snapshot.clockEpoch}/${id}`);
  }
  const bucket = await mf.getR2Bucket('JAM_MEDIA_BUCKET');
  for (const path of paths) assert.ok(await bucket.head(path));
  for (let elapsed = 30_000; elapsed < 300_000; elapsed += 30_000) {
    await setClock(mf, host, base + elapsed);
    await Promise.all([heartbeat(leader, elapsed), heartbeat(listener, elapsed)]);
  }
  await setClock(mf, host, base + 300_000, true);
  for (const path of paths) assert.equal(await bucket.head(path), null);
  assert.equal((await mediaRequest(mf, guest, 'POST', paths[0].slice(paths[0].lastIndexOf('/')) + '/finalize', {})).status, 404);
});

test('temporary photos survive host handoff, revoke departed memberships and retry room teardown cleanup', async (t) => {
  const mf = worker(undefined, true, false, {});
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0], initialPlaying: true })).json() as Session;
  const guest = await joinMediaRoom(mf, host);
  const base = Date.now() + 3000;
  await setClock(mf, host, base);
  const leader = await photoSocket(mf, host);
  const listener = await photoSocket(mf, guest);
  await Promise.all([syncChat(leader), syncChat(listener)]);
  const png = avatarPng();
  const live = await reservePhoto(mf, host, 'accepted', png.length);
  const pending = await reservePhoto(mf, host, 'pending', png.length);
  for (const item of [live, pending]) assert.equal((await mediaRequest(mf, host, 'PUT', '/' + item.id, png)).status, 200);
  assert.equal((await mediaRequest(mf, host, 'POST', '/' + live.id + '/finalize', {})).status, 200);
  leader.send({ type: 'command', action: 'setSleepTimer', commandId: 'handoff-with-media',
    data: { minutes: 5, finishCurrentSong: false, successorId: guest.memberId } });
  const timer = await leader.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === 'handoff-with-media');
  assert.equal(timer.accepted, true);
  for (let elapsed = 30_000; elapsed < 300_000; elapsed += 30_000) {
    await setClock(mf, host, base + elapsed);
    await Promise.all([heartbeat(leader, elapsed), heartbeat(listener, elapsed)]);
  }
  await setClock(mf, host, base + 300_000, true);
  await listener.until((msg): msg is Snapshot => snapshot(msg) && msg.members[0]?.memberId === guest.memberId);
  assert.equal((await mediaRequest(mf, host, 'GET', '/' + live.id)).status, 401);
  assert.equal((await mediaRequest(mf, host, 'POST', '/' + pending.id + '/finalize', {})).status, 401);
  assert.equal((await mediaRequest(mf, guest, 'GET', '/' + live.id)).status, 200);
  const bucket = await mf.getR2Bucket('JAM_MEDIA_BUCKET');
  const prefix = `jam-media/${host.snapshot.clockEpoch}/`;
  assert.equal(await bucket.head(prefix + pending.id), null);

  assert.equal((await post(mf, '/' + guest.roomId + '/leave', undefined, guest)).status, 200);
  assert.equal((await mediaRequest(mf, guest, 'GET', '/' + live.id)).status, 410);
  await setClock(mf, guest, base + 300_000, true, true);
  assert.ok(await bucket.head(prefix + live.id));
  await setClock(mf, guest, base + 305_000, true);
  assert.equal(await bucket.head(prefix + live.id), null);
});

test('temporary photos stay disabled without the R2 binding', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host' })).json() as Session;
  const peer = await photoSocket(mf, host);
  assert.equal((await peer.until(snapshot)).chatImages, undefined);
  assert.equal((await mediaRequest(mf, host, 'POST', '', { clientId: 'disabled', bytes: 100 })).status, 404);
  await syncChat(peer);
  say(peer, 'normal', 'Text works');
  await chatAck(peer, 'normal', 1);
});

test('temporary photos leave playback commands available during upload and revoke a removed guest', async (t) => {
  const mf = worker(undefined, true, false, {});
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', { displayName: 'Host', initialTrack: fixtures[0], initialPlaying: true })).json() as Session;
  const guest = await joinMediaRoom(mf, host);
  const leader = await photoSocket(mf, host);
  const listener = await photoSocket(mf, guest);
  const initial = await leader.until(snapshot);
  assert.equal(initial.active?.playing, true);
  const image = avatarPng();
  const { id } = await reservePhoto(mf, guest, 'slow-photo', image.length);
  let started!: () => void;
  let release!: () => void;
  const ready = new Promise<void>((resolve) => { started = resolve; });
  const released = new Promise<void>((resolve) => { release = resolve; });
  async function* uploadBody() {
    const bytes = new Uint8Array(image);
    started();
    yield bytes.subarray(0, 32);
    await released;
    yield bytes.subarray(32);
  }
  const upload = mf.dispatchFetch(`${testOrigin}/api/v1/rooms/${host.roomId}/media/${id}`, {
    method: 'PUT', body: uploadBody(), duplex: 'half',
    headers: {
      Authorization: 'Bearer ' + guest.credential, 'X-Jam-Instance': guest.snapshot.clockEpoch, 'Content-Type': 'image/png',
    },
  });
  try {
    await ready;
    await sleep(35);
    leader.send({ type: 'command', action: 'pause', commandId: 'pause-during-photo', expectedPlaybackRevision: initial.playbackRevision });
    const ack = await leader.until((msg): msg is Ack => msg.type === 'command_ack' && msg.commandId === 'pause-during-photo');
    assert.equal(ack.accepted, true, ack.code);
    const removed = await post(mf, '/' + host.roomId + '/remove', { memberId: guest.memberId }, host);
    assert.equal(removed.status, 200);
    await listener.until((msg): msg is Extract<ServerMessage, { type: 'room_ended' }> => msg.type === 'room_ended');
  } finally {
    release();
  }
  assert.equal((await upload).status, 401);
  assert.equal((await mediaRequest(mf, guest, 'POST', '/' + id + '/finalize', {})).status, 401);
  assert.equal((await (await mf.getR2Bucket('JAM_MEDIA_BUCKET')).list()).objects.length, 0);
});

test('moments share chat sequencing, enforce bounds, and replay per socket after migration', async (t) => {
  const mf = worker();
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', {displayName: 'Host', initialTrack: fixtures[0]})).json() as Session;
  const guest = await joinMediaRoom(mf, host);
  const legacy = await attach(mf, host);
  const rich = await connectMoments(mf, guest, false);
  assert.equal((await legacy.until(snapshot)).chatSongMoments, undefined);
  const initial = await rich.until(snapshot);
  assert.equal(initial.chatSongMoments, true);
  assert.equal(initial.momentPlaybackOffsets, undefined);
  await Promise.all([syncChat(legacy), syncChat(rich)]);

  say(legacy, 'before-moment', 'Listen for the change');
  await chatAck(legacy, 'before-moment', 1);
  const moment = {
    schemaVersion: 1, track: fixtures[0], startMs: 84000, endMs: 90000,
    lyrics: {source: 'lrclib', timing: 'synchronized', lines: ['We count the roads beneath the glass', 'A paper sun turns slowly ✨']},
  };
  const outgoing = {type: 'chat_send', clientId: 'moment', body: 'On my way\r\n🌙', replyTo: 1, moment};
  legacy.send(outgoing);
  await chatError(legacy, 'moment', 'CHAT_INVALID_MOMENT');
  for (const [i, malformed] of [
    {...moment, schemaVersion: 2},
    {...moment, startMs: -1},
    {...moment, startMs: 100.1},
    {...moment, endMs: moment.startMs},
    {...moment, endMs: moment.track.durationMs + 1},
    {...moment, endMs: moment.startMs + 60_001},
    {...moment, track: {...moment.track, artwork: 'invalid'}},
    {...moment, lyrics: {...moment.lyrics, source: 'embedded_plain'}},
    {...moment, lyrics: {...moment.lyrics, lines: Array(5).fill('Line')}},
    {...moment, lyrics: {...moment.lyrics, lines: ['💫'.repeat(350)]}},
  ].entries()) {
    rich.send({...outgoing, clientId: 'invalid-' + i, moment: malformed});
    await chatError(rich, 'invalid-' + i, 'CHAT_INVALID_MOMENT');
  }

  rich.send(outgoing);
  await chatAck(rich, 'moment', 2);
  const message = (event: ServerMessage): event is Extract<ChatEvent, {type: 'chat_message'}> =>
    event.type === 'chat_message' && event.message.sequence === 2;
  const accepted = (await rich.until(message)).message;
  assert.equal(accepted.kind, 'song_moment');
  assert.deepEqual(accepted.moment, moment);
  assert.equal(accepted.body, 'On my way\n🌙');
  assert.equal(accepted.quote?.body, 'Listen for the change');
  const fallback = (await legacy.until(message)).message;
  assert.equal(fallback.moment, undefined);
  assert.equal(fallback.clientId, accepted.clientId);
  assert.equal(fallback.body, '♫ ' + moment.track.title + ' · 1:24–1:30');
  assert.equal((await rich.until(snapshot)).playbackRevision, initial.playbackRevision);

  const returning = await connectMoments(mf, guest);
  await syncChat(returning);
  assert.deepEqual(replayed(returning)[1], accepted);
  returning.send(outgoing);
  await chatAck(returning, 'moment', 2);
  returning.send({...outgoing, body: 'Different'});
  await chatError(returning, 'moment', 'CHAT_ID_REUSED');
  returning.send({type: 'chat_send', clientId: 'lyric-only', body: '', replyTo: 2, moment: {
    schemaVersion: 1, track: fixtures[0], lyrics: {...moment.lyrics, timing: 'manual'},
  }});
  await chatAck(returning, 'lyric-only', 3);
  const reply = await returning.until((event): event is Extract<ChatEvent, {type: 'chat_message'}> =>
    event.type === 'chat_message' && event.message.clientId === 'lyric-only');
  assert.equal(reply.message.quote?.body, fallback.body);
  assert.equal(reply.message.moment?.startMs, undefined);
});

async function connectMoments(mf: Miniflare, session: Session, offsets = true) {
  const response = await post(mf, '/' + session.roomId + '/socket-ticket', {
    chatSongMoments: true, momentPlaybackOffsets: offsets,
  }, session);
  assert.equal(response.status, 200);
  return attach(mf, session, (await response.json() as {ticket: string}).ticket);
}

test('moment playback uses authoritative occurrence starts, guards stale seeks, and expires only the chat row', async (t) => {
  const mf = worker(undefined, true);
  t.after(() => mf.dispose());
  const host = await (await post(mf, '', {displayName: 'Host', initialTrack: fixtures[0]})).json() as Session;
  const guest = await joinMediaRoom(mf, host);
  const leader = await connectMoments(mf, host);
  const listener = await connectMoments(mf, guest);
  const base = Date.now();
  await setClock(mf, host, base);
  await Promise.all([syncChat(leader), syncChat(listener)]);
  const original = await leader.until(snapshot);
  for (const [index, track, startMs] of [
    [1, fixtures[0], 12_000], [2, fixtures[1], 35_000], [3, fixtures[1], 51_000],
  ] as const) {
    listener.send({type: 'chat_send', clientId: 'moment-' + index, body: '',
      moment: {schemaVersion: 1, track, startMs}});
    await chatAck(listener, 'moment-' + index, index);
  }
  const send = (peer: Peer, commandId: string, data: Record<string, unknown>, revision?: number) => {
    peer.send({type: 'command', commandId, action: 'songMoment', data, expectedPlaybackRevision: revision});
    return peer.until((event): event is Ack => event.type === 'command_ack' && event.commandId === commandId);
  };
  assert.equal((await send(listener, 'forbidden', {sequence: 2, operation: 'next'})).code, 'HOST_ONLY');
  assert.equal((await send(listener, 'append', {sequence: 2, operation: 'append'})).accepted, true);
  assert.equal((await send(leader, 'next', {sequence: 3, operation: 'next'})).accepted, true);
  const queued = await leader.until((event): event is Snapshot => snapshot(event) && event.queue.length === 2);
  assert.deepEqual(queued.queue.map((item) => item.initialPositionMs), [51_000, 35_000]);
  assert.equal(queued.active?.entryId, original.active?.entryId);
  assert.equal((await send(leader, 'stale', {sequence: 1, operation: 'jump', entryId: queued.queue[0].entryId},
    queued.playbackRevision)).code, 'STALE_PLAYBACK');
  assert.equal((await send(leader, 'jump', {sequence: 1, operation: 'jump', entryId: original.active!.entryId},
    queued.playbackRevision)).accepted, true);
  const seek = await leader.until((event): event is Snapshot => snapshot(event) && event.pending?.positionMs === 12_000);
  await setClock(mf, host, seek.pending!.effectiveAtServerMs, true);
  const authoritative = await leader.until((event): event is Snapshot => snapshot(event) && event.active?.positionMs === 12_000);
  const legacy = await attach(mf, guest);
  assert.equal((await legacy.until(snapshot)).active?.positionMs, 12_000);
  const start = await send(leader, 'play-different', {sequence: 2, operation: 'now'}, authoritative.playbackRevision);
  assert.equal(start.accepted, true);
  const started = await leader.until((event): event is Snapshot => snapshot(event) && event.active?.videoId === fixtures[1].videoId);
  assert.equal(started.active?.positionMs, 35_000);
  assert.deepEqual(started.queue.map((item) => item.initialPositionMs), [51_000, 35_000]);
  await setClock(mf, host, started.active!.effectiveAtServerMs + 1000, true);
  assert.equal((await legacy.until((event): event is Snapshot =>
    snapshot(event) && event.active?.videoId === fixtures[1].videoId)).active?.positionMs, 35_000);

  // Keep the members connected by renewing their leases while the room plays out.
  for (let delta = 40_000; delta <= chatRetentionMs; delta += 40_000) {
    await setClock(mf, host, base + delta);
    await Promise.all([heartbeat(leader, base + delta), heartbeat(legacy, base + delta)]);
  }
  await setClock(mf, host, base + chatRetentionMs);
  const recovered = await connectMoments(mf, guest);
  await syncChat(recovered);
  assert.deepEqual(replayed(recovered), []);
  assert.equal((await send(recovered, 'expired', {sequence: 2, operation: 'append'})).code, 'MOMENT_EXPIRED');
  await setClock(mf, host, base + chatRetentionMs + chatCleanupDelayMs, true);
  assert.equal((await setClock(mf, host, base + chatRetentionMs + chatCleanupDelayMs)).rows, 0);
});
