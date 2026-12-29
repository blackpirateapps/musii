import { argon2idAsync } from '@noble/hashes/argon2.js';
import { encoder, id, RequestError } from './protocol';

// OWASP's minimum Argon2id configuration. Limit in-flight derivations per
// isolate as well as applying the request and account rate limits.
const version = 'argon2id-v1-m19456-t2-p1';
const options = { m: 19_456, t: 2, p: 1, dkLen: 32, version: 0x13 };
const dummy = `${version}:${'A'.repeat(43)}:${'A'.repeat(43)}=`;
let running = 0;

export function passwordInput(value: unknown, isNew = false): string {
  if (typeof value !== 'string' || !value.length || encoder.encode(value).length > 1024 ||
      (isNew && [...value].length < 15)) throw new RequestError('INVALID_PASSWORD');
  return value;
}

async function derive(password: string, salt: string) {
  if (running >= 3) throw new RequestError('RATE_LIMITED', 429);
  running++;
  try {
    return await argon2idAsync(encoder.encode(password), encoder.encode(salt), options);
  } finally {
    running--;
  }
}

export async function hashPassword(password: string) {
  const salt = id(32);
  const digest = await derive(password, salt);
  return `${version}:${salt}:${btoa(String.fromCharCode(...digest))}`;
}

export async function verifyPassword(password: string, verifier: string | null) {
  const [scheme, salt, expected] = (verifier ?? dummy).split(':');
  if (scheme !== version) return false;
  const actual = await derive(password, salt);
  const stored = Uint8Array.from(atob(expected), (char) => char.charCodeAt(0));
  return crypto.subtle.timingSafeEqual(actual, stored) && verifier !== null;
}
