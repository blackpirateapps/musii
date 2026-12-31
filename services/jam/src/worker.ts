import { DurableObject } from 'cloudflare:workers';
import { RoomChat, projectChat } from './chat';
import { readBounded } from './avatar';
import { imagesEnabled, mediaKey, reservationBytes, reservationMs, RoomMedia, type MediaBindings } from './media';
import { validateUpload } from './image-upload';
export { ProfileCompute } from './profile-compute';
import { admissionName, cleanProfiles, profileApi, profilesEnabled, type ProfileBindings } from './profiles';
import { type RoomReactions, isSongReaction, reactionCounts, reactionView } from './reactions';
import {
  type Ack, type ServerMessage, type RoomProfile, RequestError, coalescesTrackChange, command, digest, displayName, encoder, graceMs, id, idleMs,
  type ActivityDraft, type ChatActivity, type ChatErrorCode, type ChatEvent, type Track, type SongMoment, chatBody, chatClientId, chatRetentionMs, isCollectionAction, isTurnAction, maxCollectionMessageBytes, maxMembers, maxMessageBytes, maxRoomMs, maxQueueEntries, object, opaque, project, protocol, roomPattern, sameHash, songMoment, track, whole,
} from './protocol';
import {
  type Member, type Room, type State, addCollection, advance, anchor, knownRoomTrack, commandOutcome, deadline, end,
  attributedEntry, bumpInviteVersion, hasCommandOutcome, inviteVersion, isTerminal, member, playbackView, removeMembers, setSongTurn, snapshot, takeRateSlot,
} from './reducer';

interface Env extends ProfileBindings, MediaBindings {
  ROOMS: DurableObjectNamespace<JamRoom>;
  CREATE_LIMIT: RateLimit;
  JOIN_LIMIT: RateLimit;
  ASSETS: Fetcher;
  ANDROID_PACKAGE?: string;
  ANDROID_CERT_SHA256?: string;
}

const releaseAppLinks = {
  hostname: 'jam.blackpiratex.com',
  packageName: 'com.blackpirateapps.musii',
  fingerprint: '2A:8D:5F:B4:78:EC:41:47:7A:9C:5B:AD:AB:30:A4:2F:E6:D8:D5:C8:7E:35:73:22:96:87:4F:B9:BB:62:FA:32',
};

type SocketAttachment = {
  memberId: string; socketId: string; reportedEntry?: string; chat?: boolean; sleepTimer?: boolean; largeQueue?: boolean; songReactions?: boolean;
  musiiProfiles?: boolean; profileVersion?: number; chatActivity?: boolean; chatTyping?: boolean; chatImages?: boolean; chatSongs?: boolean; chatSongMoments?: boolean; momentPlaybackOffsets?: boolean;
  drift?: { entryId: string; deltaMs: number; sampledAt: number };
};

function json(value: unknown, status = 200): Response {
  return Response.json(value, { status, headers: { 'Cache-Control': 'no-store' } });
}

function errorResponse(error: unknown): Response {
  return error instanceof RequestError ? json({ code: error.code }, error.status) : json({ code: 'INTERNAL_ERROR' }, 500);
}

function songLinkPage(videoId: string, head: boolean) {
  return new Response(head ? null : `<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#191116">
<title>Open shared song in Musii</title>
<style>
  :root { color-scheme: dark; font: 16px system-ui, sans-serif; background: #191116; color: #fff3f7; }
  body { min-height: 100dvh; margin: 0; display: grid; place-items: center; }
  main { box-sizing: border-box; max-width: 440px; padding: 28px; text-align: center; }
  a { color: #ffb0c5; }
  .open { display: inline-block; padding: 13px 25px; border-radius: 24px; background: #ef5b87; color: #240c14; font-weight: 700; text-decoration: none; }
</style>
<main>
  <h1>Open shared song</h1>
  <p><a class="open" href="musii://song/${videoId}">Open Musii</a></p>
  <p><a href="https://github.com/blackpirateapps/musii/releases/latest">Get Musii for Android</a></p>
</main>
</html>`, {
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'",
    },
  });
}

async function body(request: Request) {
  const reader = request.body?.getReader();
  if (!reader) throw new RequestError('INVALID_REQUEST');
  const buffer = new Uint8Array(maxMessageBytes);
  let size = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      if (size + value.length > maxMessageBytes) {
        await reader.cancel();
        throw new RequestError('MESSAGE_TOO_LARGE', 413);
      }
      buffer.set(value, size);
      size += value.length;
    }
    return object(JSON.parse(new TextDecoder('utf-8', { fatal: true, ignoreBOM: false }).decode(buffer.subarray(0, size))));
  } catch (error) {
    if (error instanceof RequestError) throw error;
    throw new RequestError('INVALID_REQUEST');
  }
}

function send(socket: WebSocket, payload: ServerMessage) {
  if (socket.readyState === WebSocket.OPEN) {
    try {
      socket.send(JSON.stringify(payload));
      return true;
    } catch { /* close or liveness handles disconnect */ }
  }
  return false;
}

function close(socket: WebSocket, reason: string) {
  try { socket.close(1000, reason); } catch { /* already closed */ }
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    try {
      const url = new URL(request.url);
      if (url.pathname === '/.well-known/assetlinks.json') {
        const packageName = env.ANDROID_PACKAGE ?? releaseAppLinks.packageName;
        const releaseFingerprint = url.hostname === releaseAppLinks.hostname && packageName === releaseAppLinks.packageName
          ? releaseAppLinks.fingerprint : '';
        const fingerprints = (env.ANDROID_CERT_SHA256 ?? releaseFingerprint).split(',').map((value) => value.trim().toUpperCase())
          .filter((value) => /^(?:[A-F0-9]{2}:){31}[A-F0-9]{2}$/.test(value));
        return json(fingerprints.length ? [{
          relation: ['delegate_permission/common.handle_all_urls'],
          target: { namespace: 'android_app', package_name: packageName, sha256_cert_fingerprints: fingerprints },
        }] : []);
      }
      if (url.pathname === '/join') {
        if (url.searchParams.get('web') === '1') {
          return env.ASSETS.fetch(new Request(new URL('/', url), request));
        }
        const asset = await env.ASSETS.fetch(new Request(new URL('/invite', url), request));
        const response = new Response(asset.body, asset);
        response.headers.set('Referrer-Policy', 'no-referrer');
        response.headers.set('Content-Security-Policy', "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'");
        return response;
      }
      if (url.pathname.startsWith('/song/')) {
        const match = /^\/song\/([A-Za-z0-9_-]{11})$/.exec(url.pathname);
        if (!match) throw new RequestError('NOT_FOUND', 404);
        if (request.method !== 'GET' && request.method !== 'HEAD') {
          throw new RequestError('METHOD_NOT_ALLOWED', 405);
        }
        return songLinkPage(match[1], request.method === 'HEAD');
      }
      if (!url.pathname.startsWith('/api/')) return env.ASSETS.fetch(request);

      if (url.pathname.startsWith('/api/v1/profiles/')) return await profileApi(request, env, ctx);
      const create = request.method === 'POST' && url.pathname === '/api/v1/rooms';
      const media = /^\/api\/v1\/rooms\/([\w-]+)\/media(?:\/([\w-]{22})(?:\/(finalize))?)?$/.exec(url.pathname);
      const match = media ?? /^\/api\/v1\/rooms\/([\w-]+)\/(join|invite|rotate-invite|permanent-invite|reset-permanent-invite|leave|settings|remove|socket-ticket|ws)$/.exec(url.pathname);
      if (media && !imagesEnabled(env)) throw new RequestError('MEDIA_UNAVAILABLE', 404);
      if (!create && (!match || !roomPattern.test(match[1]))) throw new RequestError('NOT_FOUND', 404);
      const methods = media ? !media[2] ? ['POST', 'DELETE'] : media[3] ? ['POST'] : ['PUT', 'GET', 'DELETE']
        : [match?.[2] === 'ws' ? 'GET' : 'POST'];
      if (!create && !methods.includes(request.method)) {
        throw new RequestError('METHOD_NOT_ALLOWED', 405);
      }
      const ip = request.headers.get('CF-Connecting-IP') ?? 'local';
      const limiter = create ? env.CREATE_LIMIT : !media && match![2] === 'join' ? env.JOIN_LIMIT : undefined;
      if (limiter && !(await limiter.limit({ key: ip })).success) throw new RequestError('RATE_LIMITED', 429);
      const roomId = create ? id() : match![1];
      if (create) url.pathname += '/' + roomId + '/create';
      const room = env.ROOMS.getByName(roomId);
      if (limiter) {
        const parsed = await body(request);
        const verifiedName = await admissionName(request, env).catch((error: unknown) => {
          if (error instanceof RequestError && error.status < 500) throw error;
          throw new RequestError('PROFILE_ADMISSION_UNAVAILABLE', 503);
        });
        if (verifiedName !== undefined) parsed.displayName = verifiedName;
        return room.fetch(new Request(url, { method: 'POST', body: JSON.stringify(parsed) }));
      }
      const forwarded = new Request(url, request);
      forwarded.headers.delete('Cookie');
      forwarded.headers.delete('X-Musii-Account');
      return room.fetch(forwarded);
    } catch (error) {
      return errorResponse(error);
    }
  },
  async scheduled(_event: ScheduledController, env: Env) {
    await cleanProfiles(env);
  },
} satisfies ExportedHandler<Env>;

export class JamRoom extends DurableObject<Env> {
  private serial = Promise.resolve();
  private chat = new RoomChat(this.ctx.storage);
  private media = new RoomMedia(this.ctx.storage, this.env);
  private reactionUse = new Map<string, number[]>();
  private typingUse = new Map<string, number[]>();

  protected now() { return Date.now(); }

  private ordered<T>(operation: () => Promise<T>): Promise<T> {
    const result = this.serial.then(operation);
    this.serial = result.then(() => {}, () => {});
    return result;
  }

  private async commit(state: State, now?: number, activities: ActivityDraft[] = []) {
    if (!isTerminal(state) && state.currentTrack && !state.reactionRoundId) {
      state.reactionRoundId = id();
    }
    // Store the next alarm and its source state in the same storage transaction.
    const committed = await this.ctx.storage.transaction(async (tx) => {
      let entries: ChatActivity[] = [];
      if (isTerminal(state)) this.chat.clear();
      else if (now !== undefined) {
        this.chat.clean(now);
        entries = this.chat.addActivities(activities, now);
      }
      const reactions = this.ctx.storage.kv.get<RoomReactions>('songReactions');
      if (reactions) {
        if (isTerminal(state) || reactions.roundId !== state.reactionRoundId) {
          this.ctx.storage.kv.delete('songReactions');
        } else {
          const selections = reactions.selections.filter((item) => state.members.some((m) => m.memberId === item.memberId));
          if (selections.length !== reactions.selections.length) {
            this.ctx.storage.kv.put('songReactions', { ...reactions, selections });
          }
        }
      }
      this.media.prepareRoom(state, now ?? this.now());
      await tx.put('room', state);
      await tx.setAlarm(Math.min(deadline(state), this.chat.deadline, this.media.deadline));
      return entries;
    });
    for (const usage of [this.reactionUse, this.typingUse]) {
      for (const memberId of usage.keys()) {
        if (isTerminal(state) || !state.members.some((item) => item.memberId === memberId)) usage.delete(memberId);
      }
    }
    if (!isTerminal(state) && committed.length) {
      this.broadcastChat(state, committed.map((activity) => ({ type: 'chat_activity', activity })));
    }
  }

  private broadcastChat(room: Room, events: ChatEvent[]) {
    const activeSockets = new Map(room.members.map((item) => [item.memberId, item.socketId]));
    for (const socket of this.ctx.getWebSockets()) {
      const current = socket.deserializeAttachment() as SocketAttachment;
      if (!current.chat || activeSockets.get(current.memberId) !== current.socketId) continue;
      for (const event of events) {
        if (event.type === 'chat_activity' && !current.chatActivity) continue;
        if (event.type === 'chat_typing') {
          if (current.chatTyping && current.memberId !== event.memberId) send(socket, event);
          continue;
        }
        if (!send(socket, projectChat(event, this.chatCapabilities(current)))) {
          close(socket, 'CHAT_DELIVERY_INTERRUPTED');
          break;
        }
      }
    }
  }

  private chatCapabilities(attachment: SocketAttachment) {
    return {
      images: attachment.chatImages === true && imagesEnabled(this.env),
      songs: attachment.chatSongs === true,
      moments: attachment.chatSongMoments === true,
    };
  }

  private publish(state: State, removedId?: string, sleepDepartures?: ReadonlySet<string>) {
    for (const socket of this.ctx.getWebSockets()) {
      const attachment = socket.deserializeAttachment() as SocketAttachment;
      if (isTerminal(state)) {
        send(socket, { type: 'room_ended', reason: state.reason });
        close(socket, state.reason);
      } else {
        const member = state.members.find((m) => m.memberId === attachment.memberId && m.socketId === attachment.socketId);
        if (member) {
          send(socket, this.socketSnapshot(state, member, attachment));
          this.sendProfiles(socket, state, attachment);
        } else {
          if (sleepDepartures?.has(attachment.memberId)) {
            send(socket, { type: 'room_ended', reason: 'SLEEP_TIMER_EXPIRED' });
            close(socket, 'SLEEP_TIMER_EXPIRED');
            continue;
          }
          if (attachment.memberId === removedId) send(socket, { type: 'room_ended', reason: 'REMOVED' });
          close(socket, 'MEMBERSHIP_REPLACED');
        }
      }
    }
  }

  private sendProfiles(socket: WebSocket, room: Room, attachment: SocketAttachment) {
    const version = room.profileVersion ?? 0;
    if (!attachment.musiiProfiles || attachment.profileVersion === version) return;
    if (send(socket, {
      type: 'musii_profiles', version,
      members: room.members.map(({ memberId, displayName, profile }) => ({
        memberId, displayName, ...(profile && !('deleted' in profile) ? { profile } : {}),
      })),
    })) {
      socket.serializeAttachment({ ...attachment, profileVersion: version });
    }
  }

  private socketSnapshot(room: Room, member: Member, attachment: SocketAttachment) {
    const reactions = attachment.songReactions ? this.ctx.storage.kv.get<RoomReactions>('songReactions') ?? null : undefined;
    const view = snapshot(room, member.memberId, member.songTurn, attachment.sleepTimer, attachment.largeQueue, reactions);
    if (attachment.chatTyping) view.chatTyping = true;
    if (attachment.chatImages && imagesEnabled(this.env)) view.chatImages = true;
    if (attachment.chatSongs) view.chatSongs = true;
    if (attachment.chatSongMoments) view.chatSongMoments = true;
    if (attachment.momentPlaybackOffsets) view.momentPlaybackOffsets = true;
    return view;
  }

  private async reconcile(now: number, alarm = false): Promise<State | undefined> {
    const stored = await this.ctx.storage.get<State>('room');
    if (!stored) return;
    if (deadline(stored) > now) {
      if (this.chat.deadline <= now || alarm) {
        await this.ctx.storage.transaction(async (tx) => {
          this.chat.clean(now);
          await tx.setAlarm(Math.min(deadline(stored), this.chat.deadline, this.media.deadline));
        });
      }
      return stored;
    }
    if (isTerminal(stored)) {
      if (this.media.deadline === Infinity) {
        await this.ctx.storage.deleteAll();
        await this.ctx.storage.deleteAlarm();
      } else {
        // Retain the cleanup journal independently of the terminal marker.
        await this.ctx.storage.delete('room');
        await this.ctx.storage.setAlarm(this.media.deadline);
      }
      return;
    }
    const previousRevision = stored.revision;
    const sleepDepartures = new Set<string>();
    const activities: ActivityDraft[] = [];
    const next = advance(stored, now, sleepDepartures, activities);
    await this.commit(next, now, activities);
    if (isTerminal(next) || next.revision !== previousRevision) this.publish(next, undefined, sleepDepartures);
    return next;
  }

  private async scheduleMedia() {
    const state = this.ctx.storage.kv.get<State>('room');
    const next = Math.min(state ? deadline(state) : Infinity, this.chat.deadline, this.media.deadline);
    if (Number.isFinite(next)) await this.ctx.storage.setAlarm(next);
    else await this.ctx.storage.deleteAlarm();
  }

  protected async deleteMedia(keys: string[]) {
    const bucket = this.env.JAM_MEDIA_BUCKET;
    if (!bucket) throw new Error('Media binding unavailable');
    await bucket.delete(keys);
  }

  async alarm(): Promise<void> {
    const rows = await this.ordered(async () => {
      await this.reconcile(this.now(), true);
      const claimed = this.media.claimCleanup(this.now());
      await this.scheduleMedia();
      return claimed;
    });
    if (!rows.length) return;
    try {
      await this.deleteMedia(rows.map(mediaKey));
    } catch {
      // The claim already persisted the retry deadline.
      console.warn('Jam media cleanup will retry', { count: rows.length });
      return;
    }
    await this.ordered(async () => {
      this.media.deleted(rows);
      await this.scheduleMedia();
    });
  }

  private async mediaMember(request: Request) {
    const room = await this.reconcile(this.now());
    if (!room || isTerminal(room)) throw new RequestError('ROOM_ENDED', 410);
    const { sender } = await this.authenticate(request, room);
    if (request.headers.get('X-Jam-Instance') !== room.clockEpoch) throw new RequestError('MEDIA_NOT_FOUND', 404);
    return { room, sender, now: this.now() };
  }

  private async mediaRequest(request: Request, mediaId?: string, finalize?: string): Promise<Response> {
    const bucket = this.env.JAM_MEDIA_BUCKET;
    if (!bucket || !imagesEnabled(this.env)) throw new RequestError('MEDIA_UNAVAILABLE', 404);
    if (!mediaId) {
      const data = await body(request);
      if (!chatClientId(data.clientId)) throw new RequestError('CHAT_INVALID_ID');
      const client = data.clientId;
      const cancel = request.method === 'DELETE';
      const bytes = cancel ? 0 : reservationBytes(data.bytes);
      return this.ordered(async () => {
        const { room, sender, now } = await this.mediaMember(request);
        if (cancel) {
          await this.ctx.storage.setAlarm(Math.min(now, deadline(room), this.chat.deadline, this.media.deadline));
          this.media.cancelClient(room.clockEpoch, sender.memberId, client, now);
          return json({ cancelled: true });
        }
        // Arm before creating a row; a crash can only leave an early alarm.
        if (now + reservationMs < Math.min(deadline(room), this.chat.deadline, this.media.deadline)) {
          await this.ctx.storage.setAlarm(now + reservationMs);
        }
        return json(this.media.reserve(room.clockEpoch, sender.memberId, client, bytes, now));
      });
    }
    if (finalize) {
      const data = await body(request);
      const caption = chatBody(data.caption ?? '', true);
      const { replyTo } = data;
      if (replyTo !== undefined && (typeof replyTo !== 'number' || !Number.isSafeInteger(replyTo) || replyTo < 1)) {
        throw new RequestError('CHAT_INVALID_QUOTE');
      }
      return this.ordered(async () => {
        const { room, sender, now } = await this.mediaMember(request);
        const row = this.media.own(room.clockEpoch, mediaId, sender.memberId, now);
        if (row.status === 'accepted') return json({ sequence: Number(row.result) });
        if (row.status !== 'uploaded') throw new RequestError('MEDIA_NOT_UPLOADED', 409);
        const image = { id: mediaId, mime: row.mime, width: row.width, height: row.height, size: row.size, expiresAt: now + chatRetentionMs };
        const result = await this.chat.accept(sender, row.client, caption, now, Math.min(deadline(room), this.media.deadline),
          { replyTo, attachment: { media: image }, onInsert: (message) => this.media.accept(image, message.sequence) });
        if ('error' in result) throw new RequestError(result.error, result.retryAt ? 429 : 409);
        if (!result.duplicate) this.broadcastChat(room, [{ type: 'chat_message', message: result.message }]);
        return json({ sequence: result.message.sequence });
      });
    }
    if (request.method === 'DELETE') {
      return this.ordered(async () => {
        const { room, sender, now } = await this.mediaMember(request);
        const row = this.media.own(room.clockEpoch, mediaId, sender.memberId, now);
        await this.ctx.storage.setAlarm(Math.min(now, deadline(room), this.chat.deadline, this.media.deadline));
        this.media.cancel(row, now);
        return json({ cancelled: true });
      });
    }
    if (request.method === 'GET') {
      const authorize = async () => {
        const { room, sender, now } = await this.mediaMember(request);
        const row = this.media.get(room.clockEpoch, mediaId);
        if (!row || row.result === null) throw new RequestError('MEDIA_NOT_FOUND', 404);
        if (row.status !== 'accepted' || row.deadline <= now) throw new RequestError('MEDIA_EXPIRED', 410);
        return { row, member: sender.memberId };
      };
      const { row, member } = await this.ordered(async () => {
        const authorized = await authorize();
        const count = this.media.reading.get(authorized.member) ?? 0;
        if (count >= 4) throw new RequestError('MEDIA_BUSY', 429);
        this.media.reading.set(authorized.member, count + 1);
        return authorized;
      });
      try {
        const object = await bucket.get(mediaKey(row));
        if (!object || object.size !== row.size) throw new RequestError('MEDIA_NOT_FOUND', 404);
        const bytes = await object.arrayBuffer();
        await this.ordered(authorize);
        return new Response(bytes, { headers: {
          'Content-Type': row.mime, 'Content-Length': String(row.size), 'Cache-Control': 'private, no-store',
          'X-Content-Type-Options': 'nosniff', 'X-Robots-Tag': 'noindex, noarchive',
          'Cross-Origin-Resource-Policy': 'same-origin',
        } });
      } finally {
        const count = this.media.reading.get(member) ?? 1;
        if (count <= 1) this.media.reading.delete(member);
        else this.media.reading.set(member, count - 1);
      }
    }
    const row = await this.ordered(async () => {
      const { room, sender, now } = await this.mediaMember(request);
      const row = this.media.own(room.clockEpoch, mediaId, sender.memberId, now);
      if (row.status !== 'reserved') return row;
      if (this.media.writing.has(row.id) || this.media.writing.size >= 8 || row.holdUntil > now) {
        throw new RequestError('MEDIA_BUSY', 409);
      }
      this.media.writing.add(row.id);
      return row;
    });
    if (row.status !== 'reserved') return json({ uploaded: true });
    let writing = false;
    let writeSettled = false;
    let rejected = false;
    try {
      const declared = request.headers.get('Content-Length');
      if (declared !== null && Number(declared) > row.bytes) throw new RequestError('MEDIA_TOO_LARGE', 413);
      const input = await readBounded(request.body, row.bytes, AbortSignal.timeout(30_000));
      if (input.length !== row.bytes) throw new RequestError('MEDIA_LENGTH_MISMATCH', 422);
      const validated = validateUpload(input, request.headers.get('Content-Type') ?? '');
      const hash = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', validated.bytes)),
        (byte) => byte.toString(16).padStart(2, '0')).join('');
      await this.ordered(async () => {
        const { room, sender, now } = await this.mediaMember(request);
        const current = this.media.own(room.clockEpoch, mediaId, sender.memberId, now);
        this.media.startWrite(current, now);
        writing = true;
      });
      const key = mediaKey(row);
      const object = await bucket.put(key, validated.bytes, {
        onlyIf: new Headers({ 'If-None-Match': '*' }), customMetadata: { hash },
      });
      writeSettled = true;
      if (!object && (await bucket.head(key))?.customMetadata?.hash !== hash) {
        throw new RequestError('MEDIA_ID_REUSED', 409);
      }
      await this.ordered(async () => {
        const { room, sender, now } = await this.mediaMember(request);
        this.media.own(room.clockEpoch, mediaId, sender.memberId, now);
        this.media.finishWrite(mediaId, validated);
        await this.scheduleMedia();
      });
      return json({ uploaded: true });
    } catch (error) {
      rejected = error instanceof RequestError && [413, 422].includes(error.status);
      if (error instanceof RequestError && error.code === 'MESSAGE_TOO_LARGE') throw new RequestError('MEDIA_TOO_LARGE', 413);
      throw error;
    } finally {
      this.media.writing.delete(mediaId);
      if (writing || rejected) {
        await this.ordered(async () => {
          if (writeSettled) this.media.finishWrite(mediaId);
          const current = this.media.get(row.epoch, mediaId);
          if (rejected && current?.status === 'reserved') this.media.cancel(current, this.now());
          await this.scheduleMedia();
        });
      }
    }
  }

  private async create(request: Request, roomId: string, now: number) {
    const data = await body(request);
    const name = displayName(data.displayName);
    const position = data.positionMs === undefined ? 0 : whole(data.positionMs);
    const initialPlaying = data.initialPlaying ?? false;
    const initialQueue = data.initialQueue ?? [];
    if (typeof initialPlaying !== 'boolean' || !Array.isArray(initialQueue) || initialQueue.length > maxQueueEntries) {
      throw new RequestError('INVALID_REQUEST');
    }
    const credential = id(32);
    const host = member('host', name, await digest(credential), now);
    const initial = data.initialTrack == null ? null : attributedEntry(track(data.initialTrack), host);
    const room: Room = {
      roomId, clockEpoch: id(), revision: 1, playbackRevision: initial ? 1 : 0,
      createdAt: now, activityAt: now,
      invite: null, songTurn: null,
      members: [host], active: initial ? anchor(initial, position, now, initialPlaying && position < initial.durationMs) : null,
      currentTrack: initial, pending: null, natural: false, queue: [], outcomes: [],
    };
    if (initialQueue.length) addCollection(room, host, initialQueue.map(track), false, now);
    const secret = await this.issueInvite(host, credential, now);
    await this.commit(room);
    return json({
      roomId, memberId: host.memberId, credential, snapshot: snapshot(room, host.memberId),
      inviteUrl: this.inviteUrl(request, room, secret),
    }, 201);
  }

  private inviteUrl(request: Request, room: Room, secret: string): string {
    return new URL('/join#room=' + room.roomId + '&invite=' + secret, request.url).href;
  }

  private async inviteSecret(credential: string, nonce: string): Promise<string> {
    // Recreate a member's link from their bearer credential without storing the link itself.
    const key = await crypto.subtle.importKey('raw', encoder.encode(credential), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
    const secret = await crypto.subtle.sign('HMAC', key, encoder.encode('musii-jam-invite:' + nonce));
    return btoa(String.fromCharCode(...new Uint8Array(secret)))
      .replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
  }

  private async issueInvite(sender: Member, credential: string, now: number): Promise<string> {
    const nonce = id();
    const secret = await this.inviteSecret(credential, nonce);
    sender.invite = { hash: await digest(secret), expires: now + idleMs, nonce };
    return secret;
  }

  private async shareInvite(request: Request, room: Room, sender: Member, credential: string, now: number, rotate: boolean) {
    if (room.members.length >= maxMembers) throw new RequestError('ROOM_FULL', 409);
    let secret: string;
    if (!rotate && sender.invite?.nonce) {
      secret = await this.inviteSecret(credential, sender.invite.nonce);
    } else {
      if (rotate) {
        if (sender.role === 'host') room.invite = null;
        delete sender.legacyInvite;
        bumpInviteVersion(room, sender);
        room.revision++;
      } else if (sender.invite) {
        // Already shared links from older rooms only have a stored hash.
        sender.legacyInvite = sender.invite;
      }
      secret = await this.issueInvite(sender, credential, now);
      room.activityAt = now;
      await this.commit(room);
      if (rotate) this.publish(room);
    }
    return json({
      inviteUrl: this.inviteUrl(request, room, secret),
      inviteVersion: inviteVersion(room, sender),
      inviteTtlMs: sender.invite!.expires - now,
    });
  }

  private async sharePermanentInvite(request: Request, room: Room, reset: boolean) {
    if (!room.permanentInvite || reset) {
      const secret = id(32);
      room.permanentInvite = {
        secret, hash: await digest(secret), version: (room.permanentInvite?.version ?? 0) + 1,
      };
      room.revision++;
      await this.commit(room);
      this.publish(room);
    }
    return json({
      inviteUrl: this.inviteUrl(request, room, room.permanentInvite.secret),
      permanentInviteVersion: room.permanentInvite.version,
    });
  }

  private async join(request: Request, room: Room, now: number) {
    if (room.members.length >= maxMembers) throw new RequestError('ROOM_FULL', 409);
    const { displayName: rawName, invite } = await body(request);
    const name = displayName(rawName);
    if (typeof invite !== 'string' || !opaque.test(invite)) throw new RequestError('INVITE_EXPIRED', 410);
    const hashed = await digest(invite);
    const inviter = room.members.find((item) => item.invite && sameHash(item.invite.hash, hashed));
    if (inviter) {
      delete inviter.invite;
      bumpInviteVersion(room, inviter);
    } else {
      const legacyInviter = room.members.find((item) => item.legacyInvite && sameHash(item.legacyInvite.hash, hashed));
      if (legacyInviter) {
        delete legacyInviter.legacyInvite;
        bumpInviteVersion(room, legacyInviter);
      } else if (room.invite && sameHash(room.invite.hash, hashed)) {
        room.invite = null;
        bumpInviteVersion(room, room.members[0]);
      } else if (!room.permanentInvite || !sameHash(room.permanentInvite.hash, hashed)) {
        throw new RequestError('INVITE_EXPIRED', 410);
      }
    }
    const credential = id(32);
    const guest = member('guest', name, await digest(credential), now);
    room.members.push(guest);
    room.revision++;
    room.activityAt = now;
    await this.commit(room, now, [{ kind: 'presence', text: `${guest.displayName} joined the Jam` }]);
    this.publish(room);
    return json({ roomId: room.roomId, memberId: guest.memberId, credential, snapshot: snapshot(room, guest.memberId) });
  }

  private async authenticate(request: Request, room: Room) {
    const credential = request.headers.get('Authorization')?.match(/^Bearer ([\w-]{43})$/)?.[1];
    if (!credential) throw new RequestError('INVALID_CREDENTIAL', 401);
    const hash = await digest(credential);
    const found = room.members.find((item) => sameHash(item.hash, hash));
    if (!found) throw new RequestError('INVALID_CREDENTIAL', 401);
    return { sender: found, credential };
  }

  private async acceptSocket(request: Request, room: Room, now: number) {
    if (request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') throw new RequestError('UPGRADE_REQUIRED', 426);
    const origin = request.headers.get('Origin');
    if (origin !== null && origin !== new URL(request.url).origin) throw new RequestError('INVALID_ORIGIN', 403);
    const offered = request.headers.get('Sec-WebSocket-Protocol')?.split(',').map((part) => part.trim()) ?? [];
    const ticket = offered[1]?.match(/^ticket\.([\w-]{43})$/)?.[1];
    if (offered.length !== 2 || offered[0] !== protocol || !ticket) throw new RequestError('INVALID_TICKET', 401);
    const hashed = await digest(ticket);
    const found = room.members.find((m) => m.tickets.some((t) => t.expires > now && sameHash(t.hash, hashed)));
    const authorization = found?.tickets.find((t) => t.expires > now && sameHash(t.hash, hashed));
    if (!found || !authorization) throw new RequestError('INVALID_TICKET', 401);

    const { 0: client, 1: server } = new WebSocketPair();
    const supportsTurns = authorization.songTurn === true;
    const replacingSocket = found.socketId !== null;
    const presenceChanged = !replacingSocket || (found.songTurn === true) !== supportsTurns;
    found.tickets = found.tickets.filter((t) => !sameHash(t.hash, hashed) && t.expires > now);
    found.socketId = id();
    found.songTurn = supportsTurns;
    found.deadline = now + graceMs;
    if (presenceChanged) room.revision++;
    await this.commit(room);
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({
      memberId: found.memberId, socketId: found.socketId, sleepTimer: authorization.sleepTimer === true,
      largeQueue: authorization.largeQueue === true, songReactions: authorization.songReactions === true,
      musiiProfiles: authorization.musiiProfiles === true, chatTyping: authorization.chatTyping === true,
      chatImages: authorization.chatImages === true,
      chatSongs: authorization.chatSongs === true,
      chatSongMoments: authorization.chatSongMoments === true,
      momentPlaybackOffsets: authorization.momentPlaybackOffsets === true,
    } satisfies SocketAttachment);
    this.publish(room);
    if (replacingSocket) this.broadcastChat(room, [{ type: 'chat_typing', memberId: found.memberId, active: false }]);
    return new Response(null, {
      status: 101, webSocket: client, headers: { 'Sec-WebSocket-Protocol': protocol, 'Cache-Control': 'no-store' },
    });
  }

  private async syncProfile(room: Room, request: Request) {
    const { memberId, profile: rawProfile } = await body(request);
    const profile = rawProfile as RoomProfile;
    const sender = room.members.find((item) => item.memberId === memberId && item.accountId === profile.userId);
    if (!sender) throw new RequestError('MEMBER_NOT_FOUND', 404);
    if ((sender.profile?.profileRevision ?? 0) >= profile.profileRevision) return json({ synced: true });
    const name = 'deleted' in profile ? 'Former member' : profile.displayName;
    const nameChanged = name !== sender.displayName;
    sender.profile = profile;
    sender.displayName = name;
    room.profileVersion = (room.profileVersion ?? 0) + 1;
    if (nameChanged) room.revision++;
    await this.commit(room);
    for (const socket of this.ctx.getWebSockets()) {
      const attachment = socket.deserializeAttachment() as SocketAttachment;
      const member = room.members.find((item) => item.memberId === attachment.memberId && item.socketId === attachment.socketId);
      if (!member) continue;
      if (attachment.musiiProfiles) this.sendProfiles(socket, room, attachment);
      else if (nameChanged) send(socket, this.socketSnapshot(room, member, attachment));
    }
    return json({ synced: true });
  }

  fetch(request: Request): Promise<Response> {
    const [, , , , , action, mediaId, finalize] = new URL(request.url).pathname.split('/');
    if (action === 'media') return this.mediaRequest(request, mediaId, finalize).catch(errorResponse);
    return this.ordered(async () => {
      try {
        const [, , , , roomId, operation] = new URL(request.url).pathname.split('/');
        const now = this.now();
        const state = await this.reconcile(now);
        if (operation === 'create' && !state) return await this.create(request, roomId, now);
        if (!state) throw new RequestError('ROOM_ENDED', 410);
        if (isTerminal(state)) return json({ code: 'ROOM_ENDED', reason: state.reason }, 410);
        if (operation === 'join') return await this.join(request, state, now);
        if (operation === 'ws') return await this.acceptSocket(request, state, now);
        // Internal routes are reachable only through the Worker binding.
        if (operation === 'profile-sync') return await this.syncProfile(state, request);
        const { sender, credential } = await this.authenticate(request, state);
        if (operation === 'profile-proof') {
          const { claim, userId } = await body(request);
          if (typeof claim === 'string') {
            if (sender.accountId || (sender.profileClaim && !sameHash(sender.profileClaim, claim))) {
              throw new RequestError('MEMBERSHIP_ALREADY_CLAIMED', 409);
            }
            sender.profileClaim = claim;
            await this.commit(state);
          }
          if (typeof userId === 'string') {
            if (sender.accountId && sender.accountId !== userId) throw new RequestError('MEMBERSHIP_ALREADY_CLAIMED', 409);
            if (!sender.accountId) {
              sender.accountId = userId;
              await this.commit(state);
            }
          }
          return json({ memberId: sender.memberId, displayName: sender.displayName, expiresAt: state.createdAt + maxRoomMs });
        }
        if (operation === 'profile-avatar') {
          const { userId, avatarRevision } = await body(request);
          const allowed = state.members.some(({ profile }) => profile && !('deleted' in profile) &&
            profile.userId === userId && profile.avatarRevision === avatarRevision && profile.hasAvatar);
          if (!allowed) throw new RequestError('AVATAR_NOT_FOUND', 404);
          return json({ allowed: true });
        }
        if (operation === 'invite' || operation === 'rotate-invite') {
          return await this.shareInvite(request, state, sender, credential, now, operation === 'rotate-invite');
        }
        if (operation === 'permanent-invite' || operation === 'reset-permanent-invite') {
          const reset = operation === 'reset-permanent-invite';
          if (reset && sender.role !== 'host') throw new RequestError('HOST_ONLY', 403);
          return await this.sharePermanentInvite(request, state, reset);
        }
        if (operation === 'settings') {
          if (sender.role !== 'host') throw new RequestError('HOST_ONLY', 403);
          const { guestControls } = await body(request);
          if (typeof guestControls !== 'boolean') throw new RequestError('INVALID_REQUEST');
          if (guestControls !== (state.guestControls ?? false)) {
            const endedTurn = !guestControls && state.songTurn;
            setSongTurn(state, null);
            state.guestControls = guestControls;
            state.revision++;
            state.activityAt = now;
            const text = `${sender.displayName} ${guestControls ? 'enabled' : 'turned off'} guest playback controls`;
            await this.commit(state, now, [{ kind: 'settings', text: endedTurn ? `${text} and ended the Song Turn` : text }]);
          }
          this.publish(state);
          return json({ guestControls, revision: state.revision });
        }
        if (operation === 'remove') {
          if (sender.role !== 'host') throw new RequestError('HOST_ONLY', 403);
          const { memberId } = await body(request);
          const removed = state.members.find((item) => item.memberId === memberId && item.role === 'guest');
          if (!removed) throw new RequestError('GUEST_NOT_FOUND', 404);
          const activities: ActivityDraft[] = [];
          removeMembers(state, [removed], activities);
          // Temporary links may have been shared with the removed guest.
          state.invite = null;
          for (const item of state.members) {
            delete item.invite;
            delete item.legacyInvite;
            bumpInviteVersion(state, item);
          }
          state.activityAt = now;
          activities.push({ kind: 'presence', text: `${sender.displayName} removed ${removed.displayName} from the Jam` });
          await this.commit(state, now, activities);
          this.publish(state, removed.memberId);
          return json({ removed: true });
        }
        if (operation === 'socket-ticket') {
          const contentType = request.headers.get('Content-Type')?.split(';')[0];
          const capabilities = contentType === 'application/json' ? await body(request) : {};
          if (!takeRateSlot(sender.ticketUse, now, 10)) throw new RequestError('RATE_LIMITED', 429);
          const ticket = id(32);
          sender.tickets = sender.tickets.filter((item) => item.expires > now);
          sender.tickets.push({
            hash: await digest(ticket), expires: now + 30_000,
            songTurn: capabilities.songTurn === true, sleepTimer: capabilities.sleepTimer === true,
            largeQueue: capabilities.largeQueue === true, songReactions: capabilities.songReactions === true,
            musiiProfiles: capabilities.musiiProfiles === true && profilesEnabled(this.env),
            chatTyping: capabilities.chatTyping === true,
            chatImages: capabilities.chatImages === true && imagesEnabled(this.env),
            chatSongs: capabilities.chatSongs === true,
            chatSongMoments: capabilities.chatSongMoments === true,
            momentPlaybackOffsets: capabilities.momentPlaybackOffsets === true,
          });
          await this.commit(state);
          return json({ ticket });
        }
        if (operation === 'leave') {
          if (sender.role === 'host') {
            const terminal = end('HOST_LEFT', now);
            await this.commit(terminal);
            this.publish(terminal);
          } else {
            const activities: ActivityDraft[] = [];
            removeMembers(state, [sender], activities);
            state.activityAt = now;
            activities.push({ kind: 'presence', text: `${sender.displayName} left the Jam` });
            await this.commit(state, now, activities);
            this.publish(state);
          }
          return json({ left: true });
        }
        throw new RequestError('NOT_FOUND', 404);
      } catch (error) {
        return errorResponse(error);
      }
    });
  }

  private async handleChat(socket: WebSocket, state: Room, sender: Member, attachment: SocketAttachment,
                           data: Record<string, unknown>, now: number) {
    const clientId = chatClientId(data.clientId) ? data.clientId : undefined;
    const reject = (code: ChatErrorCode, retryAt?: number) =>
      send(socket, {
        type: 'chat_error', code, clientId,
        ...(retryAt === undefined ? {} : { retryAt, retryAfterMs: Math.max(0, retryAt - now) }),
      });
    const invalid = async (code: ChatErrorCode) => {
      if (!takeRateSlot(sender.commandUse, now, 60)) {
        reject('CHAT_REQUEST_LIMIT', sender.commandUse[0] + 60_000);
        return;
      }
      await this.commit(state);
      reject(code);
    };
    try {
      if (data.type === 'chat_sync') {
        const { after, activityAfter } = data;
        const validCursor = (value: unknown): value is number | undefined => value === undefined ||
          (typeof value === 'number' && Number.isSafeInteger(value) && value >= 0);
        if (!validCursor(after) || !validCursor(activityAfter)) {
          return await invalid('CHAT_INVALID_CURSOR');
        }
        if (attachment.chat) return;
        // The ordered path keeps acceptance and broadcasts behind the entire replay.
        let delivered = true;
        this.chat.replay(now, after, activityAfter, this.chatCapabilities(attachment), (event) => {
          delivered = delivered && send(socket, event);
        });
        if (!delivered) return close(socket, 'CHAT_REPLAY_INTERRUPTED');
        socket.serializeAttachment({ ...attachment, chat: true, chatActivity: activityAfter !== undefined });
        return;
      }
      if (!attachment.chat) return await invalid('CHAT_NOT_SYNCED');
      if (!clientId) return await invalid('CHAT_INVALID_ID');
      let song: Track | undefined;
      if (data.song !== undefined) {
        if (!attachment.chatSongs) return await invalid('CHAT_INVALID_SONG');
        try { song = track(data.song); } catch { return await invalid('CHAT_INVALID_SONG'); }
      }
      let moment: SongMoment | undefined;
      if (data.moment !== undefined) {
        if (!attachment.chatSongMoments || song) return await invalid('CHAT_INVALID_MOMENT');
        try {
          // An exact retry is checked before current metadata, which may have changed.
          moment = songMoment(data.moment);
        } catch { return await invalid('CHAT_INVALID_MOMENT'); }
      }
      let body: string;
      try { body = chatBody(data.body, song !== undefined || moment !== undefined); } catch { return await invalid('CHAT_INVALID_BODY'); }
      const { replyTo } = data;
      if (replyTo !== undefined && (typeof replyTo !== 'number' || !Number.isSafeInteger(replyTo) || replyTo < 1)) {
        return await invalid('CHAT_INVALID_QUOTE');
      }
      const result = await this.chat.accept(sender, clientId, body, now, deadline(state), {
        replyTo, attachment: moment ? { moment } : song ? { song } : undefined,
        validateMoment: moment ? () => {
          try { songMoment(moment, (videoId) => knownRoomTrack(state, videoId)?.durationMs); return true; }
          catch { return false; }
        } : undefined,
      });
      if ('error' in result) {
        if (result.error === 'CHAT_ID_REUSED' || result.error === 'CHAT_QUOTE_UNAVAILABLE' || result.error === 'CHAT_INVALID_MOMENT') {
          return await invalid(result.error);
        }
        reject(result.error, result.retryAt);
        return;
      }
      if (!result.duplicate) this.broadcastChat(state, [{ type: 'chat_message', message: result.message }]);
      send(socket, { type: 'chat_ack', clientId, sequence: result.message.sequence });
    } catch {
      reject('CHAT_TEMPORARY');
    }
  }

  private handleReaction(socket: WebSocket, room: Room, sender: Member, data: Record<string, unknown>,
                         commandId: string, reject: (code: string) => void) {
    const { reaction, expectedVersion } = data;
    if ((reaction !== null && !isSongReaction(reaction)) || typeof expectedVersion !== 'number' ||
        !Number.isSafeInteger(expectedVersion) || expectedVersion < 0) return reject('REACTION_INVALID');
    const roundId = room.reactionRoundId;
    const entryId = room.currentTrack?.entryId;
    if (!roundId || !entryId || data.roundId !== roundId || data.entryId !== entryId ||
        playbackView(room, sender.memberId).reactionRoundId !== roundId) return reject('REACTION_STALE_ROUND');

    const reactions = this.ctx.storage.kv.get<RoomReactions>('songReactions') ?? { roundId, selections: [] };
    const own = reactions.selections.find((item) => item.memberId === sender.memberId);
    if (own?.commandId === commandId) {
      if (own.version !== expectedVersion + 1 || own.reaction !== reaction) return reject('REACTION_INVALID');
      send(socket, { type: 'song_reaction_state', commandId, ...reactionView(roundId, entryId, sender.memberId, reactions) });
      return;
    }
    if ((own?.version ?? 0) !== expectedVersion) {
      send(socket, {
        type: 'song_reaction_error', commandId, code: 'REACTION_STALE_VERSION',
        state: reactionView(roundId, entryId, sender.memberId, reactions),
      });
      return;
    }
    const changed = (own?.reaction ?? null) !== reaction;
    const selection = { memberId: sender.memberId, reaction, version: expectedVersion + 1, commandId };
    if (own) Object.assign(own, selection);
    else reactions.selections.push(selection);
    this.ctx.storage.kv.put('songReactions', reactions);
    const counts = reactionCounts(reactions);
    send(socket, {
      type: 'song_reaction_state', commandId, ...reactionView(roundId, entryId, sender.memberId, reactions, counts),
      ...(changed ? { change: { memberId: sender.memberId, displayName: sender.displayName, reaction } } : {}),
    });
    if (!changed) return;
    for (const peer of this.ctx.getWebSockets()) {
      const attachment = peer.deserializeAttachment() as SocketAttachment;
      if (!attachment.songReactions || attachment.socketId === sender.socketId ||
          !room.members.some((m) => m.memberId === attachment.memberId && m.socketId === attachment.socketId) ||
          playbackView(room, attachment.memberId).reactionRoundId !== roundId) continue;
      send(peer, {
        type: 'song_reaction_state', ...reactionView(roundId, entryId, attachment.memberId, reactions, counts),
        change: { memberId: sender.memberId, displayName: sender.displayName, reaction },
      });
    }
  }

  webSocketMessage(socket: WebSocket, message: string | ArrayBuffer) {
    const received = this.now();
    const initialAttachment = socket.deserializeAttachment() as SocketAttachment;
    const maxBytes = initialAttachment.largeQueue ? maxCollectionMessageBytes : maxMessageBytes;
    const bytes = typeof message === 'string' && message.length <= maxBytes ? encoder.encode(message).length : Infinity;
    if (typeof message !== 'string' || bytes > maxBytes) {
      socket.close(1009, 'MESSAGE_TOO_LARGE');
      return;
    }
    let data: Record<string, unknown>;
    try { data = object(JSON.parse(message)); } catch {
      if (bytes > maxMessageBytes) socket.close(1009, 'MESSAGE_TOO_LARGE');
      return;
    }
    if (bytes > maxMessageBytes && (data.type !== 'command' || !isCollectionAction(data.action))) {
      socket.close(1009, 'MESSAGE_TOO_LARGE');
      return;
    }
    const { memberId } = initialAttachment;
    const typing = data.type === 'chat_typing';
    const typingActive = data.active;
    if (typing) {
      if (!initialAttachment.chatTyping || !initialAttachment.chat || typeof typingActive !== 'boolean') return;
      const recent = this.typingUse.get(memberId) ?? [];
      while (recent.length && recent[0] <= received - 3000) recent.shift();
      if (recent.length >= 8) return;
      recent.push(received);
      this.typingUse.set(memberId, recent);
    }
    const reacting = data.type === 'song_react';
    const commandId = chatClientId(data.commandId) ? data.commandId : undefined;
    const rejectReaction = (code: string) => {
      if (reacting && commandId) send(socket, { type: 'song_reaction_error', commandId, code });
    };
    if (reacting) {
      if (!initialAttachment.songReactions || !commandId) return;
      // Drop bursts before they enter the room's playback and storage work.
      const recent = this.reactionUse.get(memberId) ?? [];
      while (recent.length && recent[0] <= received - 3000) recent.shift();
      if (recent.length >= 12) return rejectReaction('REACTION_RATE_LIMITED');
      recent.push(received);
      this.reactionUse.set(memberId, recent);
    }
    return this.ordered(async () => {
      const chatting = data.type === 'chat_sync' || data.type === 'chat_send';
      const chatRejection = (code: ChatErrorCode) => {
        if (chatting) send(socket, {
          type: 'chat_error', code, clientId: chatClientId(data.clientId) ? data.clientId : undefined,
        });
      };
      let state: State | undefined;
      try {
        state = await this.reconcile(this.now());
      } catch (error) {
        if (typing) return;
        if (reacting) return rejectReaction('REACTION_TEMPORARY');
        if (!chatting) throw error;
        chatRejection('CHAT_TEMPORARY');
        return;
      }
      if (!state || isTerminal(state)) {
        chatRejection('CHAT_ROOM_ENDED');
        rejectReaction('REACTION_ROOM_ENDED');
        close(socket, 'ROOM_ENDED');
        return;
      }
      const attachment = socket.deserializeAttachment() as SocketAttachment;
      const { socketId } = attachment;
      const sender = state.members.find((m) => m.memberId === memberId && m.socketId === socketId);
      if (!sender) {
        chatRejection('CHAT_MEMBERSHIP');
        rejectReaction('REACTION_MEMBERSHIP');
        return;
      }
      if (typing && typeof typingActive === 'boolean') {
        this.broadcastChat(state, [{ type: 'chat_typing', memberId, active: typingActive }]);
        return;
      }
      if (reacting && commandId) {
        try { this.handleReaction(socket, state, sender, data, commandId, rejectReaction); }
        catch { rejectReaction('REACTION_TEMPORARY'); }
        return;
      }
      const now = this.now();
      if (chatting) return this.handleChat(socket, state, sender, attachment, data, now);
      if (data.type === 'clock_ping' && typeof data.probeId === 'string' && /^[\w-]{1,64}$/.test(data.probeId)) {
        const active = snapshot(state, memberId).active;
        const position = data.positionMs;
        if (active && active.entryId === data.entryId && data.transitionId === active.transitionId &&
            typeof position === 'number' && Number.isSafeInteger(position) && position >= 0 && position <= 7_200_000) {
          socket.serializeAttachment({
            ...attachment,
            drift: { entryId: active.entryId, deltaMs: project(active, received) - position, sampledAt: received },
          } satisfies SocketAttachment);
        }
        if (sender.deadline <= now + graceMs - 20_000) {
          sender.deadline = now + graceMs;
          await this.commit(state);
        }
        send(socket, {
          type: 'clock_pong', probeId: data.probeId, clockEpoch: state.clockEpoch,
          serverReceivedAtMs: received, serverSentAtMs: this.now(),
        });
        return;
      }
      if (data.type === 'playback_diagnostic') {
        const active = state.active;
        const measured = data.durationMs;
        if (sender.role !== 'guest' || !active || data.entryId !== active.entryId ||
            attachment.reportedEntry === active.entryId || typeof measured !== 'number' ||
            !Number.isSafeInteger(measured) || measured <= 0 || measured > 7_200_000) return;
        const deltaMs = measured - active.durationMs;
        if (Math.abs(deltaMs) <= 3000) return;
        socket.serializeAttachment({ ...attachment, reportedEntry: active.entryId });
        const hostSocketId = state.members[0].socketId;
        for (const peer of this.ctx.getWebSockets()) {
          if ((peer.deserializeAttachment() as SocketAttachment).socketId === hostSocketId) {
            send(peer, { type: 'playback_diagnostic', entryId: active.entryId, deltaMs });
          }
        }
        return;
      }
      if (data.type !== 'command' || typeof data.commandId !== 'string' || !/^[\w-]{1,64}$/.test(data.commandId)) return;
      const oldRevision = state.revision;
      const activities: ActivityDraft[] = [];
      let ack: Ack;
      let allowed = false;
      try {
        const parsed = command(data, attachment.largeQueue);
        if (parsed.action === 'songMoment' && !attachment.momentPlaybackOffsets) throw new RequestError('INVALID_COMMAND');
        // Track changes are coalesced for listeners even in a long burst.
        allowed = hasCommandOutcome(state, sender, parsed.commandId, now) ||
          coalescesTrackChange(parsed.action) && (sender.role === 'host' || state.guestControls === true) ||
          takeRateSlot(sender.commandUse, now, 60);
        if (!allowed) throw new RequestError('RATE_LIMITED', 429);
        // Keep collection retries idempotent without storing whole track lists in the room record.
        const payload = isCollectionAction(parsed.action)
          ? 'sha256:' + await digest(JSON.stringify(parsed)) : undefined;
        ack = commandOutcome(state, sender, parsed, now, payload, activities,
          (sequence) => this.chat.findMoment(sequence, now));
      } catch (error) {
        if (!(error instanceof RequestError)) throw error;
        ack = {
          type: 'command_ack', commandId: data.commandId, accepted: false, code: error.code,
          revision: state.revision, playbackRevision: state.playbackRevision,
        };
      }
      if (allowed) await this.commit(state, activities.length ? now : undefined, activities);
      if (oldRevision !== state.revision) this.publish(state);
      send(socket, ack);
      if (ack.code === 'STALE_PLAYBACK' || ack.code === 'STALE_QUEUE' || ack.code === 'HOST_ONLY' ||
          (isTurnAction(data.action) && !ack.accepted)) {
        send(socket, this.socketSnapshot(state, sender, attachment));
      }
    });
  }

  webSocketError(socket: WebSocket) { return this.disconnect(socket); }

  webSocketClose(socket: WebSocket) { return this.disconnect(socket); }

  private disconnect(socket: WebSocket) {
    return this.ordered(async () => {
      const now = this.now();
      const state = await this.reconcile(now);
      if (!state || isTerminal(state)) return;
      const { memberId, socketId } = socket.deserializeAttachment() as SocketAttachment;
      const sender = state.members.find((m) => m.memberId === memberId && m.socketId === socketId);
      if (!sender) return;
      sender.socketId = null;
      sender.deadline = now + graceMs;
      state.revision++;
      await this.commit(state);
      this.publish(state);
      this.broadcastChat(state, [{ type: 'chat_typing', memberId, active: false }]);
    });
  }
}
