import { type ChatEvent, type ChatMessage, type Snapshot, chatBody, chatRetryMs } from '../src/protocol';

type ChatState = 'offline' | 'loading' | 'reconnecting' | 'ready' | 'unavailable';
type ChatRequest = { type: 'chat_sync'; after?: number } | { type: 'chat_send'; clientId: string; body: string };
type Pending = {
  clientId: string; body: string; firstAttempt: number; sending: boolean;
  error?: string; retryAt?: number;
};

const chatElement = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const labels: Record<string, string> = {
  CHAT_INVALID_BODY: 'Use up to 500 characters of plain text.',
  CHAT_INVALID_ID: 'This message could not be sent.',
  CHAT_ID_REUSED: 'This message ID is already in use.',
  CHAT_RATE_LIMIT: 'You’re sending messages too quickly.',
  CHAT_BUFFER_FULL: 'The room’s recent message buffer is full.',
  CHAT_REQUEST_LIMIT: 'Too many requests. Try again shortly.',
  CHAT_NOT_SYNCED: 'Chat is still connecting.',
  CHAT_TEMPORARY: 'Delivery could not be confirmed.',
  CHAT_MEMBERSHIP: 'Your room membership is unavailable.',
  CHAT_ROOM_ENDED: 'This room has ended.',
};

export class WebRoomChat {
  private readonly toggle = chatElement<HTMLButtonElement>('chat-toggle');
  private readonly panel = chatElement('room-chat');
  private readonly history = chatElement('chat-history');
  private readonly messages = chatElement('chat-messages');
  private readonly draft = chatElement<HTMLTextAreaElement>('chat-draft');
  private readonly retry = chatElement<HTMLButtonElement>('chat-retry');
  private state: ChatState = 'offline';
  private memberId?: string;
  private applied?: number;
  private read = 0;
  private incoming = 0;
  private lastMessage?: ChatMessage;
  private replayCount = 0;
  private expiredGap = false;
  private lastError?: string;
  private inputError = '';
  private pending?: Pending;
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
      if (this.state !== 'ready' || this.pending || !this.draft.value.trim()) return;
      let body: string;
      try {
        body = chatBody(this.draft.value);
      } catch {
        this.inputError = labels.CHAT_INVALID_BODY;
        this.render();
        return;
      }
      const clientId = Array.from(crypto.getRandomValues(new Uint32Array(4)), (value) => value.toString(16)).join('-');
      this.pending = { clientId, body, firstAttempt: performance.now(), sending: false };
      this.draft.value = '';
      this.sendPending();
      this.jump();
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
    this.replayCount = 0;
    if (this.state === 'loading') {
      if (!this.send({ type: 'chat_sync', after: this.applied })) {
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
    this.read = this.incoming = this.replayCount = 0;
    this.expiredGap = false;
    this.inputError = this.draft.value = '';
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
        } else {
          clearTimeout(this.syncTimer);
          this.applied = Math.max(this.applied ?? 0, event.highWater);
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
    const bubble = document.createElement('p');
    bubble.className = 'chat-bubble';
    bubble.textContent = message.body;
    row.append(bubble);
    this.messages.append(row);
    this.applied = message.sequence;
    if (!own) this.incoming = message.sequence;
    this.lastMessage = message;
    return true;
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
    this.render();
  }

  private get canRetry() {
    const pending = this.pending;
    if (!pending || pending.sending || this.state !== 'ready') return false;
    if (pending.retryAt !== undefined) return performance.now() >= pending.retryAt;
    return pending.error === 'CHAT_TEMPORARY' && performance.now() - pending.firstAttempt < chatRetryMs;
  }

  private sendPending() {
    const pending = this.pending;
    if (!pending || this.state !== 'ready' || (pending.error && !this.canRetry)) return;
    if (pending.retryAt !== undefined) pending.firstAttempt = performance.now();
    pending.retryAt = undefined;
    pending.error = undefined;
    pending.sending = this.send({ type: 'chat_send', clientId: pending.clientId, body: pending.body });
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
      : this.lastMessage ? '' : 'No messages yet';
    const statusElement = chatElement('chat-status');
    if (statusElement.textContent !== status) statusElement.textContent = status;
    chatElement('chat-sync-retry').hidden = !(this.state === 'unavailable' && this.lastError === 'CHAT_TEMPORARY');
    chatElement<HTMLButtonElement>('chat-send').disabled = this.state !== 'ready' || !!this.pending || !this.draft.value.trim();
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
    chatElement('chat-dismiss').hidden = !pending || pending.sending;
    clearTimeout(this.retryTimer);
    if (!this.retry.hidden && timing > performance.now()) {
      this.retryTimer = setTimeout(() => this.render(), timing - performance.now() + 1);
    }
  }
}
