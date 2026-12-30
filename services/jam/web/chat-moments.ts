import {
  type ChatMessage, type Entry, type MomentCommand, type SongMoment,
  chatBody, chatRetentionMs, maxMomentSegmentMs, momentLabel, momentTime, songMoment,
} from '../src/protocol';

type MomentMessage = Extract<ChatMessage, {kind: 'song_moment'}>;
export type MomentRoom = {
  entry?: Entry | null;
  position: number;
  ready: boolean;
  canControl: boolean;
  offsets: boolean;
  revision?: number;
};

export function momentExcerpt(moment: SongMoment) {
  return `♫ ${moment.track.title} · ${momentLabel(moment)}`;
}

function button(label: string, action: () => void) {
  const element = document.createElement('button');
  element.type = 'button';
  element.textContent = label;
  element.onclick = action;
  return element;
}

export function momentCard(moment: SongMoment) {
  const card = document.createElement('div');
  card.className = 'chat-moment';
  const header = document.createElement('div');
  header.className = 'moment-track';
  const artwork = document.createElement('img');
  artwork.alt = '';
  artwork.loading = 'lazy';
  artwork.src = 'https://i.ytimg.com/vi/' + encodeURIComponent(moment.track.videoId) + '/mqdefault.jpg';
  artwork.onerror = () => artwork.removeAttribute('src');
  const labels = document.createElement('div');
  const title = document.createElement('strong');
  title.textContent = moment.track.title;
  const artist = document.createElement('small');
  artist.textContent = moment.track.artist ?? '';
  const detail = document.createElement('small');
  detail.textContent = momentLabel(moment) +
    (moment.startMs !== undefined && moment.lyrics?.timing === 'synchronized' ? ' · Lyrics' : '');
  labels.append(title, artist, detail);
  header.append(artwork, labels);
  card.append(header);
  if (moment.lyrics) {
    const quote = document.createElement('blockquote');
    if (moment.lyrics.timing === 'manual') {
      const label = document.createElement('small');
      label.textContent = 'Manually selected lyrics';
      quote.append(label);
    }
    for (const line of moment.lyrics.lines) {
      const text = document.createElement('div');
      text.dir = 'auto';
      text.textContent = line;
      quote.append(text);
    }
    card.append(quote);
  }
  return card;
}

export class WebChatMoments {
  private readonly compose = document.getElementById('chat-moment-compose') as HTMLDialogElement;
  private readonly actions = document.getElementById('chat-moment-actions') as HTMLDialogElement;
  private readonly rows = new Map<number, {row: HTMLElement; expires: number}>();
  private timer?: ReturnType<typeof setTimeout>;
  private selected?: MomentMessage;
  private working = false;
  private error = '';
  private composerUpdate?: () => void;

  constructor(
    private readonly now: () => number,
    private readonly current: () => MomentRoom,
    private readonly sendAction: (data: MomentCommand, revision?: number) => Promise<string | undefined>,
    private readonly expired: (sequence: number) => void,
  ) {
    document.addEventListener('visibilitychange', () => this.tick());
    this.actions.onclose = () => { this.selected = undefined; this.actions.replaceChildren(); };
    this.compose.onclose = () => { this.composerUpdate = undefined; this.compose.replaceChildren(); };
  }

  add(message: MomentMessage, row: HTMLElement, bubble: HTMLElement) {
    const expires = message.acceptedAt + chatRetentionMs;
    this.rows.set(message.sequence, {row, expires});
    const card = momentCard(message.moment);
    card.append(button('Open Moment', () => {
      if (!this.rows.has(message.sequence) || this.now() >= expires || this.actions.open) return;
      this.selected = message;
      this.error = '';
      this.renderActions();
      this.actions.showModal();
    }));
    bubble.append(card);
    this.tick();
  }

  update() {
    this.composerUpdate?.();
    if (this.actions.open) this.renderActions();
  }

  reset() {
    clearTimeout(this.timer);
    this.rows.clear();
    this.compose.close();
    this.actions.close();
  }

  private tick() {
    clearTimeout(this.timer);
    const now = this.now();
    let next = Infinity;
    for (const [sequence, {row, expires}] of this.rows) {
      if (expires <= now) {
        if (this.selected?.sequence === sequence) this.actions.close();
        this.rows.delete(sequence);
        row.remove();
        this.expired(sequence);
      } else next = Math.min(next, expires);
    }
    if (next < Infinity) this.timer = setTimeout(() => this.tick(), next - now);
  }

  openComposer(submit: (moment: SongMoment, body: string) => boolean, canSend: () => boolean, replyName?: string) {
    const {entry, position} = this.current();
    if (!entry || !canSend() || this.compose.open) return;
    const {videoId, title, artist, durationMs} = entry;
    const track = {videoId, title, artist, durationMs};
    let edited = false;
    const discard = () => !edited || window.confirm('Discard this moment? Your changes will be lost.');
    this.compose.oncancel = (event) => { if (!discard()) event.preventDefault(); };
    const form = document.createElement('form');
    form.oninput = () => { edited = true; };
    const heading = document.createElement('h2');
    heading.textContent = 'Share a Moment';
    form.append(heading, momentCard({schemaVersion: 1, track}));
    form.querySelector('small:last-child')?.remove();
    const mode = document.createElement('select');
    mode.setAttribute('aria-label', 'Selection mode');
    mode.append(new Option('Moment', 'moment'), new Option('Segment', 'segment'));
    mode.options[1].disabled = durationMs < 1000;
    const start = document.createElement('input');
    const end = document.createElement('input');
    for (const [label, input] of [['Moment timestamp', start], ['Segment end', end]] as const) {
      input.type = 'range';
      input.min = '0';
      input.max = String(durationMs);
      input.step = '1';
      input.setAttribute('aria-label', label);
    }
    start.max = String(Math.max(0, durationMs - 1));
    start.value = String(Math.max(0, Math.min(durationMs - 1, Math.round(position))));
    const time = document.createElement('output');
    time.setAttribute('aria-live', 'polite');
    const caption = document.createElement('textarea');
    caption.setAttribute('aria-label', 'Add a message (optional)');
    caption.placeholder = 'Add a message (optional)';
    caption.rows = 2;
    caption.maxLength = 500;
    const notice = document.createElement('p');
    notice.setAttribute('role', 'status');
    const send = document.createElement('button');
    send.type = 'submit';
    send.className = 'primary';
    send.textContent = 'Share to Jam';
    this.composerUpdate = () => { send.disabled = !canSend(); };
    const update = () => {
      const segment = mode.value === 'segment';
      end.hidden = !segment;
      start.max = String(segment ? durationMs - 1000 : Math.max(0, durationMs - 1));
      start.setAttribute('aria-label', segment ? 'Segment start' : 'Moment timestamp');
      const from = start.valueAsNumber;
      if (segment) {
        const previousEnd = end.valueAsNumber;
        end.min = String(from + 1000);
        end.max = String(Math.min(durationMs, from + maxMomentSegmentMs));
        end.value = String(Math.min(Number(end.max), Math.max(Number(end.min), previousEnd)));
      }
      const fromLabel = momentTime(from);
      const toLabel = momentTime(end.valueAsNumber);
      start.setAttribute('aria-valuetext', fromLabel);
      end.setAttribute('aria-valuetext', toLabel);
      time.textContent = segment ? `${fromLabel}–${toLabel} · ${((end.valueAsNumber - from) / 1000).toFixed(1)} s` : fromLabel;
    };
    mode.onchange = () => {
      if (mode.value === 'segment') end.value = String(Math.min(durationMs, start.valueAsNumber + 12000));
      update();
    };
    start.oninput = end.oninput = update;
    if (replyName) {
      const reply = document.createElement('small');
      reply.textContent = 'Replying to ' + replyName;
      form.append(reply);
    }
    const controls = document.createElement('div');
    controls.className = 'row';
    controls.append(
      button('−5 s', () => { edited = true; start.valueAsNumber -= 5000; update(); }),
      time,
      button('+5 s', () => { edited = true; start.valueAsNumber += 5000; update(); }),
    );
    form.append(mode, controls, start, end, caption, notice, send,
      button('Cancel', () => { if (discard()) this.compose.close(); }));
    form.onsubmit = (event) => {
      event.preventDefault();
      try {
        const body = chatBody(caption.value, true);
        const moment = songMoment({schemaVersion: 1, track, startMs: start.valueAsNumber,
          endMs: mode.value === 'segment' ? end.valueAsNumber : undefined});
        if (submit(moment, body)) this.compose.close();
        else notice.textContent = 'Room chat is unavailable.';
      } catch {
        notice.textContent = 'Check the selected timing and message length.';
      }
    };
    this.compose.replaceChildren(form);
    update();
    this.composerUpdate();
    this.compose.showModal();
  }

  private renderActions() {
    const message = this.selected;
    if (!message) return;
    const {moment, sequence} = message;
    const room = this.current();
    const heading = document.createElement('h2');
    heading.textContent = 'Shared Moment';
    const focused = (document.activeElement as HTMLElement | null)?.dataset.operation;
    const card = momentCard(moment);
    if (message.body) {
      const caption = document.createElement('p');
      caption.textContent = message.body;
      card.append(caption);
    }
    this.actions.replaceChildren(heading, card);
    if (room.ready && room.offsets && this.now() < message.acceptedAt + chatRetentionMs) {
      const matches = room.entry?.videoId === moment.track.videoId;
      const options = new Map<MomentCommand['operation'], string>();
      if (room.canControl) {
        if (matches && moment.startMs !== undefined && moment.startMs < room.entry!.durationMs) {
          options.set('jump', 'Jump to Moment');
        }
        if (!matches && moment.track.durationMs > 0) options.set('now', 'Play Now');
        if (matches || moment.track.durationMs > 0) options.set('next', 'Play Next');
      }
      if (matches || moment.track.durationMs > 0) options.set('append', 'Add to Queue');
      for (const [operation, label] of options) {
        const action = button(label, async () => {
          if (this.working || this.now() >= message.acceptedAt + chatRetentionMs) return;
          const changing = operation === 'jump' || operation === 'now';
          if (changing) {
            const warning = operation === 'jump'
              ? `Jump to ${momentTime(moment.startMs!)}? This will seek playback for everyone in the Jam.`
              : `Play ${moment.track.title} now? This will change playback for everyone in the Jam.`;
            if (!window.confirm(warning)) return;
          }
          const latest = this.current();
          if (!latest.ready || !latest.offsets || (operation !== 'append' && !latest.canControl) ||
              (changing && (latest.revision !== room.revision || latest.entry?.entryId !== room.entry?.entryId))) {
            this.error = 'Playback changed. Choose an action again.';
            this.renderActions();
            return;
          }
          this.working = true;
          this.error = '';
          this.renderActions();
          const error = await this.sendAction({
            operation, sequence, ...(operation === 'jump' && {entryId: room.entry?.entryId}),
          }, room.revision);
          this.working = false;
          if (this.selected !== message) return;
          if (!error) this.actions.close();
          else {
            this.error = error;
            this.renderActions();
          }
        });
        action.dataset.operation = operation;
        action.disabled = this.working;
        this.actions.append(action);
      }
    }
    if (this.error || this.working) {
      const notice = document.createElement('p');
      notice.setAttribute('role', 'status');
      notice.textContent = this.error || 'Waiting for the Jam…';
      this.actions.append(notice);
    }
    this.actions.append(button('Close', () => this.actions.close()));
    if (focused) this.actions.querySelector<HTMLElement>(`[data-operation="${focused}"]`)?.focus();
  }
}
