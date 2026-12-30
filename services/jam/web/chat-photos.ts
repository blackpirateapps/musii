import { chatBody, type ChatMessage, type ChatQuote, type Session } from '../src/protocol';
import { preparePhoto, type PreparedPhoto } from './photo-process';

export type PhotoAccess = Pick<Session, 'credential' | 'roomId' | 'memberId'> & { epoch: string };
type Access = PhotoAccess;
type ImageMessage = ChatMessage & { kind: 'image' };
type PhotoRow = {
  message: ImageMessage; row: HTMLElement; thumb: HTMLElement; label: HTMLElement;
  img: HTMLImageElement; open: HTMLButtonElement; retry: HTMLButtonElement;
  url?: string; request?: AbortController; failed?: boolean;
};
type Pending = {
  photo: PreparedPhoto; url: string; clientId: string; access: Access; caption: string; quote?: ChatQuote;
  reservation?: string; request?: XMLHttpRequest; phase: 'upload' | 'finalize' | 'failed' | 'confirm';
  progress?: number; error?: string;
};

const labels: Record<string, string> = {
  CHAT_QUOTE_UNAVAILABLE: 'The quoted message has expired.',
  CHAT_RATE_LIMIT: 'You’re sending messages too quickly. Try again shortly.',
  CHAT_BUFFER_FULL: 'The room’s recent message buffer is full.',
  MEDIA_RATE_LIMIT: 'You’re sending photos too quickly. Try again shortly.',
  MEDIA_ROOM_LIMIT: 'This Jam has reached its temporary photo limit.',
  MEDIA_CONCURRENT_LIMIT: 'Finish another photo upload first.',
  MEDIA_TOO_LARGE: 'This image is too large to send.',
  MEDIA_INVALID_IMAGE: 'Choose a supported, still photo.',
  MEDIA_EXPIRED: 'The photo expired.',
  ROOM_ENDED: 'This Jam has ended.',
  INVALID_CREDENTIAL: 'Your Jam membership has expired.',
};
const revoked = ['ROOM_ENDED', 'INVALID_CREDENTIAL'];
const el = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const newId = () => Array.from(crypto.getRandomValues(new Uint8Array(16)), (byte) => byte.toString(16).padStart(2, '0')).join('');
const timeLeft = (remaining: number) => remaining >= 60_000
  ? `${Math.floor(remaining / 60_000)} min left` : `${Math.ceil(Math.max(0, remaining) / 1000)} sec left`;
const endpoint = (a: Access, path: string) => `/api/v1/rooms/${a.roomId}/media${path}`;
const headers = (a: Access) => ({ Authorization: `Bearer ${a.credential}`, 'X-Jam-Instance': a.epoch });

function button(label: string, action: () => void) {
  const element = document.createElement('button');
  element.type = 'button';
  element.textContent = label;
  element.onclick = action;
  return element;
}

function thumbnail(width: number, height: number) {
  const element = document.createElement('div');
  element.className = 'chat-photo-thumb';
  element.style.aspectRatio = String(Math.max(.72, width / height));
  return element;
}

export class WebChatPhotos {
  private readonly compose = el<HTMLDialogElement>('chat-photo-compose');
  private readonly viewer = el<HTMLDialogElement>('chat-photo-viewer');
  private readonly caption = el<HTMLTextAreaElement>('chat-photo-caption');
  private readonly preview = el<HTMLImageElement>('chat-photo-preview');
  private readonly full = el<HTMLImageElement>('chat-photo-full');
  private readonly rows = new Map<string, PhotoRow>();
  private readonly visible = new Set<string>();
  private readonly observer = new IntersectionObserver((entries) => {
    for (const entry of entries) {
      const id = (entry.target as HTMLElement).dataset.photo!;
      if (entry.isIntersecting) this.visible.add(id);
      else this.visible.delete(id);
    }
    this.pump();
  }, { root: el('chat-history'), rootMargin: '100px' });
  private readonly zoom = new PhotoZoom(el('chat-photo-stage'), this.full, () => this.closeViewer());
  private viewing?: PhotoRow;
  private clock?: ReturnType<typeof setTimeout>;
  private selection = 0;
  private processor?: Worker;
  private prepared?: PreparedPhoto;
  private previewUrl?: string;
  private proposedQuote?: ChatQuote;
  private pending?: Pending;
  private available = false;
  private supported = false;

  constructor(
    private readonly access: () => Access | undefined,
    private readonly now: () => number,
    private readonly currentQuote: () => ChatQuote | undefined,
    private readonly submitted: (quote?: ChatQuote) => void,
    private readonly expired: (sequence: number) => void,
    private readonly recover: () => void,
    private readonly follow: () => void,
    private readonly author: (message: ImageMessage) => DocumentFragment,
  ) {
    const attach = el('chat-attach');
    attach.addEventListener('mousedown', (event) => event.preventDefault());
    attach.onclick = () => {
      const menu = el('chat-attach-menu');
      if (!menu.hidden) this.closeMenu();
      else {
        menu.hidden = false;
        attach.setAttribute('aria-expanded', 'true');
        if (!matchMedia('(pointer: coarse)').matches) menu.querySelector<HTMLElement>('button:not([hidden]):not(:disabled)')?.focus({ preventScroll: true });
      }
    };
    document.addEventListener('pointerdown', (event) => {
      if (!el('chat-attachments').contains(event.target as Node)) this.closeMenu();
    });
    el('chat-camera').hidden = !('capture' in el('chat-camera-file')) || !matchMedia('(any-pointer: coarse)').matches;
    for (const [action, input] of [['library', 'photo'], ['camera', 'camera']]) {
      const picker = el<HTMLInputElement>(`chat-${input}-file`);
      el(`chat-${action}`).onmousedown = (event) => event.preventDefault();
      el(`chat-${action}`).onclick = () => {
        this.closeMenu();
        picker.value = '';
        picker.click();
      };
      picker.onchange = () => {
        const file = picker.files?.item(0);
        picker.value = '';
        if (file) void this.choose(file);
      };
    }
    el('chat-photo-discard').onclick = () => this.closePreview();
    this.compose.oncancel = (event) => { event.preventDefault(); this.closePreview(); };
    this.compose.querySelector('form')!.onsubmit = (event) => {
      event.preventDefault();
      if (!this.prepared || !this.available || this.pending) return;
      const access = this.access();
      if (!access) return;
      let caption: string;
      try { caption = chatBody(this.caption.value, true); }
      catch { this.previewError('Use up to 500 characters of plain text.'); return; }
      const quote = this.proposedQuote;
      this.pending = {
        photo: this.prepared, url: this.previewUrl!, clientId: newId(), access, caption, quote, phase: 'upload',
      };
      this.previewUrl = undefined;
      this.closePreview();
      this.submitted(quote);
      this.renderPending();
      this.follow();
      void this.upload(this.pending);
    };
    el('chat-photo-close').onclick = () => this.closeViewer();
    this.viewer.oncancel = (event) => { event.preventDefault(); this.closeViewer(); };
    this.viewer.onkeydown = (event) => {
      if (event.key === '+' || event.key === '=' || event.key === '-') {
        event.preventDefault();
        this.zoom.zoomBy(event.key === '-' ? 1 / 1.5 : 1.5);
      }
    };
    el('chat-photo-zoom-in').onclick = () => this.zoom.zoomBy(1.5);
    el('chat-photo-zoom-out').onclick = () => this.zoom.zoomBy(1 / 1.5);
    document.addEventListener('visibilitychange', () => this.tick());
  }

  updateAttachmentMenu() {
    const moment = el<HTMLButtonElement>('chat-share-moment');
    const photos = this.supported;
    el('chat-attachments').hidden = !photos && moment.hidden;
    el('chat-library').hidden = !photos;
    el('chat-camera').hidden = !photos || !('capture' in el('chat-camera-file')) || !matchMedia('(any-pointer: coarse)').matches;
    el<HTMLButtonElement>('chat-library').disabled = !!this.pending;
    el<HTMLButtonElement>('chat-camera').disabled = !!this.pending;
    const attach = el<HTMLButtonElement>('chat-attach');
    attach.disabled = (!photos || !!this.pending) && (moment.hidden || moment.disabled);
    attach.setAttribute('aria-label', moment.hidden ? 'Attach photo' : 'Add attachment');
  }

  closeMenu() {
    const menu = el('chat-attach-menu');
    if (menu.hidden) return false;
    menu.hidden = true;
    el('chat-attach').setAttribute('aria-expanded', 'false');
    return true;
  }

  enable(supported: boolean, ready: boolean) {
    if (!supported && this.supported) this.reset();
    this.supported = supported;
    this.available = supported && ready;
    this.updateAttachmentMenu();
    el<HTMLButtonElement>('chat-photo-send').disabled = !this.available || !this.prepared || !!this.pending;
    if (!ready) {
      this.closeMenu();
      this.closeViewer();
    }
    this.renderPending();
    this.tick();
  }

  reset() {
    this.closeMenu();
    this.closePreview();
    this.closeViewer();
    this.discard();
    for (const row of this.rows.values()) this.release(row);
    this.rows.clear();
    this.visible.clear();
    clearTimeout(this.clock);
    this.supported = this.available = false;
    this.updateAttachmentMenu();
  }

  receive(message: ChatMessage) {
    if (message.senderId === this.access()?.memberId && this.pending?.clientId === message.clientId) this.discard(false);
  }

  private async choose(file: File) {
    if (!this.supported || !this.access() || this.pending) return;
    this.proposedQuote = this.currentQuote();
    const attempt = ++this.selection;
    this.caption.value = '';
    this.previewError('Preparing photo…');
    this.compose.showModal();
    try {
      const photo = typeof Worker === 'function' && typeof OffscreenCanvas === 'function'
        ? await new Promise<PreparedPhoto>((resolve, reject) => {
          const worker = new Worker(new URL('./photo-worker.ts', import.meta.url), { type: 'module' });
          this.processor = worker;
          worker.onmessage = ({ data }: MessageEvent<{ photo?: PreparedPhoto; error?: string }>) => {
            if (data.photo) resolve(data.photo);
            else reject(new Error(data.error));
          };
          worker.onerror = () => reject(new Error('Could not prepare this photo.'));
          worker.postMessage(file);
        }) : await preparePhoto(file);
      if (attempt !== this.selection) return;
      this.prepared = photo;
      this.previewUrl = URL.createObjectURL(photo.blob);
      this.preview.src = this.previewUrl;
      this.preview.hidden = false;
      this.previewError();
      el<HTMLButtonElement>('chat-photo-send').disabled = !this.available;
    } catch (error) {
      if (attempt === this.selection) this.previewError(error instanceof Error ? error.message : 'Could not open this photo.');
    } finally {
      if (attempt === this.selection) {
        this.processor?.terminate();
        this.processor = undefined;
      }
    }
  }

  private previewError(text = '') {
    const status = el('chat-photo-error');
    status.textContent = text;
    status.hidden = !text;
  }

  private closePreview() {
    this.selection++;
    this.processor?.terminate();
    this.processor = undefined;
    this.prepared = this.proposedQuote = undefined;
    this.preview.removeAttribute('src');
    this.preview.hidden = true;
    if (this.previewUrl) URL.revokeObjectURL(this.previewUrl);
    this.previewUrl = undefined;
    el<HTMLButtonElement>('chat-photo-send').disabled = true;
    if (this.compose.open) this.compose.close();
  }

  private request<T>(pending: Pending, method: string, path: string, body: string | Blob): Promise<T> {
    return new Promise((resolve, reject) => {
      const request = new XMLHttpRequest();
      pending.request = request;
      request.open(method, endpoint(pending.access, path));
      request.timeout = 35_000;
      request.responseType = 'json';
      for (const [key, value] of Object.entries(headers(pending.access))) request.setRequestHeader(key, value);
      request.setRequestHeader('Content-Type', typeof body === 'string' ? 'application/json' : body.type);
      request.onload = () => {
        if (request.status >= 200 && request.status < 300 && request.response) resolve(request.response as T);
        else reject(new Error(request.response?.code ?? 'MEDIA_HTTP'));
      };
      request.onerror = request.ontimeout = request.onabort = () => reject(new Error('MEDIA_HTTP'));
      if (method === 'PUT') request.upload.onprogress = (event) => {
        if (this.pending !== pending || !event.lengthComputable) return;
        pending.progress = event.loaded / event.total;
        const progress = el<HTMLProgressElement>('chat-upload-progress');
        if (progress) progress.value = pending.progress;
      };
      request.send(body);
    });
  }

  private async upload(pending: Pending) {
    if (!this.available || this.pending !== pending) return;
    pending.phase = 'upload';
    pending.progress = undefined;
    this.renderPending();
    try {
      const reservation = await this.request<{ id: string; state: string }>(
        pending, 'POST', '', JSON.stringify({ clientId: pending.clientId, bytes: pending.photo.blob.size }),
      );
      if (this.pending !== pending) {
        if (reservation.state !== 'accepted') this.cancelReservation(pending.access, reservation.id);
        return;
      }
      pending.reservation = reservation.id;
      if (reservation.state === 'reserved') {
        await this.request(pending, 'PUT', '/' + reservation.id, pending.photo.blob);
        if (this.pending !== pending) return;
      }
      pending.phase = 'finalize';
      this.renderPending();
      if (reservation.state !== 'accepted') {
        await this.request(pending, 'POST', `/${reservation.id}/finalize`,
          JSON.stringify({ caption: pending.caption, replyTo: pending.quote?.sequence }));
      }
      if (this.pending !== pending) return;
      pending.phase = 'confirm';
      await new Promise((done) => setTimeout(done, 350));
      if (this.pending === pending) this.recover();
    } catch (error) {
      if (this.pending !== pending) return;
      const code = error instanceof Error ? error.message : 'MEDIA_HTTP';
      if (revoked.includes(code)) {
        this.reset();
        this.recover();
        return;
      }
      const confirm = pending.phase === 'finalize' && code === 'MEDIA_HTTP';
      pending.phase = 'failed';
      pending.error = code;
      if (confirm) this.recover();
    } finally {
      if (this.pending === pending) pending.request = undefined;
      this.renderPending();
    }
  }

  private cancelReservation(access: Access, reservation?: string, clientId?: string) {
    void fetch(endpoint(access, reservation ? '/' + reservation : ''), {
      method: 'DELETE', cache: 'no-store', signal: AbortSignal.timeout(8000),
      headers: { ...headers(access), ...(!reservation && { 'Content-Type': 'application/json' }) },
      body: reservation ? undefined : JSON.stringify({ clientId }),
    }).catch(() => {});
  }

  private discard(cancel = true) {
    const pending = this.pending;
    if (!pending) return;
    this.pending = undefined;
    if (cancel) pending.request?.abort();
    if (cancel && !['finalize', 'confirm'].includes(pending.phase)) {
      this.cancelReservation(pending.access, pending.reservation, pending.clientId);
    }
    URL.revokeObjectURL(pending.url);
    this.renderPending();
  }

  private renderPending() {
    const container = el('chat-photo-pending');
    this.updateAttachmentMenu();
    const pending = this.pending;
    if (!pending) { container.replaceChildren(); return; }
    const row = document.createElement('div');
    row.className = 'chat-message own';
    const bubble = document.createElement('div');
    bubble.className = 'chat-bubble chat-photo-bubble';
    const thumb = thumbnail(pending.photo.width, pending.photo.height);
    const photo = document.createElement('img');
    photo.alt = 'Pending photo';
    photo.src = pending.url;
    thumb.append(photo);
    bubble.append(thumb);
    if (pending.caption) {
      const caption = document.createElement('div');
      caption.textContent = pending.caption;
      bubble.append(caption);
    }
    const status = document.createElement('div');
    status.setAttribute('role', 'status');
    status.textContent = pending.phase === 'failed' ? labels[pending.error!] ?? 'Photo delivery could not be confirmed.'
      : pending.phase === 'upload' ? 'Uploading photo…' : 'Confirming photo…';
    bubble.append(status);
    if (pending.phase === 'upload') {
      const progress = document.createElement('progress');
      progress.id = 'chat-upload-progress';
      progress.setAttribute('aria-label', 'Upload progress');
      if (pending.progress !== undefined) progress.value = pending.progress;
      bubble.append(progress, button('Cancel upload', () => this.discard()));
    } else if (pending.phase === 'failed' || (pending.phase === 'confirm' && this.available)) {
      const retry = button('Retry upload', () => void this.upload(pending));
      retry.disabled = !this.available;
      bubble.append(retry);
      if (pending.error === 'CHAT_QUOTE_UNAVAILABLE') {
        const noQuote = button('Send without quote', () => { pending.quote = undefined; void this.upload(pending); });
        noQuote.disabled = !this.available;
        bubble.append(noQuote);
      }
      bubble.append(button('Discard photo', () => this.discard()));
    }
    row.append(bubble);
    container.replaceChildren(row);
  }

  add(message: ImageMessage, row: HTMLElement, bubble: HTMLElement) {
    bubble.classList.add('chat-photo-bubble');
    const thumb = thumbnail(message.media.width, message.media.height);
    thumb.dataset.photo = message.media.id;
    const img = document.createElement('img');
    img.alt = '';
    const open = button('', () => this.openViewer(entry));
    open.className = 'chat-photo-open';
    open.setAttribute('aria-label', 'Open photo');
    open.hidden = true;
    const retry = button('Retry photo', () => { entry.failed = false; retry.hidden = true; this.pump(); });
    retry.className = 'photo-retry';
    retry.hidden = true;
    const loading = document.createElement('span');
    loading.className = 'visually-hidden';
    loading.textContent = 'Loading photo';
    img.onload = () => { loading.hidden = true; open.hidden = !entry.url; };
    img.onerror = () => {
      if (!entry.url) return;
      this.dropUrl(entry);
      entry.failed = true;
      retry.hidden = false;
    };
    thumb.append(img, loading, open, retry);
    bubble.append(thumb);
    const label = document.createElement('div');
    label.className = 'photo-expiry';
    const entry: PhotoRow = { message, row, thumb, label, img, open, retry };
    this.rows.set(message.media.id, entry);
    this.observer.observe(thumb);
    this.tick();
    return label;
  }

  private pump() {
    const access = this.access();
    if (!access || !this.available) return;
    let active = [...this.rows.values()].filter((row) => row.request).length;
    for (const id of this.visible) {
      if (active >= 3) break;
      const row = this.rows.get(id);
      if (row && !row.url && !row.request && !row.failed && row.message.media.expiresAt > this.now()) {
        active++;
        void this.download(access, row);
      }
    }
  }

  private async download(access: Access, row: PhotoRow) {
    const request = new AbortController();
    row.request = request;
    const { id, size, expiresAt } = row.message.media;
    const timeout = setTimeout(() => request.abort('timeout'), 15_000);
    try {
      const result = await fetch(endpoint(access, '/' + id), {
        headers: headers(access), cache: 'no-store', redirect: 'error',
        signal: request.signal,
      });
      if (!result.ok) {
        const code = (await result.json()).code as string;
        if (revoked.includes(code) && this.rows.get(id) === row) {
          this.reset();
          this.recover();
          return;
        }
        if (code === 'MEDIA_EXPIRED' && this.rows.get(id) === row) {
          this.rows.delete(id);
          this.release(row);
          this.expired(row.message.sequence);
          return;
        }
        throw new Error(code);
      }
      const blob = await result.blob();
      if (blob.size !== size || blob.type !== row.message.media.mime) throw new Error();
      if (this.rows.get(id) !== row || expiresAt <= this.now()) return;
      let total = size;
      for (const cached of this.rows.values()) if (cached.url) total += cached.message.media.size;
      for (const cached of this.rows.values()) {
        if (total <= 12_000_000) break;
        if (!cached.url || cached === this.viewing || this.visible.has(cached.message.media.id)) continue;
        this.dropUrl(cached);
        total -= cached.message.media.size;
      }
      if (total > 12_000_000) throw new Error();
      row.url = URL.createObjectURL(blob);
      row.img.src = row.url;
    } catch {
      if ((!request.signal.aborted || request.signal.reason === 'timeout') && this.rows.get(id) === row && expiresAt > this.now()) {
        row.failed = true;
        row.retry.hidden = false;
      }
    } finally {
      clearTimeout(timeout);
      row.request = undefined;
      this.pump();
    }
  }

  private dropUrl(row: PhotoRow) {
    if (row.url) URL.revokeObjectURL(row.url);
    row.url = undefined;
    row.img.removeAttribute('src');
    row.open.hidden = true;
  }

  private release(row: PhotoRow) {
    if (row === this.viewing) this.closeViewer();
    this.observer.unobserve(row.thumb);
    this.visible.delete(row.message.media.id);
    row.request?.abort();
    this.dropUrl(row);
    row.row.remove();
  }

  tick() {
    clearTimeout(this.clock);
    const now = this.now();
    let delay = 1000;
    for (const [id, row] of this.rows) {
      const remaining = row.message.media.expiresAt - now;
      if (remaining <= 0) {
        this.rows.delete(id);
        this.release(row);
        this.expired(row.message.sequence);
      } else {
        delay = Math.min(delay, remaining);
        const clock = timeLeft(remaining);
        if (row.label.textContent !== '◷ ' + clock) {
          row.label.textContent = '◷ ' + clock;
          row.label.setAttribute('aria-label', 'Photo expiration, ' + clock);
          if (row === this.viewing) el('chat-photo-countdown').textContent = row.label.textContent;
        }
      }
    }
    for (const quote of document.querySelectorAll<HTMLElement>('[data-photo-quote-expiry]')) {
      if (Number(quote.dataset.photoQuoteExpiry) <= now) {
        quote.textContent = 'Photo expired';
        delete quote.dataset.photoQuoteExpiry;
      }
    }
    if (this.rows.size) this.clock = setTimeout(() => this.tick(), delay);
    this.pump();
  }

  private openViewer(row: PhotoRow) {
    this.tick();
    if (!this.available || !row.url || this.viewer.open) return;
    this.viewing = row;
    this.full.src = row.url;
    el('chat-photo-author').replaceChildren(this.author(row.message));
    const caption = el('chat-photo-full-caption');
    caption.hidden = !row.message.body;
    caption.textContent = row.message.body;
    this.zoom.reset();
    el('chat-photo-countdown').textContent = row.label.textContent;
    this.viewer.showModal();
  }

  private closeViewer() {
    this.viewing = undefined;
    this.full.removeAttribute('src');
    el('chat-photo-author').replaceChildren();
    el('chat-photo-full-caption').textContent = '';
    if (this.viewer.open) this.viewer.close();
    this.zoom.reset();
  }
}

class PhotoZoom {
  private readonly touches = new Map<number, PointerEvent>();
  private scale = 1;
  private x = 0;
  private y = 0;
  private origin?: PointerEvent;
  private lastPointerType = '';
  private multi = false;
  private lastTap = 0;

  constructor(private readonly stage: HTMLElement, private readonly image: HTMLImageElement, dismiss: () => void) {
    stage.onpointerdown = (event) => {
      stage.setPointerCapture(event.pointerId);
      this.lastPointerType = event.pointerType;
      if (!this.touches.size) { this.origin = event; this.multi = false; }
      this.touches.set(event.pointerId, event);
      if (this.touches.size > 1) this.multi = true;
    };
    stage.onpointermove = (event) => {
      const previous = this.touches.get(event.pointerId);
      if (!previous) return;
      const other = [...this.touches.values()].find((touch) => touch.pointerId !== event.pointerId);
      if (other) {
        const distance = (p: PointerEvent) => Math.hypot(p.clientX - other.clientX, p.clientY - other.clientY);
        const rect = this.stage.getBoundingClientRect();
        const beforeX = (previous.clientX + other.clientX) / 2 - rect.left - rect.width / 2;
        const beforeY = (previous.clientY + other.clientY) / 2 - rect.top - rect.height / 2;
        const previousScale = this.scale;
        this.scale = Math.max(1, Math.min(4, this.scale * distance(event) / Math.max(1, distance(previous))));
        const ratio = this.scale / previousScale;
        this.x = beforeX - (beforeX - this.x) * ratio + (event.clientX - previous.clientX) / 2;
        this.y = beforeY - (beforeY - this.y) * ratio + (event.clientY - previous.clientY) / 2;
        this.apply();
      } else if (this.scale > 1) {
        this.x += event.clientX - previous.clientX;
        this.y += event.clientY - previous.clientY;
        this.apply();
      }
      this.touches.set(event.pointerId, event);
    };
    stage.onpointerup = (event) => {
      if (!this.touches.delete(event.pointerId) || this.touches.size || this.multi || !this.origin) return;
      const dx = event.clientX - this.origin.clientX;
      const dy = event.clientY - this.origin.clientY;
      if (this.scale === 1 && dy > 90 && dy > Math.abs(dx)) dismiss();
      if (event.pointerType !== 'mouse' && Math.hypot(dx, dy) < 12) {
        const now = performance.now();
        if (this.lastTap && now - this.lastTap < 320) { this.toggle(); this.lastTap = 0; }
        else this.lastTap = now;
      }
    };
    stage.onpointercancel = (event) => { this.touches.delete(event.pointerId); };
    stage.ondblclick = () => { if (this.lastPointerType === 'mouse') this.toggle(); };
  }

  private toggle() { if (this.scale > 1) this.reset(); else this.zoomBy(2.5); }
  zoomBy(factor: number) {
    if (!Number.isFinite(factor)) return;
    this.scale = Math.max(1, Math.min(4, this.scale * factor));
    this.apply();
  }

  reset() {
    this.touches.clear();
    this.lastTap = 0;
    this.scale = 1;
    this.x = this.y = 0;
    this.apply();
  }

  private apply() {
    const { clientWidth, clientHeight } = this.stage;
    const { naturalWidth, naturalHeight } = this.image;
    const fit = naturalWidth && naturalHeight ? Math.min(clientWidth / naturalWidth, clientHeight / naturalHeight) : 0;
    const maxX = Math.max(0, naturalWidth * fit * this.scale - clientWidth) / 2;
    const maxY = Math.max(0, naturalHeight * fit * this.scale - clientHeight) / 2;
    this.x = Math.max(-maxX, Math.min(maxX, this.x));
    this.y = Math.max(-maxY, Math.min(maxY, this.y));
    this.image.style.transform = `translate(${this.x}px, ${this.y}px) scale(${this.scale})`;
  }
}
