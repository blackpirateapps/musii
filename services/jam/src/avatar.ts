import { RequestError } from './protocol';

export const avatarSize = 256;
export const maxAvatarBytes = 280 * 1024;
const signature = Uint8Array.of(137, 80, 78, 71, 13, 10, 26, 10);

export async function readBounded(stream: ReadableStream<Uint8Array> | null, limit: number, signal?: AbortSignal) {
  if (!stream) throw new RequestError('INVALID_REQUEST');
  const bytes = new Uint8Array(limit);
  const reader = stream.getReader();
  let offset = 0;
  const abort = () => { void reader.cancel().catch(() => {}); };
  signal?.addEventListener('abort', abort, { once: true });
  try {
    signal?.throwIfAborted();
    for (;;) {
      const { done, value } = await reader.read();
      signal?.throwIfAborted();
      if (done) return bytes.subarray(0, offset);
      if (value.length > limit - offset) {
        await reader.cancel();
        throw new RequestError('MESSAGE_TOO_LARGE', 413);
      }
      bytes.set(value, offset);
      offset += value.length;
    }
  } finally {
    signal?.removeEventListener('abort', abort);
    reader.releaseLock();
  }
}

// PNG uses the ISO 3309 CRC-32 over the chunk type and data.
const crcTable = Uint32Array.from({ length: 256 }, (_, value) => {
  for (let bit = 0; bit < 8; bit++) value = value & 1 ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
  return value;
});
function crc(bytes: Uint8Array) {
  let value = 0xffffffff;
  for (const byte of bytes) value = (value >>> 8) ^ crcTable[(value ^ byte) & 255];
  return (value ^ 0xffffffff) >>> 0;
}

function invalid(): never { throw new RequestError('INVALID_AVATAR', 422); }

// Accept only non-interlaced 8-bit RGB/RGBA. In these PNG modes, every
// sample is valid once all scanlines and filter selectors have been decoded.
export async function sanitizeAvatar(input: Uint8Array) {
  if (!signature.every((byte, i) => input[i] === byte)) invalid();
  const view = new DataView(input.buffer, input.byteOffset, input.byteLength);
  const compressed = new Uint8Array(input.length);
  let length = 0;
  let header: Uint8Array | undefined;
  let ended = false;
  let sawNonData = false;
  for (let offset = 8; offset + 12 <= input.length;) {
    const size = view.getUint32(offset);
    const end = offset + 12 + size;
    if (end > input.length || crc(input.subarray(offset + 4, end - 4)) !== view.getUint32(end - 4)) invalid();
    const type = String.fromCharCode(...input.subarray(offset + 4, offset + 8));
    const data = input.subarray(offset + 8, end - 4);
    if (type === 'IHDR' && offset === 8 && size === 13) {
      if (view.getUint32(offset + 8) !== avatarSize || view.getUint32(offset + 12) !== avatarSize ||
          data[8] !== 8 || (data[9] !== 2 && data[9] !== 6) || data[10] || data[11] || data[12]) invalid();
      header = data;
    } else if (type === 'IDAT' && header && !sawNonData) {
      compressed.set(data, length);
      length += size;
    } else if (type === 'IEND' && size === 0 && end === input.length) {
      ended = true;
    } else {
      // Strip ancillary data, including EXIF, text, animation, and color metadata.
      if (!header || !/^[a-z][a-zA-Z]{3}$/.test(type)) invalid();
      if (length) sawNonData = true;
    }
    offset = end;
  }
  if (!ended || !header || !length) invalid();
  const stride = 1 + avatarSize * (header[9] === 6 ? 4 : 3);
  const decodedSize = avatarSize * stride;
  const decoded = await readBounded(
    new Blob([compressed.subarray(0, length)]).stream().pipeThrough(new DecompressionStream('deflate')),
    decodedSize,
  ).catch(invalid);
  if (decoded.length !== decodedSize) invalid();
  for (let offset = 0; offset < decoded.length; offset += stride) if (decoded[offset] > 4) invalid();

  const encoded = await readBounded(
    new Blob([new Uint8Array(decoded)]).stream().pipeThrough(new CompressionStream('deflate')),
    maxAvatarBytes - 57,
  );
  const output = new Uint8Array(signature.length + 36 + header.length + encoded.length);
  output.set(signature);
  const result = new DataView(output.buffer);
  let offset = signature.length;
  for (const [type, bytes] of [['IHDR', header], ['IDAT', encoded], ['IEND', new Uint8Array()]] as const) {
    result.setUint32(offset, bytes.length);
    output.set(new TextEncoder().encode(type), offset + 4);
    output.set(bytes, offset + 8);
    result.setUint32(offset + 8 + bytes.length, crc(output.subarray(offset + 4, offset + 8 + bytes.length)));
    offset += 12 + bytes.length;
  }
  return output;
}
