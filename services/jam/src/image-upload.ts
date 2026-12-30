import { PhotonImage } from '@cf-wasm/photon/workerd';
import { inspectImage } from './image-format';
import { jamImageSide, RequestError } from './protocol';

export function validateUpload(input: Uint8Array, mime: string) {
  try {
    const layout = inspectImage(input);
    const { width, height } = layout;
    if (layout.mime !== mime) throw new Error();
    if (Math.max(width, height) > jamImageSide) throw new RequestError('MEDIA_DIMENSIONS', 422);
    const bytes = new Uint8Array(layout.parts.reduce((size, part) => size + part.length, 0));
    let offset = 0;
    for (const part of layout.parts) {
      bytes.set(part, offset);
      offset += part.length;
    }
    // Decode only after the container's dimensions, still-image structure and
    // byte budget have been checked. The WASM image is explicitly freed.
    const image = PhotonImage.new_from_byteslice(bytes);
    try {
      if (image.get_width() !== width || image.get_height() !== height) throw new Error();
    } finally {
      image.free();
    }
    return { bytes, width, height, mime: layout.mime };
  } catch (error) {
    if (error instanceof RequestError) throw error;
    throw new RequestError('MEDIA_INVALID_IMAGE', 422);
  }
}
