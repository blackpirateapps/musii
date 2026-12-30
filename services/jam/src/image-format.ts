import type { ImageMime } from './protocol';

export type ImageLayout = { mime: ImageMime; width: number; height: number; parts: Uint8Array[] };
const pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];
const ascii = (bytes: Uint8Array, offset: number) => String.fromCharCode(...bytes.subarray(offset, offset + 4));
const crcTable = Uint32Array.from({ length: 256 }, (_, value) => {
  for (let bit = 0; bit < 8; bit++) value = value & 1 ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
  return value;
});
function crc(bytes: Uint8Array) {
  let value = 0xffffffff;
  for (const byte of bytes) value = (value >>> 8) ^ crcTable[(value ^ byte) & 255];
  return (value ^ 0xffffffff) >>> 0;
}
function invalid(): never { throw new Error('Invalid or animated image'); }

export function inspectImage(bytes: Uint8Array): ImageLayout {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.length);
  if (pngSignature.every((byte, i) => bytes[i] === byte)) {
    const parts = [bytes.subarray(0, 8)];
    let width = 0, height = 0, data = false, pastData = false;
    for (let offset = 8; offset + 12 <= bytes.length;) {
      const size = view.getUint32(offset), end = offset + size + 12;
      const type = ascii(bytes, offset + 4);
      if (end > bytes.length || crc(bytes.subarray(offset + 4, end - 4)) !== view.getUint32(end - 4)) invalid();
      const part = bytes.subarray(offset, end);
      if (offset === 8 && type === 'IHDR' && size === 13) {
        width = view.getUint32(offset + 8);
        height = view.getUint32(offset + 12);
        parts.push(part);
      } else if (!width || !height || ['acTL', 'fcTL', 'fdAT'].includes(type)) invalid();
      else if (type === 'IDAT' && !pastData) {
        parts.push(part);
        data = true;
      } else if (type === 'IEND' && size === 0 && data && end === bytes.length) {
        return { mime: 'image/png', width, height, parts: [...parts, part] };
      } else if (type === 'PLTE' || type === 'tRNS') {
        if (data || parts.some((p) => ascii(p, 4) === type)) invalid();
        parts.push(part);
      } else if (/^[a-z][a-zA-Z]{3}$/.test(type)) {
        if (data) pastData = true;
      } else invalid();
      offset = end;
    }
    return invalid();
  }
  if (bytes[0] === 0xff && bytes[1] === 0xd8) {
    const parts = [bytes.subarray(0, 2)];
    let width = 0, height = 0, scans = 0;
    let offset = 2;
    while (offset + 2 <= bytes.length) {
      const start = offset;
      if (bytes[offset++] !== 0xff) invalid();
      while (bytes[offset] === 0xff) offset++;
      const marker = bytes[offset++];
      if (marker === 0xd9 && offset === bytes.length && scans && width && height) {
        return { mime: 'image/jpeg', width, height, parts: [...parts, bytes.subarray(start, offset)] };
      }
      if (offset + 2 > bytes.length) invalid();
      const size = view.getUint16(offset), end = offset + size;
      if (size < 2 || end > bytes.length) invalid();
      if (marker === 0xc0 || marker === 0xc1 || marker === 0xc2) {
        if (width || size < 11 || bytes[offset + 2] !== 8) invalid();
        height = view.getUint16(offset + 3);
        width = view.getUint16(offset + 5);
        const components = bytes[offset + 7];
        if ((components !== 1 && components !== 3) || size !== 8 + components * 3 || !width || !height) invalid();
      } else if (marker === 0xda) {
        if (!width || ++scans > 64) invalid();
      } else if (![0xc4, 0xdb, 0xdd, 0xfe].includes(marker) && !(marker >= 0xe0 && marker <= 0xef)) invalid();
      offset = end;
      if (marker === 0xda) {
        while (offset + 1 < bytes.length) {
          if (bytes[offset] === 0xff) {
            let next = offset + 1;
            while (bytes[next] === 0xff) next++;
            if (bytes[next] !== 0 && !(bytes[next] >= 0xd0 && bytes[next] <= 0xd7)) break;
            offset = next;
          }
          offset++;
        }
      }
      // APP and COM can carry EXIF, GPS, ICC, thumbnails and arbitrary text.
      if (marker < 0xe0) parts.push(bytes.subarray(start, offset));
    }
    return invalid();
  }
  if (bytes.length >= 20 && ascii(bytes, 0) === 'RIFF' && ascii(bytes, 8) === 'WEBP' &&
      view.getUint32(4, true) === bytes.length - 8) {
    const parts: Uint8Array[] = [bytes.slice(0, 12)];
    let width = 0, height = 0;
    let canvas: { width: number; height: number; alpha: boolean } | undefined;
    let alpha = false;
    let offset = 12;
    const uint24 = (at: number) => bytes[at] + bytes[at + 1] * 256 + bytes[at + 2] * 65536;
    for (; offset + 8 <= bytes.length;) {
      const type = ascii(bytes, offset), size = view.getUint32(offset + 4, true);
      const data = offset + 8, end = data + size + (size % 2);
      if (end > bytes.length || (size % 2 && bytes[end - 1])) invalid();
      const part = bytes.subarray(offset, end);
      if (type === 'VP8X' && offset === 12 && size === 10) {
        if (bytes[data] & 0xc3 || uint24(data + 1)) invalid();
        canvas = { width: uint24(data + 4) + 1, height: uint24(data + 7) + 1, alpha: !!(bytes[data] & 16) };
        const copy = part.slice();
        copy[8] &= 16;
        parts.push(copy);
      } else if (type === 'ALPH' && canvas?.alpha && !width && !alpha && size > 1) {
        alpha = true;
        parts.push(part);
      } else if (type === 'VP8 ' && !width && size >= 10 && !(bytes[data] & 1) &&
                 bytes[data + 3] === 157 && bytes[data + 4] === 1 && bytes[data + 5] === 42) {
        width = view.getUint16(data + 6, true) & 0x3fff;
        height = view.getUint16(data + 8, true) & 0x3fff;
        if (canvas?.alpha && !alpha) invalid();
        parts.push(part);
      } else if (type === 'VP8L' && !width && !alpha && size >= 5 && bytes[data] === 47) {
        const flags = view.getUint32(data + 1, true);
        if (flags >>> 29) invalid();
        width = (flags & 0x3fff) + 1;
        height = ((flags >> 14) & 0x3fff) + 1;
        parts.push(part);
      } else if (!canvas || !['ICCP', 'EXIF', 'XMP '].includes(type)) invalid();
      offset = end;
    }
    if (offset !== bytes.length || !width || !height || (canvas && (canvas.width !== width || canvas.height !== height))) invalid();
    new DataView(parts[0].buffer).setUint32(4, parts.reduce((sum, part) => sum + part.length, -8), true);
    return { mime: 'image/webp', width, height, parts };
  }
  return invalid();
}
