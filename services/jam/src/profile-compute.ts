import { DurableObject } from 'cloudflare:workers';
import { maxAvatarBytes, sanitizeAvatar } from './avatar';
import { hashPassword, verifyPassword } from './passwords';
import { RequestError } from './protocol';

type ComputeResult<T> = { value: T } | { code: string; status: number };

async function result<T>(operation: () => Promise<T>): Promise<ComputeResult<T>> {
  try {
    return { value: await operation() };
  } catch (error) {
    if (error instanceof RequestError) return { code: error.code, status: error.status };
    throw error;
  }
}

export function computeValue<T>(reply: ComputeResult<T>): T {
  if ('code' in reply) throw new RequestError(reply.code, reply.status);
  return reply.value;
}

// A binding-only, stateless Durable Object. Account credentials and image
// bytes are used for the duration of the RPC and are never written here.
export class ProfileCompute extends DurableObject {
  hash(password: string) {
    return result(() => hashPassword(password));
  }

  verify(password: string, verifier: string | null) {
    return result(() => verifyPassword(password, verifier));
  }

  sanitize(bytes: Uint8Array) {
    return result(async () => {
      if (bytes.length > maxAvatarBytes) throw new RequestError('MESSAGE_TOO_LARGE', 413);
      return sanitizeAvatar(bytes);
    });
  }
}
