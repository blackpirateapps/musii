import { type ChatActivity, type ChatEvent, type ChatMessage, type ChatQuote, type Snapshot, chatBody, chatRetryMs } from '../src/protocol';

type ChatState = 'offline' | 'loading' | 'reconnecting' | 'ready' | 'unavailable';
type ChatRequest = { type: 'chat_sync'; after?: number; activityAfter?: number } | { type: 'chat_send'; clientId: string; body: string; replyTo?: number };
type Pending = {
  clientId: string; body: string; firstAttempt: number; sending: boolean;
  error?: string; retryAt?: number; quote?: ChatQuote;
};

const chatElement = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const labels: Record<string, string> = {
  CHAT_INVALID_BODY: 'Use up to 500 characters of plain text.',
  CHAT_INVALID_ID: 'This message could not be sent.',
  CHAT_ID_REUSED: 'This message ID is already in use.',
  CHAT_INVALID_QUOTE: 'This message could not be quoted.',
  CHAT_QUOTE_UNAVAILABLE: 'The quoted message has expired.',
  CHAT_RATE_LIMIT: 'You’re sending messages too quickly.',
  CHAT_BUFFER_FULL: 'The room’s recent message buffer is full.',
  CHAT_REQUEST_LIMIT: 'Too many requests. Try again shortly.',
  CHAT_NOT_SYNCED: 'Chat is still connecting.',
  CHAT_TEMPORARY: 'Delivery could not be confirmed.',
  CHAT_MEMBERSHIP: 'Your room membership is unavailable.',
  CHAT_ROOM_ENDED: 'This room has ended.',
};

const newChatId = () => Array.from(crypto.getRandomValues(new Uint32Array(4)), (value) => value.toString(16)).join('-');

const activityIcons: Record<ChatActivity['kind'], string> = {
  presence: '○', sleepTimer: '☾', settings: '⚙', songTurn: '⇄', track: '♪', queue: '≡',
};

function quotePreview(quote: ChatQuote, composing = false) {
  const preview = document.createElement(composing ? 'div' : 'blockquote');
  preview.className = 'chat-quote';
  const name = document.createElement('strong');
  name.textContent = composing ? 'Replying to ' + quote.senderName : quote.senderName;
  const excerpt = document.createElement('span');
  excerpt.textContent = quote.body;
  preview.append(name, excerpt);
  return preview;
}

export class WebRoomChat {
  private readonly toggle = chatElement<HTMLButtonElement>('chat-toggle');
  private readonly panel = chatElement('room-chat');
  private readonly history = chatElement('chat-history');
  private readonly messages = chatElement('chat-messages');
  private readonly draft = chatElement<HTMLTextAreaElement>('chat-draft');
  private readonly retry = chatElement<HTMLButtonElement>('chat-retry');
  private readonly sendWithoutQuote = chatElement<HTMLButtonElement>('chat-send-without-quote');
  private state: ChatState = 'offline';
  private memberId?: string;
  private applied?: number;
  private activityApplied = 0;
  private read = 0;
  private incoming = 0;
  private lastMessage?: ChatMessage;
  private replayCount = 0;
  private expiredGap = false;
  private lastError?: string;
  private inputError = '';
  private pending?: Pending;
  private quote?: ChatQuote;
  private supportsReplies = false;
  private sendTimer?: ReturnType<typeof setTimeout>;
  private syncTimer?: ReturnType<typeof setTimeout>;
  private retryTimer?: ReturnType<typeof setTimeout>;

  constructor(private readonly send: (request: ChatRequest) => boolean, private readonly recover: () => void) {
    this.toggle.onclick = () => this.setOpen(this.panel.hidden);
    chatElement('chat-close').onclick = () => this.setOpen(false);
    chatElement('chat-new').onclick = () => this.jump();
    chatElement('chat-sync-retry').onclick = recover;
    chatElement('chat-dismiss').onclick = () => this.clearPending();
    this.retry.onclick = () => this.sendPending();
    this.sendWithoutQuote.onclick = () => {
      if (this.state !== 'ready' || this.pending?.error !== 'CHAT_QUOTE_UNAVAILABLE') return;
      this.startPending(this.pending.body);
    };
    chatElement('chat-cancel-quote').onclick = () => {
      this.setQuote();
      this.draft.focus();
    };
    this.history.onscroll = () => this.updateRead();
    this.panel.onkeydown = (event) => {
      if (event.key === 'Escape') this.setOpen(false);
    };
    document.addEventListener('visibilitychange', () => this.updateRead());
    this.draft.oninput = () => {
      this.inputError = '';
      this.render();
    };
    chatElement<HTMLFormElement>('chat-form').onsubmit = (event) => {
      event.preventDefault();
      if (!this.canSend) return;
      let body: string;
      try {
        body = chatBody(this.draft.value);
      } catch {
        this.inputError = labels.CHAT_INVALID_BODY;
        this.render();
        return;
      }
      const quote = this.quote;
      this.draft.value = '';
      this.setQuote();
      this.startPending(body, quote);
    };
  }

  get diagnostics() {
    return { state: this.state, lastAppliedSequence: this.applied, replayCount: this.replayCount, lastError: this.lastError };
  }

  updateRoom(snapshot: Snapshot | undefined) {
    const count = snapshot?.members.length ?? 0;
    chatElement('chat-participants').textContent = count + (count === 1 ? ' participant' : ' participants');
    const track = snapshot?.currentTrack;
    chatElement('chat-track').textContent = track
      ? [track.title, track.artist].filter(Boolean).join(' · ') : 'Nothing playing';
  }

  start() {
    this.state = 'loading';
    this.render();
  }

  connect(snapshot: Snapshot, memberId: string) {
    this.memberId = memberId;
    this.state = snapshot.chat === true ? 'loading' : 'unavailable';
    this.supportsReplies = snapshot.chatReplies === true;
    this.replayCount = 0;
    if (this.state === 'loading') {
      if (!this.send({
        type: 'chat_sync', after: this.applied,
        activityAfter: snapshot.chatActivity ? this.activityApplied : undefined,
      })) {
        this.disconnect();
        return;
      }
      this.syncTimer = setTimeout(() => this.syncFailed('CHAT_TEMPORARY'), 7000);
    }
    this.render();
  }

  disconnect() {
    clearTimeout(this.syncTimer);
    clearTimeout(this.sendTimer);
    this.state = 'reconnecting';
    if (this.pending?.sending) {
      this.pending.sending = false;
      this.pending.error = 'CHAT_TEMPORARY';
    }
    this.render();
  }

  reset() {
    this.state = 'offline';
    this.memberId = undefined;
    this.applied = this.lastMessage = this.lastError = undefined;
    this.activityApplied = 0;
    this.read = this.incoming = this.replayCount = 0;
    this.expiredGap = false;
    this.inputError = this.draft.value = '';
    this.supportsReplies = false;
    this.setQuote();
    clearTimeout(this.syncTimer);
    this.messages.replaceChildren();
    this.clearPending();
    this.setOpen(false, false);
  }

  receive(event: ChatEvent) {
    switch (event.type) {
      case 'chat_replay':
        if (this.state !== 'loading') return;
        if ('messages' in event) {
          const follow = this.nearBottom;
          for (const message of event.messages) {
            if (this.add(message)) this.replayCount++;
          }
          if (follow) this.jump();
        } else if ('activities' in event) {
          const follow = this.nearBottom;
          for (const activity of event.activities) this.addActivity(activity);
          if (follow) this.jump();
        } else {
          clearTimeout(this.syncTimer);
          this.applied = Math.max(this.applied ?? 0, event.highWater);
          this.activityApplied = Math.max(this.activityApplied, event.activityHighWater ?? 0);
          this.expiredGap = event.expiredGap;
          this.state = 'ready';
        }
        break;
      case 'chat_message':
        if (this.state !== 'ready') return;
        if (event.message.sequence > (this.applied ?? 0) + 1) {
          this.disconnect();
          this.recover();
          return;
        }
        const follow = this.nearBottom;
        this.add(event.message);
        if (follow) this.jump();
        break;
      case 'chat_activity': {
        if (this.state !== 'ready') return;
        if (event.activity.sequence > this.activityApplied + 1) {
          this.disconnect();
          this.recover();
          return;
        }
        const follow = this.nearBottom;
        this.addActivity(event.activity);
        if (follow) this.jump();
        break;
      }
      case 'chat_ack':
        if (this.pending?.clientId !== event.clientId) return;
        if (event.sequence > (this.applied ?? 0)) {
          this.disconnect();
          this.recover();
          return;
        }
        this.clearPending();
        break;
      case 'chat_error':
        this.lastError = event.code;
        if (!event.clientId && this.state === 'loading') {
          this.syncFailed(event.code);
        } else if (event.clientId && this.pending?.clientId === event.clientId) {
          clearTimeout(this.sendTimer);
          this.pending.sending = false;
          this.pending.error = event.code;
          if (event.retryAfterMs !== undefined) {
            this.pending.retryAt = performance.now() + event.retryAfterMs;
          }
        }
        break;
    }
    this.updateRead();
  }

  private syncFailed(code: string) {
    clearTimeout(this.syncTimer);
    this.lastError = code;
    this.state = 'unavailable';
    this.render();
  }

  private addActivity(activity: ChatActivity) {
    if (activity.sequence <= this.activityApplied) return;
    const row = document.createElement('div');
    row.className = 'chat-activity';
    const icon = document.createElement('span');
    icon.setAttribute('aria-hidden', 'true');
    icon.textContent = activityIcons[activity.kind] ?? '·';
    const text = document.createElement('span');
    text.textContent = activity.text;
    row.append(icon, text);
    this.messages.append(row);
    this.lastMessage = undefined;
    this.activityApplied = activity.sequence;
  }

  private add(message: ChatMessage): boolean {
    const own = this.memberId === message.senderId;
    if (own && this.pending?.clientId === message.clientId) this.clearPending();
    if (message.sequence <= (this.applied ?? 0)) return false;
    const row = document.createElement('div');
    row.className = 'chat-message' + (own ? ' own' : '');
    const showTime = !this.lastMessage || message.acceptedAt - this.lastMessage.acceptedAt >= 5 * 60_000;
    if (showTime || this.lastMessage?.senderId !== message.senderId) {
      const meta = document.createElement('span');
      meta.className = 'chat-meta';
      const time = new Date(message.acceptedAt).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
      meta.textContent = [own ? 'You' : message.senderName, showTime ? time : ''].filter(Boolean).join(' · ');
      row.append(meta);
    }
    const bubble = document.createElement('div');
    bubble.className = 'chat-bubble';
    if (message.quote) bubble.append(quotePreview(message.quote));
    const text = document.createElement('div');
    text.textContent = message.body;
    bubble.append(text);
    const entry = document.createElement('div');
    entry.className = 'chat-entry';
    const reply = document.createElement('button');
    reply.className = 'chat-reply-button';
    reply.type = 'button';
    reply.setAttribute('aria-label', 'Reply to ' + message.senderName);
    reply.title = 'Reply';
    reply.textContent = '↶';
    const selectQuote = () => {
      if (!this.canQuote) return;
      const follow = this.nearBottom;
      const { sequence, senderName, body } = message;
      this.setQuote({ sequence, senderName, body });
      this.draft.focus({ preventScroll: true });
      if (follow) this.jump();
    };
    reply.onclick = selectQuote;
    entry.append(bubble, reply);
    row.append(entry);
    this.bindQuoteSwipe(row, selectQuote);
    this.messages.append(row);
    this.applied = message.sequence;
    if (!own) this.incoming = message.sequence;
    this.lastMessage = message;
    return true;
  }

  private bindQuoteSwipe(row: HTMLElement, selectQuote: () => void) {
    let start: { pointer: number; x: number; y: number } | undefined;
    let distance = 0;
    const reset = () => {
      start = undefined;
      distance = 0;
      row.removeAttribute('data-swiping');
      row.style.removeProperty('--quote-offset');
    };
    row.onpointerdown = (event) => {
      if (!this.canQuote || !event.isPrimary || event.pointerType === 'mouse' ||
          (event.target instanceof Element && event.target.closest('button'))) return;
      start = { pointer: event.pointerId, x: event.clientX, y: event.clientY };
    };
    row.onpointermove = (event) => {
      if (start?.pointer !== event.pointerId) return;
      const dx = event.clientX - start.x;
      const dy = Math.abs(event.clientY - start.y);
      if (dy > 10 && dy > Math.abs(dx)) return reset();
      distance = Math.min(64, Math.max(0, dx));
      row.toggleAttribute('data-swiping', distance > 0);
      row.style.setProperty('--quote-offset', distance + 'px');
    };
    row.onpointerup = (event) => {
      if (start?.pointer !== event.pointerId) return;
      const complete = distance >= 48;
      reset();
      if (complete) selectQuote();
    };
    row.onpointercancel = reset;
    row.onlostpointercapture = reset;
  }

  private get canQuote() {
    return this.supportsReplies && this.state === 'ready';
  }

  private get canSend() {
    return this.state === 'ready' && !this.pending && (!this.quote || this.supportsReplies) && !!this.draft.value.trim();
  }

  private setQuote(quote?: ChatQuote) {
    this.quote = quote;
    chatElement('chat-reply').hidden = !quote;
    chatElement('chat-reply-preview').replaceChildren(...(quote ? [quotePreview(quote, true)] : []));
    this.render();
  }

  private startPending(body: string, quote?: ChatQuote) {
    this.pending = { clientId: newChatId(), body, quote, firstAttempt: performance.now(), sending: false };
    const preview = chatElement('chat-pending-quote');
    preview.hidden = !quote;
    preview.replaceChildren(...(quote ? [quotePreview(quote)] : []));
    this.sendPending();
    this.jump();
  }

  private get nearBottom() {
    return this.history.scrollHeight - this.history.scrollTop - this.history.clientHeight <= 40;
  }

  private setOpen(open: boolean, restoreFocus = true) {
    this.panel.hidden = !open;
    this.toggle.setAttribute('aria-expanded', String(open));
    if (open) {
      this.jump();
      chatElement('chat-title').focus();
    } else if (restoreFocus) {
      this.toggle.focus();
    }
    this.render();
  }

  private jump() {
    if (this.panel.hidden) return;
    this.history.scrollTop = this.history.scrollHeight;
    this.updateRead();
  }

  private updateRead() {
    if (this.state === 'ready' && !this.panel.hidden && !document.hidden && this.nearBottom) {
      this.read = this.applied ?? this.read;
    }
    this.render();
  }

  private clearPending() {
    clearTimeout(this.sendTimer);
    this.pending = undefined;
    chatElement('chat-pending-quote').replaceChildren();
    this.render();
  }

  private get canRetry() {
    const pending = this.pending;
    if (!pending || pending.sending || this.state !== 'ready' || (pending.quote && !this.supportsReplies)) return false;
    if (pending.retryAt !== undefined) return performance.now() >= pending.retryAt;
    return pending.error === 'CHAT_TEMPORARY' && performance.now() - pending.firstAttempt < chatRetryMs;
  }

  private sendPending() {
    const pending = this.pending;
    if (!pending || this.state !== 'ready' || (pending.error && !this.canRetry)) return;
    if (pending.retryAt !== undefined) pending.firstAttempt = performance.now();
    pending.retryAt = undefined;
    pending.error = undefined;
    pending.sending = this.send({
      type: 'chat_send', clientId: pending.clientId, body: pending.body, replyTo: pending.quote?.sequence,
    });
    if (pending.sending) {
      this.sendTimer = setTimeout(() => {
        pending.sending = false;
        pending.error = 'CHAT_TEMPORARY';
        this.render();
      }, 5000);
    } else {
      pending.error = 'CHAT_TEMPORARY';
    }
    this.render();
  }

  private render() {
    const unread = this.incoming > this.read;
    chatElement('chat-unread').hidden = !unread;
    this.toggle.setAttribute('aria-label', unread ? 'Chat, unread messages' : 'Chat');
    chatElement('chat-new').hidden = !unread || this.nearBottom;
    const status = this.state === 'loading' ? 'Loading chat…'
      : this.state === 'reconnecting' ? 'Reconnecting…'
      : this.state !== 'ready' ? 'Chat unavailable'
      : this.expiredGap ? 'Some earlier messages expired'
      : this.messages.childElementCount ? '' : 'No messages yet';
    const statusElement = chatElement('chat-status');
    if (statusElement.textContent !== status) statusElement.textContent = status;
    chatElement('chat-sync-retry').hidden = !(this.state === 'unavailable' && this.lastError === 'CHAT_TEMPORARY');
    this.panel.toggleAttribute('data-chat-replies', this.canQuote);
    chatElement<HTMLButtonElement>('chat-send').disabled = !this.canSend;
    const pending = this.pending;
    chatElement('chat-pending').hidden = !pending;
    const pendingBody = chatElement('chat-pending-body');
    if (pendingBody.textContent !== (pending?.body ?? '')) pendingBody.textContent = pending?.body ?? '';
    const feedback = pending?.sending ? 'Sending…' : pending?.error ? labels[pending.error] : this.inputError;
    chatElement('chat-send-status').hidden = !feedback;
    const feedbackElement = chatElement('chat-feedback');
    if (feedbackElement.textContent !== (feedback ?? '')) feedbackElement.textContent = feedback ?? '';
    const timing = pending?.retryAt ?? ((pending?.firstAttempt ?? 0) + chatRetryMs);
    this.retry.hidden = !pending || pending.sending ||
      (pending.retryAt === undefined && (pending.error !== 'CHAT_TEMPORARY' || timing <= performance.now()));
    this.retry.disabled = !this.canRetry;
    this.sendWithoutQuote.hidden = pending?.error !== 'CHAT_QUOTE_UNAVAILABLE';
    this.sendWithoutQuote.disabled = this.state !== 'ready';
    chatElement('chat-dismiss').hidden = !pending || pending.sending;
    clearTimeout(this.retryTimer);
    if (!this.retry.hidden && timing > performance.now()) {
      this.retryTimer = setTimeout(() => this.render(), timing - performance.now() + 1);
    }
  }
}
