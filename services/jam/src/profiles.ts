import { maxAvatarBytes, readBounded } from './avatar';
import { passwordInput } from './passwords';
import { computeValue, type ProfileCompute } from './profile-compute';
import { type PublicProfile, type RoomProfile, digest, encoder, displayName, id, maxRoomMs, object, opaque, RequestError, roomPattern, sameHash } from './protocol';

export interface ProfileBindings {
  ACCOUNT_DB?: D1Database;
  PROFILE_AVATARS?: R2Bucket;
  PROFILE_COMPUTE?: DurableObjectNamespace<ProfileCompute>;
  PROFILE_LIMIT?: RateLimit;
  PROFILE_AUTH_LIMIT?: RateLimit;
  MUSII_PROFILES?: string;
  ROOMS: Pick<DurableObjectNamespace, 'getByName'>;
}

type User = {
  id: string;
  username: string;
  display_name: string;
  avatar_key: string | null;
  avatar_revision: number;
  revision: number;
  created_at: number;
  updated_at: number;
  username_changed_at: number | null;
  deleted_at: number | null;
  verifier: string | null;
  session_hash: string;
  expires_at: number;
};
type RoomLink = { room_id: string; member_id: string; user_id: string };
const day = 86_400_000;
const sessionMs = 180 * day;
const recoveryMs = 2 * day;
const cookiePath = '/';
const prefix = '/api/v1/profiles';
const now = () => Date.now();
const reserved = new Set(['admin', 'administrator', 'musii', 'support', 'system', 'moderator', 'staff', 'root', 'official']);
const activeSession = 'EXISTS (SELECT 1 FROM sessions WHERE hash = ? AND user_id = users.id AND expires_at > ?)';
const profileSelect = 'SELECT u.*, p.verifier FROM users u LEFT JOIN passwords p ON p.user_id = u.id';
const db = (env: ProfileBindings) => env.ACCOUNT_DB!;
export const profilesEnabled = (env: ProfileBindings) =>
  env.MUSII_PROFILES === 'enabled' &&
    !!(env.ACCOUNT_DB && env.PROFILE_AVATARS && env.PROFILE_COMPUTE && env.PROFILE_LIMIT && env.PROFILE_AUTH_LIMIT);

function compute(env: ProfileBindings, key: string) {
  // Spread expensive operations across a small number of internal objects.
  const shard = [...key].reduce((value, char) => (value * 31 + char.charCodeAt(0)) % 16, 0);
  return env.PROFILE_COMPUTE!.getByName(String(shard));
}

export function validProfileName(value: unknown) {
  const name = displayName(typeof value === 'string' ? value.trim() : value);
  // Keep joiners and script shaping controls that are needed in real names.
  if (/[\p{Cf}\p{Cs}\p{Zl}\p{Zp}]/u.test(name.replace(/[\u200c\u200d]/g, '')) ||
      !/[^\p{White_Space}\p{Cf}\p{M}]/u.test(name)) throw new RequestError('INVALID_NAME');
  return name;
}

function username(value: unknown) {
  if (typeof value !== 'string') throw new RequestError('INVALID_USERNAME');
  const name = value.trim().replace(/^@/, '').toLowerCase();
  if (!/^[a-z0-9_]{3,24}$/.test(name) || reserved.has(name)) throw new RequestError('INVALID_USERNAME');
  return name;
}
function publicProfile(user: User): PublicProfile {
  return {
    userId: user.id, displayName: user.display_name, username: user.username,
    hasAvatar: user.avatar_key !== null, avatarRevision: user.avatar_revision, profileRevision: user.revision,
  };
}
function accountProfile(user: User) {
  return { ...publicProfile(user), hasPassword: !!user.verifier };
}
function roomProfile(user: User): RoomProfile {
  return user.deleted_at === null ? publicProfile(user) : { userId: user.id, profileRevision: user.revision, deleted: true };
}
function json(value: unknown, status = 200) {
  return Response.json(value, { status, headers: { 'Cache-Control': 'no-store' } });
}
async function input(request: Request) {
  if (request.headers.get('Content-Type')?.split(';')[0] !== 'application/json') throw new RequestError('INVALID_REQUEST');
  const bytes = await readBounded(request.body, 4096);
  try {
    return object(JSON.parse(new TextDecoder('utf-8', { fatal: true, ignoreBOM: false }).decode(bytes)));
  } catch {
    throw new RequestError('INVALID_REQUEST');
  }
}

function isHttps(request: Request) {
  const url = new URL(request.url);
  if (url.protocol === 'https:') return true;
  if (url.protocol !== 'http:' || !['localhost', '127.0.0.1', '[::1]'].includes(url.hostname)) {
    throw new RequestError('HTTPS_REQUIRED', 403);
  }
  return false;
}
function cookieName(request: Request, key: string) {
  return (isHttps(request) ? '__Host-' : '') + 'musii_' + key;
}
function getCookie(request: Request, key: string) {
  const name = cookieName(request, key);
  const matches = request.headers.get('Cookie')?.split(';').map((item) => item.trim()).filter((item) => item.startsWith(name + '='));
  if (matches?.length !== 1) return undefined;
  const value = matches[0].slice(name.length + 1);
  return opaque.test(value) ? value : undefined;
}
function cookie(response: Response, request: Request, key: string, value = '', maxAge = 0) {
  response.headers.append('Set-Cookie', `${cookieName(request, key)}=${value}; Max-Age=${maxAge}; Path=${cookiePath}; HttpOnly; SameSite=Strict${isHttps(request) ? '; Secure' : ''}`);
}
function browserRequest(request: Request) {
  if (request.headers.get('X-Musii-Profile') !== '1') return false;
  const origin = request.headers.get('Origin');
  if (origin !== null && origin !== new URL(request.url).origin) throw new RequestError('INVALID_ORIGIN', 403);
  if (request.method !== 'GET' && origin === null) throw new RequestError('INVALID_ORIGIN', 403);
  return true;
}
function bearer(request: Request) {
  return request.headers.get('Authorization')?.match(/^Bearer ([\w-]{43})$/)?.[1];
}
async function authenticated(env: ProfileBindings, token?: string) {
  if (!token) throw new RequestError('SIGN_IN_REQUIRED', 401);
  return bySessionHash(env, await digest(token));
}

export async function admissionName(request: Request, env: ProfileBindings) {
  if (!profilesEnabled(env)) return undefined;
  const native = request.headers.get('X-Musii-Account');
  if (native === null && !request.headers.has('X-Musii-Profile')) return undefined;
  isHttps(request);
  const browser = browserRequest(request);
  const token = browser ? getCookie(request, 'session') : native;
  if (!token && browser) throw new RequestError('SIGN_IN_REQUIRED', 401);
  return (await authenticated(env, token && opaque.test(token) ? token : undefined)).display_name;
}

function issue(request: Request, browser: boolean, user: User, token: string, status = 200) {
  const response = json({ profile: accountProfile(user), ...(browser ? {} : { token }) }, status);
  if (browser) {
    cookie(response, request, 'session', token, Math.ceil((user.expires_at - now()) / 1000));
    cookie(response, request, 'intent');
  }
  return response;
}

type Admission = { roomId: string; credential: string };
function admission(data: Record<string, unknown>): Admission {
  if (typeof data.roomId !== 'string' || !roomPattern.test(data.roomId) ||
      typeof data.credential !== 'string' || !opaque.test(data.credential)) throw new RequestError('INVALID_MEMBERSHIP');
  return { roomId: data.roomId, credential: data.credential };
}

async function roomCall(env: ProfileBindings, roomId: string, operation: string, data: object, credential?: string) {
  return env.ROOMS.getByName(roomId).fetch(`https://profiles.internal/api/v1/rooms/${roomId}/${operation}`, {
    method: 'POST',
    headers: { ...(credential ? { Authorization: 'Bearer ' + credential } : {}), 'Content-Type': 'application/json' },
    body: JSON.stringify(data),
  });
}

async function prove(env: ProfileBindings, room: Admission, claim?: string, userId?: string) {
  const response = await roomCall(env, room.roomId, 'profile-proof', { claim, userId }, room.credential);
  if (!response.ok) {
    const error = await response.json<{ code: string }>();
    throw new RequestError(error.code, response.status);
  }
  return response.json<{ memberId: string; displayName: string; expiresAt: number }>();
}

async function propagate(env: ProfileBindings, link: RoomLink, profile: RoomProfile, linking = false) {
  const response = await roomCall(env, link.room_id, 'profile-sync', { memberId: link.member_id, profile }).catch(() => null);
  if (!response || response.status >= 500) {
    await db(env).prepare('UPDATE profile_rooms SET next_attempt_at = ? WHERE user_id = ? AND member_id = ?')
      .bind(now() + 60_000, link.user_id, link.member_id).run();
    if (linking) throw new RequestError('LINK_UNAVAILABLE', 503);
    return;
  }
  if (response.status === 404 || response.status === 410) {
    await db(env).prepare('DELETE FROM profile_rooms WHERE user_id = ? AND member_id = ?')
      .bind(link.user_id, link.member_id).run();
  } else if (response.ok) {
    await db(env).prepare('UPDATE profile_rooms SET synced_revision = MAX(synced_revision, ?) WHERE user_id = ? AND member_id = ?')
      .bind(profile.profileRevision, link.user_id, link.member_id).run();
  } else if (linking) {
    throw new RequestError('LINK_UNAVAILABLE', response.status);
  }
}
async function publish(env: ProfileBindings, user: User) {
  const { results } = await db(env).prepare('SELECT * FROM profile_rooms WHERE user_id = ? AND expires_at > ? AND synced_revision < ? LIMIT 16')
    .bind(user.id, now(), user.revision).all<RoomLink>();
  await Promise.allSettled(results.map((link) => propagate(env, link, roomProfile(user))));
}
async function linkRoom(env: ProfileBindings, user: User, room: Admission) {
  const proof = await prove(env, room, undefined, user.id);
  const result = await db(env).prepare(`
    INSERT INTO profile_rooms(user_id, room_id, member_id, expires_at)
    SELECT id, ?, ?, ? FROM users WHERE id = ? AND deleted_at IS NULL AND ${activeSession}
    AND ((SELECT COUNT(*) FROM profile_rooms WHERE user_id = ? AND expires_at > ?) < 20
      OR EXISTS (SELECT 1 FROM profile_rooms WHERE user_id = ? AND member_id = ?))
    ON CONFLICT(user_id, member_id) DO NOTHING
  `).bind(room.roomId, proof.memberId, proof.expiresAt, user.id, user.session_hash, now(), user.id, now(), user.id, proof.memberId).run();
  if (!result.meta.changes && !await db(env).prepare('SELECT 1 FROM profile_rooms WHERE user_id = ? AND member_id = ?')
    .bind(user.id, proof.memberId).first()) throw new RequestError('LINK_UNAVAILABLE', 409);
  const latest = await bySessionHash(env, user.session_hash);
  await propagate(env, { user_id: user.id, room_id: room.roomId, member_id: proof.memberId }, roomProfile(latest), true);
}

// Recheck authorization after asynchronous room proof using the stored session hash.
async function bySessionHash(env: ProfileBindings, hash: string) {
  const user = await db(env).prepare(`
    SELECT u.*, p.verifier, s.hash AS session_hash, s.expires_at
    FROM sessions s JOIN users u ON u.id = s.user_id LEFT JOIN passwords p ON p.user_id = u.id
    WHERE s.hash = ? AND s.expires_at > ? AND u.deleted_at IS NULL
  `).bind(hash, now()).first<User>();
  if (!user) throw new RequestError('SIGN_IN_REQUIRED', 401);
  return user;
}

async function provision(request: Request, env: ProfileBindings, browser: boolean, data: Record<string, unknown>) {
  if (browser && getCookie(request, 'session')) throw new RequestError('ALREADY_SIGNED_IN', 409);
  const secret = browser ? getCookie(request, 'intent') : data.intent;
  if (typeof secret !== 'string' || !opaque.test(secret)) throw new RequestError('INVALID_PROVISION_INTENT');
  const room = admission(data);
  const claim = await digest(secret);
  // Derive a separate 256-bit session bearer with the standard Web Crypto
  // HKDF. A lost response can reproduce the same bearer within the receipt window.
  const material = await crypto.subtle.importKey('raw', encoder.encode(secret), 'HKDF', false, ['deriveBits']);
  const bits = await crypto.subtle.deriveBits({
    name: 'HKDF', hash: 'SHA-256', salt: new Uint8Array(32),
    info: encoder.encode('Musii profile initial session v1'),
  }, material, 256);
  const token = btoa(String.fromCharCode(...new Uint8Array(bits))).replace(/\+/g, '-').replace(/\//g, '_').slice(0, 43);
  const hashedToken = await digest(token);
  const readReceipt = () => db(env).prepare('SELECT id, created_at, deleted_at FROM users WHERE provision_hash = ?')
    .bind(claim).first<Pick<User, 'id' | 'created_at' | 'deleted_at'>>();
  let receipt = await readReceipt();
  if (!receipt) {
    const proof = await prove(env, room, claim);
    let name: string;
    try {
      name = validProfileName(proof.displayName);
    } catch (error) {
      if (data.displayName === undefined) throw error;
      name = validProfileName(data.displayName);
    }
    const stem = name.normalize('NFKD').toLowerCase().replace(/[^a-z0-9_]/g, '').slice(0, 15) || 'listener';
    for (let attempt = 0; attempt < 4 && !receipt; attempt++) {
      const accountId = crypto.randomUUID();
      const suffix = id(6).replace(/-/g, 'x').toLowerCase();
      const time = now();
      await db(env).batch([
        db(env).prepare(`
          INSERT OR IGNORE INTO users(id,username,display_name,created_at,updated_at,admission_id,provision_hash) VALUES(?,?,?,?,?,?,?)
        `).bind(accountId, stem + '_' + suffix, name, time, time, proof.memberId, claim),
        db(env).prepare('INSERT INTO sessions SELECT ?,id,?,? FROM users WHERE id = ?')
          .bind(hashedToken, time, time + sessionMs, accountId),
      ]);
      receipt = await readReceipt();
    }
  }
  if (!receipt || receipt.deleted_at !== null || now() - receipt.created_at > recoveryMs) {
    throw new RequestError('PROVISION_EXPIRED', 409);
  }
  const user = await bySessionHash(env, hashedToken).catch((error: unknown) => {
    if (error instanceof RequestError && error.status === 401) throw new RequestError('PROVISION_EXPIRED', 409);
    throw error;
  });
  return issue(request, browser, user, token, 201);
}

async function rate(limit: RateLimit, key: string) {
  if (!(await limit.limit({ key })).success) throw new RequestError('RATE_LIMITED', 429);
}

async function signIn(request: Request, env: ProfileBindings, browser: boolean, ip: string) {
  await rate(env.PROFILE_AUTH_LIMIT!, 'login-ip:' + ip);
  const data = await input(request);
  let name: string;
  let password: string;
  try {
    name = username(data.username);
    password = passwordInput(data.password);
  } catch {
    throw new RequestError('INVALID_CREDENTIALS', 401);
  }
  await rate(env.PROFILE_AUTH_LIMIT!, 'login-name:' + name);
  const user = await db(env).prepare(profileSelect + ' WHERE u.username = ? AND u.deleted_at IS NULL').bind(name).first<User>();
  if (!computeValue(await compute(env, name).verify(password, user?.verifier ?? null)) || !user) throw new RequestError('INVALID_CREDENTIALS', 401);
  const token = id(32);
  const time = now();
  const hash = await digest(token);
  const created = await db(env).prepare(`
     INSERT INTO sessions SELECT ?, u.id, ?, ? FROM users u JOIN passwords p ON p.user_id = u.id
     WHERE u.id = ? AND u.username = ? AND u.deleted_at IS NULL AND p.verifier = ?
  `).bind(hash, time, time + sessionMs, user.id, name, user.verifier).run();
  if (!created.meta.changes) throw new RequestError('INVALID_CREDENTIALS', 401);
  return issue(request, browser, await bySessionHash(env, hash), token);
}

async function changePassword(env: ProfileBindings, user: User, data: Record<string, unknown>) {
  const password = passwordInput(data.password, true);
  if (user.verifier && !computeValue(await compute(env, user.id).verify(passwordInput(data.currentPassword), user.verifier))) {
    throw new RequestError('INCORRECT_PASSWORD', 403);
  }
  const verifier = computeValue(await compute(env, user.id).hash(password));
  const time = now();
  const results = await db(env).batch([
    db(env).prepare(`
      INSERT INTO passwords SELECT id, ?, ? FROM users
      WHERE id = ? AND deleted_at IS NULL AND ${activeSession}
        AND (SELECT verifier FROM passwords WHERE user_id = users.id) IS ?
      ON CONFLICT(user_id) DO UPDATE SET verifier = excluded.verifier, changed_at = excluded.changed_at
    `).bind(verifier, time, user.id, user.session_hash, time, user.verifier),
    db(env).prepare(`
      UPDATE users SET revision = revision + 1, updated_at = ? WHERE id = ?
      AND EXISTS (SELECT 1 FROM passwords WHERE user_id = ? AND verifier = ?)
    `).bind(time, user.id, user.id, verifier),
    db(env).prepare(`
      DELETE FROM sessions WHERE user_id = ? AND hash <> ?
      AND EXISTS (SELECT 1 FROM passwords WHERE user_id = ? AND verifier = ?)
    `).bind(user.id, user.session_hash, user.id, verifier),
  ]);
  if (!results[0].meta.changes) throw new RequestError('PROFILE_CHANGED', 409);
}

async function changeAvatar(env: ProfileBindings, request: Request, user: User, upload: boolean) {
  const requestedRevision = request.headers.get('X-Musii-Avatar-Revision');
  if (requestedRevision !== null && requestedRevision !== String(user.avatar_revision)) {
    throw new RequestError('PROFILE_CHANGED', 409);
  }
  let key: string | null = null;
  if (upload) {
    if (request.headers.get('Content-Type') !== 'image/png') throw new RequestError('INVALID_AVATAR', 415);
    const clean = computeValue(await compute(env, user.id).sanitize(await readBounded(request.body, maxAvatarBytes)));
    key = 'musii/profiles/avatars/' + id(32) + '.png';
    await db(env).prepare('INSERT INTO avatar_cleanup VALUES (?, ?)').bind(key, now() + 3_600_000).run();
    await env.PROFILE_AVATARS!.put(key, clean, { httpMetadata: { contentType: 'image/png' } });
  }
  const time = now();
  const updated = await db(env).batch([
    db(env).prepare(`
      UPDATE users SET avatar_key = ?, avatar_revision = avatar_revision + 1, revision = revision + 1, updated_at = ?
      WHERE id = ? AND deleted_at IS NULL AND avatar_revision = ? AND ${activeSession}
      AND (? IS NULL OR EXISTS (SELECT 1 FROM avatar_cleanup WHERE object_key = ? AND due_at > (CAST(strftime('%s', 'now') AS INTEGER) + 1) * 1000))
    `).bind(key, time, user.id, user.avatar_revision, user.session_hash, time, key, key),
    db(env).prepare('DELETE FROM avatar_cleanup WHERE object_key = ? AND EXISTS (SELECT 1 FROM users WHERE avatar_key = ?)')
      .bind(key, key),
  ]);
  if (!updated[0].meta.changes) throw new RequestError('PROFILE_CHANGED', 409);
}

async function avatar(request: Request, env: ProfileBindings, token: string | undefined, userId: string, revision: string) {
  const roomId = request.headers.get('X-Musii-Room');
  if (roomId) {
    const credential = bearer(request);
    if (!roomPattern.test(roomId) || !credential) throw new RequestError('INVALID_MEMBERSHIP', 403);
    const allowed = await roomCall(env, roomId, 'profile-avatar', { userId, avatarRevision: Number(revision) }, credential);
    if (!allowed.ok) throw new RequestError('AVATAR_NOT_FOUND', 404);
  } else if ((await authenticated(env, token)).id !== userId) {
    throw new RequestError('AVATAR_NOT_FOUND', 404);
  }
  const key = await db(env).prepare('SELECT avatar_key FROM users WHERE id = ? AND avatar_revision = ? AND deleted_at IS NULL')
    .bind(userId, Number(revision)).first<string>('avatar_key');
  const image = key && await env.PROFILE_AVATARS!.get(key);
  if (!image) throw new RequestError('AVATAR_NOT_FOUND', 404);
  return new Response(image.body, { headers: {
    'Content-Type': 'image/png', 'Cache-Control': 'private, max-age=300',
    'Vary': 'Authorization, Cookie, X-Musii-Room', 'X-Content-Type-Options': 'nosniff',
    'Cross-Origin-Resource-Policy': 'same-origin',
  } });
}

async function removeAccount(env: ProfileBindings, user: User, data: Record<string, unknown>) {
  if (username(data.username) !== user.username) throw new RequestError('CONFIRM_USERNAME', 422);
  if (user.verifier && !computeValue(await compute(env, user.id).verify(passwordInput(data.currentPassword), user.verifier))) {
    throw new RequestError('INCORRECT_PASSWORD', 403);
  }
  const time = now();
  const removed = await db(env).prepare(`
    UPDATE users SET deleted_at = ?, delete_hash = ?, updated_at = ?, username = NULL, display_name = NULL,
      username_changed_at = NULL, avatar_key = NULL, revision = revision + 1
    WHERE id = ? AND deleted_at IS NULL AND username = ? AND ${activeSession}
      AND (SELECT verifier FROM passwords WHERE user_id = users.id) IS ?
  `).bind(time, user.session_hash, time, user.id, user.username, user.session_hash, time, user.verifier).run();
  if (!removed.meta.changes) throw new RequestError('PROFILE_CHANGED', 409);
  return (await db(env).prepare('SELECT * FROM users WHERE id = ?').bind(user.id).first<User>())!;
}

export async function profileApi(request: Request, env: ProfileBindings, ctx: ExecutionContext) {
  const path = new URL(request.url).pathname.slice(prefix.length);
  if (path === '/capabilities' && request.method === 'GET') return json({ musiiProfiles: profilesEnabled(env) });
  if (!profilesEnabled(env)) throw new RequestError('PROFILES_UNAVAILABLE', 503);
  isHttps(request);
  const browser = browserRequest(request);
  const ip = request.headers.get('CF-Connecting-IP') ?? 'local';
  const token = browser ? getCookie(request, 'session') : bearer(request);
  await rate(env.PROFILE_LIMIT!, 'ip:' + ip);
  const avatarRoute = /^\/avatars\/([0-9a-f-]{36})\/(\d{1,12})$/.exec(path);
  if (avatarRoute && request.method === 'GET') return avatar(request, env, token, avatarRoute[1], avatarRoute[2]);
  if (path === '/me' && request.method === 'GET') return json({ profile: accountProfile(await authenticated(env, token)) });
  if (request.method !== 'POST') throw new RequestError('METHOD_NOT_ALLOWED', 405);
  if (path === '/sign-in') return signIn(request, env, browser, ip);
  if (path === '/prepare' && browser) {
    const response = json({ ready: true });
    if (!getCookie(request, 'intent')) cookie(response, request, 'intent', id(32), recoveryMs / 1000);
    return response;
  }
  if (path === '/provision') {
    await rate(env.PROFILE_AUTH_LIMIT!, 'provision:' + ip);
    return provision(request, env, browser, await input(request));
  }
  if (path === '/sign-out') {
    if (token) await db(env).prepare('DELETE FROM sessions WHERE hash = ?').bind(await digest(token)).run();
    const response = json({ signedOut: true });
    if (browser) {
      cookie(response, request, 'session');
      cookie(response, request, 'intent');
    }
    return response;
  }
  if (path === '/delete' && token && await db(env).prepare('SELECT 1 FROM users WHERE delete_hash = ? AND deleted_at > ?')
    .bind(await digest(token), now() - recoveryMs).first()) {
    const response = json({ deleted: true });
    if (browser) cookie(response, request, 'session');
    return response;
  }
  const user = await authenticated(env, token);
  const time = now();
  if (path === '/renew') {
    if (user.expires_at - time < 150 * day) {
      await db(env).prepare('UPDATE sessions SET expires_at = MAX(expires_at, ?) WHERE hash = ? AND expires_at > ?')
        .bind(time + sessionMs, user.session_hash, time).run();
    }
    return issue(request, browser, await bySessionHash(env, user.session_hash), token!);
  }
  if (path === '/link') {
    await linkRoom(env, user, admission(await input(request)));
    return json({ linked: true });
  }
  if (path === '/username-availability') {
    const name = username((await input(request)).username);
    const used = await db(env).prepare('SELECT 1 FROM users WHERE username = ? AND id <> ?').bind(name, user.id).first();
    return json({ available: !used });
  }

  await rate(env.PROFILE_AUTH_LIMIT!, path + ':' + user.id);
  if (path === '/delete') {
    const deleted = await removeAccount(env, user, await input(request));
    ctx.waitUntil(publish(env, deleted).catch(() => {}));
    const response = json({ deleted: true });
    if (browser) cookie(response, request, 'session');
    return response;
  }
  if (path === '/password') {
    await changePassword(env, user, await input(request));
  } else if (path === '/avatar' || path === '/remove-avatar') {
    await changeAvatar(env, request, user, path === '/avatar');
  } else if (path === '/display-name' || path === '/username') {
    const data = await input(request);
    if (data.profileRevision !== undefined && data.profileRevision !== user.revision) {
      throw new RequestError('PROFILE_CHANGED', 409);
    }
    const nameUpdate = path === '/display-name';
    const value = nameUpdate ? validProfileName(data.displayName) : username(data.username);
    if (value === (nameUpdate ? user.display_name : user.username)) return json({ profile: accountProfile(user) });
    if (!nameUpdate && user.username_changed_at !== null && time - user.username_changed_at < 3_600_000) {
      throw new RequestError('USERNAME_COOLDOWN', 429);
    }
    const result = await db(env).prepare(`
      UPDATE OR IGNORE users SET ${nameUpdate ? 'display_name = ?' : 'username = ?, username_changed_at = ?'},
        updated_at = ?, revision = revision + 1
      WHERE id = ? AND deleted_at IS NULL AND revision = ? AND ${activeSession}
    `).bind(...(nameUpdate ? [value] : [value, time]), time, user.id, user.revision, user.session_hash, time).run();
    if (!result.meta.changes) {
      const latest = await bySessionHash(env, user.session_hash);
      if (latest.revision !== user.revision) throw new RequestError('PROFILE_CHANGED', 409);
      throw new RequestError('USERNAME_TAKEN', 409);
    }
  } else {
    throw new RequestError('NOT_FOUND', 404);
  }
  const latest = await bySessionHash(env, user.session_hash);
  if (latest.revision !== user.revision) ctx.waitUntil(publish(env, latest).catch(() => {}));
  return json({ profile: accountProfile(latest) });
}

export async function cleanProfiles(env: ProfileBindings) {
  if (!env.ACCOUNT_DB || !env.PROFILE_AVATARS) return;
  const time = now();
  const [objects, links] = await Promise.all([
    db(env).prepare("SELECT object_key FROM avatar_cleanup WHERE due_at <= CAST(strftime('%s', 'now') AS INTEGER) * 1000 ORDER BY due_at LIMIT 100").all<{ object_key: string }>(),
    db(env).prepare(`
      SELECT u.*, r.user_id,r.room_id,r.member_id FROM profile_rooms r JOIN users u ON u.id = r.user_id
      WHERE r.expires_at > ? AND r.synced_revision < u.revision AND r.next_attempt_at <= ?
      ORDER BY r.next_attempt_at LIMIT 16
    `).bind(time, time).all<User & RoomLink>(),
  ]);
  await Promise.allSettled([
    ...links.results.map((link) => propagate(env, link, roomProfile(link))),
    (async () => {
      if (!objects.results.length) return;
      await env.PROFILE_AVATARS!.delete(objects.results.map((row) => row.object_key));
      await db(env).batch(objects.results.map((row) => db(env).prepare('DELETE FROM avatar_cleanup WHERE object_key = ? AND due_at <= ?')
        .bind(row.object_key, time)));
    })(),
    db(env).batch([
      db(env).prepare('DELETE FROM sessions WHERE hash IN (SELECT hash FROM sessions WHERE expires_at <= ? LIMIT 200)').bind(time),
      db(env).prepare('DELETE FROM profile_rooms WHERE rowid IN (SELECT rowid FROM profile_rooms WHERE expires_at <= ? LIMIT 200)').bind(time),
      db(env).prepare('DELETE FROM users WHERE id IN (SELECT id FROM users WHERE deleted_at <= ? LIMIT 200)').bind(time - recoveryMs - maxRoomMs),
      db(env).prepare('UPDATE users SET provision_hash = NULL, admission_id = NULL WHERE id IN (SELECT id FROM users WHERE created_at <= ? AND deleted_at IS NULL AND provision_hash IS NOT NULL LIMIT 200)')
        .bind(time - recoveryMs - maxRoomMs),
    ]),
  ]);
}
