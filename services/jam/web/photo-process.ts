import { inspectImage } from '../src/image-format';
import { jamImageBytes, jamImageSide } from '../src/protocol';

export type PreparedPhoto = { blob: Blob; width: number; height: number };
const maxSourceBytes = 32 * 1024 * 1024;
const maxSourcePixels = 64_000_000;

function swappedOrientation(data: Uint8Array, mime: string) {
  const view = new DataView(data.buffer, data.byteOffset, data.byteLength);
  // EXIF in JPEG APP1 or PNG eXIf. The browser applies the transform.
  let tiff = -1;
  if (mime === 'image/jpeg') {
    for (let offset = 2; offset + 10 <= data.length && data[offset] === 255;) {
      while (data[offset + 1] === 255) offset++;
      const marker = data[offset + 1];
      if (marker === 0xda || offset + 10 > data.length) break;
      if (marker === 0xe1 && view.getUint32(offset + 4) === 0x45786966 && view.getUint16(offset + 8) === 0) {
        tiff = offset + 10;
        break;
      }
      offset += 2 + view.getUint16(offset + 2);
    }
  } else {
    for (let offset = 8; offset + 12 <= data.length;) {
      if (view.getUint32(offset + 4) === 0x65584966) {
        tiff = offset + 8;
        break;
      }
      offset += 12 + view.getUint32(offset);
    }
  }
  if (tiff < 0 || tiff + 8 > data.length) return false;
  const little = view.getUint16(tiff) === 0x4949;
  if ((!little && view.getUint16(tiff) !== 0x4d4d) || view.getUint16(tiff + 2, little) !== 42) return false;
  const start = tiff + view.getUint32(tiff + 4, little);
  if (start + 2 > data.length) return false;
  const count = view.getUint16(start, little);
  for (let i = 0; i < count && start + 2 + (i + 1) * 12 <= data.length; i++) {
    const entry = start + 2 + i * 12;
    if (view.getUint16(entry, little) === 274) {
      const angle = view.getUint16(entry + 8, little);
      return angle >= 5 && angle <= 8;
    }
  }
  return false;
}

function nativeStill(data: Uint8Array) {
  const view = new DataView(data.buffer);
  if (data.length < 24 || view.getUint32(4) !== 0x66747970) throw new Error();
  const end = view.getUint32(0);
  if (end < 16 || end > Math.min(data.length, 1024)) throw new Error();
  const brands: string[] = [];
  for (let at = 8; at + 4 <= end; at += 4) {
    if (at !== 12) brands.push(String.fromCharCode(...data.subarray(at, at + 4)));
  }
  if (brands.some((brand) => ['avis', 'msf1', 'hevc', 'hevx'].includes(brand)) ||
      !brands.some((brand) => ['avif', 'heic', 'heix'].includes(brand))) throw new Error();
  // Bound all declared spatial extents before handing the file to a decoder.
  let largest: { width: number; height: number } | undefined;
  for (let at = end + 4; at + 16 <= data.length; at++) {
    if (data[at] !== 105 || view.getUint32(at) !== 0x69737065 || view.getUint32(at - 4) !== 20) continue;
    const width = view.getUint32(at + 8), height = view.getUint32(at + 12);
    if (!width || !height || width * height > maxSourcePixels) throw new Error();
    if (!largest || width * height > largest.width * largest.height) largest = { width, height };
  }
  if (!largest) throw new Error();
  return largest;
}

export async function preparePhoto(file: File): Promise<PreparedPhoto> {
  if (!file.size || file.size > maxSourceBytes) throw new Error('Choose a photo smaller than 32 MB.');
  if (typeof createImageBitmap !== 'function') throw new Error('This browser cannot prepare photos.');
  let bitmap: ImageBitmap;
  try {
    const data = new Uint8Array(await file.arrayBuffer());
    let layout: { width: number; height: number; mime?: string };
    try { layout = inspectImage(data); } catch { layout = nativeStill(data); }
    let { width, height } = layout;
    if (width * height > maxSourcePixels) throw new Error();
    if (layout.mime && swappedOrientation(data, layout.mime)) [width, height] = [height, width];
    const resize = Math.max(width, height) <= jamImageSide ? {}
      : width > height ? { resizeWidth: jamImageSide } : { resizeHeight: jamImageSide };
    bitmap = await createImageBitmap(file, { imageOrientation: 'from-image', resizeQuality: 'high', ...resize });
  } catch {
    throw new Error('Choose a supported still photo that can be opened on this device.');
  }

  try {
    for (const resolution of [jamImageSide, 1280, 1024]) {
      const scale = Math.min(1, resolution / Math.max(bitmap.width, bitmap.height));
      const width = Math.max(1, Math.round(bitmap.width * scale));
      const height = Math.max(1, Math.round(bitmap.height * scale));
      const canvas = typeof OffscreenCanvas !== 'undefined'
        ? new OffscreenCanvas(width, height) : document.createElement('canvas');
      canvas.width = width;
      canvas.height = height;
      const context = canvas.getContext('2d', { willReadFrequently: true }) as
        CanvasRenderingContext2D | OffscreenCanvasRenderingContext2D | null;
      if (!context) throw new Error('Could not prepare this photo.');
      context.drawImage(bitmap, 0, 0, width, height);
      const pixels = context.getImageData(0, 0, width, height).data;
      let transparent = false;
      for (let i = 3; i < pixels.length; i += 4) {
        if (pixels[i] !== 255) { transparent = true; break; }
      }
      const encode = (type: string, quality?: number) => 'toBlob' in canvas
        ? new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, type, quality))
        : canvas.convertToBlob({ type, quality });
      for (const [type, quality] of transparent
        ? [['image/png', undefined], ['image/webp', .90], ['image/webp', .80]] as const
        : [['image/jpeg', .92], ['image/jpeg', .85], ['image/jpeg', .75]] as const) {
        const blob = await encode(type, quality);
        if (blob && blob.size <= jamImageBytes) return { blob, width, height };
      }
    }
    throw new Error('This photo could not be reduced to 2 MB. Choose another photo.');
  } finally {
    bitmap.close();
  }
}
