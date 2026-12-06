import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import test from 'node:test';
import { build } from 'esbuild';
import { convertV4MiniflareOptions, Miniflare } from 'miniflare';
import { type Ack, type ServerMessage, type Snapshot, type Session, protocol } from '../src/protocol';
import { fixtures } from '../web/fixtures';

const [{ text: bundle }] = (await build({
  entryPoints: ['src/worker.ts'], bundle: true, format: 'esm', write: false, external: ['cloudflare:workers'],
})).outputFiles;
const testOrigin = 'http://musii.test';

function worker(persist?: string) {
  return new Miniflare(convertV4MiniflareOptions({
    name: 'musii-test', compatibilityDate: '2026-06-30',
    modules: [{ type: 'ESModule', path: 'worker.mjs', contents: bundle }],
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
    headers: session ? { Authorization: 'Bearer ' + session.credential } : { 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined,
  });
}

async function ticket(mf: Miniflare, session: Session): Promise<string> {
  const response = await post(mf, '/' + session.roomId + '/socket-ticket', undefined, session);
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
