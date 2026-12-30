import {
  type ChatActivity, type ChatEvent, type ChatMessage, type ChatQuote, type MemberView, type Snapshot, type SongMoment, type MomentCommand,
  chatBody, chatRetentionMs, chatRetryMs, chatTypingIdleMs, chatTypingLeaseMs, chatTypingRefreshMs,
} from '../src/protocol';
import { momentCard, momentExcerpt, type MomentRoom, WebChatMoments } from './chat-moments';
import { type PhotoAccess, WebChatPhotos } from './chat-photos';

type ChatState = 'offline' | 'loading' | 'reconnecting' | 'ready' | 'unavailable';
type ChatRequest =
  | { type: 'chat_sync'; after?: number; activityAfter?: number }
  | { type: 'chat_send'; clientId: string; body: string; replyTo?: number; moment?: SongMoment }
  | { type: 'chat_typing'; active: boolean };
type Pending = {
  clientId: string; body: string; firstAttempt: number; sending: boolean;
  error?: string; retryAt?: number; quote?: ChatQuote; moment?: SongMoment;
};

const chatElement = <T extends HTMLElement = HTMLElement>(id: string) => document.getElementById(id) as T;
const typerNames = new Intl.ListFormat('en');
const labels: Record<string, string> = {
  CHAT_INVALID_MOMENT: 'This moment could not be shared.',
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
  if (quote.photoExpiresAt !== undefined) excerpt.dataset.photoQuoteExpiry = String(quote.photoExpiresAt);
  preview.append(name, excerpt);
  return preview;
}

export class WebRoomChat {
  readonly photos: WebChatPhotos;
  private readonly moments: WebChatMoments;
  private readonly toggle = chatElement<HTMLButtonElement>('chat-toggle');
  private readonly panel = chatElement('room-chat');
  private readonly history = chatElement('chat-history');
  private readonly messages = chatElement('chat-messages');
  private readonly draft = chatElement<HTMLTextAreaElement>('chat-draft');
  private readonly retry = chatElement<HTMLButtonElement>('chat-retry');
  private readonly sendWithoutQuote = chatElement<HTMLButtonElement>('chat-send-without-quote');
  private readonly typingLeases = new Map<string, { expires: number; timer: ReturnType<typeof setTimeout> }>();
  private members: MemberView[] = [];
  private visibleTypers = '';
  private typingIdle?: ReturnType<typeof setTimeout>;
  private nextTypingRefresh = 0;
  private state: ChatState = 'offline';
  private memberId?: string;
  private applied?: number;
  private activityApplied = 0;
  private read = 0;
  private incoming = 0;
  private readonly incomingSequences = new Set<number>();
  private lastMessage?: ChatMessage;
  private replayCount = 0;
  private expiredGap = false;
  private lastError?: string;
  private inputError = '';
  private pending?: Pending;
  private quote?: ChatQuote;
  private supportsReplies = false;
  private supportsTyping = false;
  private supportsImages = false;
  private supportsMoments = false;
  private sendTimer?: ReturnType<typeof setTimeout>;
  private syncTimer?: ReturnType<typeof setTimeout>;
  private retryTimer?: ReturnType<typeof setTimeout>;

  constructor(
    private readonly send: (request: ChatRequest) => boolean,
    private readonly recover: () => void,
    private readonly avatar: (member: MemberView) => HTMLElement,
    private readonly name: (member: MemberView) => string,
    photoAccess: () => PhotoAccess | undefined,
    private readonly now: () => number,
    private readonly momentRoom: () => MomentRoom,
    momentAction: (data: MomentCommand, revision?: number) => Promise<string | undefined>,
  ) {
    this.photos = new WebChatPhotos(
      photoAccess, now, () => this.quote,
      (quote) => { if (quote === this.quote) this.setQuote(); },
      (sequence) => this.removeExpired(sequence),
      recover, () => this.jump(),
      (message) => {
        const author = document.createDocumentFragment();
        author.append(this.messageAvatar(message));
        const title = document.createElement('span');
        title.textContent = message.senderName;
        const time = document.createElement('small');
        time.className = 'photo-sent';
        time.textContent = new Date(message.acceptedAt).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
        title.append(time);
        author.append(title);
        return author;
      },
    );
    this.moments = new WebChatMoments(now, momentRoom, momentAction, (sequence) => this.removeExpired(sequence));
    chatElement('chat-share-moment').onclick = () => {
      this.photos.closeMenu();
      const quote = this.quote;
      this.moments.openComposer((moment, body) => {
        if (!this.canShareMoment) return false;
        this.stopTyping();
        this.startPending(body, quote, moment);
        return true;
      }, () => this.canShareMoment, quote?.senderName);
    };
    this.toggle.onclick = () => this.setOpen(this.panel.hidden);
    chatElement('chat-close').onclick = () => this.setOpen(false);
    chatElement('chat-new').onclick = () => this.jump();
    chatElement('chat-sync-retry').onclick = recover;
    chatElement('chat-dismiss').onclick = () => this.clearPending();
    this.retry.onclick = () => this.sendPending();
    this.sendWithoutQuote.onclick = () => {
      if (this.state !== 'ready' || this.pending?.error !== 'CHAT_QUOTE_UNAVAILABLE') return;
      const { body, quote, moment } = this.pending;
      if (moment && quote === this.quote) this.setQuote();
      this.startPending(body, undefined, moment);
    };
    chatElement('chat-cancel-quote').onclick = () => {
      this.setQuote();
      this.draft.focus();
    };
    this.history.onscroll = () => this.updateRead();
    this.panel.onkeydown = (event) => {
      if (event.key !== 'Escape') return;
      if (this.photos.closeMenu()) chatElement('chat-attach').focus();
      else this.setOpen(false);
    };
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) this.stopTyping();
      this.updateRead();
    });
    this.draft.oninput = () => {
      this.inputError = '';
      this.updateTyping();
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
      this.stopTyping();
      this.draft.value = '';
      this.setQuote();
      this.startPending(body, quote);
    };
  }

  get diagnostics() {
    return { state: this.state, lastAppliedSequence: this.applied, replayCount: this.replayCount, lastError: this.lastError };
  }

  updateRoom(snapshot: Snapshot | undefined, refreshAvatars = false) {
    const images = snapshot?.chatImages === true;
    if (images !== this.supportsImages) {
      this.supportsImages = images;
      this.photos.enable(images, this.state === 'ready');
    }
    const momentsChanged = this.supportsMoments !== (snapshot?.chatSongMoments === true);
    this.supportsMoments = snapshot?.chatSongMoments === true;
    if (this.supportsMoments || momentsChanged) this.renderMomentControls();
    this.members = snapshot?.members ?? [];
    const count = this.members.length;
    chatElement('chat-participants').textContent = count + (count === 1 ? ' participant' : ' participants');
    const track = snapshot?.currentTrack;
    chatElement('chat-track').textContent = track
      ? [track.title, track.artist].filter(Boolean).join(' · ') : 'Nothing playing';
    this.renderTyping(refreshAvatars);
  }

  start() {
    this.state = 'loading';
    this.render();
  }

  connect(snapshot: Snapshot, memberId: string) {
    this.resetTyping();
    this.memberId = memberId;
    this.state = snapshot.chat === true ? 'loading' : 'unavailable';
    this.supportsReplies = snapshot.chatReplies === true;
    this.supportsTyping = snapshot.chatTyping === true;
    this.supportsImages = snapshot.chatImages === true;
    this.supportsMoments = snapshot.chatSongMoments === true;
    this.photos.enable(this.supportsImages, false);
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
    this.resetTyping();
    clearTimeout(this.syncTimer);
    clearTimeout(this.sendTimer);
    this.state = 'reconnecting';
    this.photos.enable(this.supportsImages, false);
    if (this.pending?.sending) {
      this.pending.sending = false;
      this.pending.error = 'CHAT_TEMPORARY';
    }
    this.render();
  }

  reset() {
    this.moments.reset();
    this.supportsMoments = false;
    this.photos.reset();
    this.incomingSequences.clear();
    this.supportsImages = false;
    this.resetTyping();
    this.state = 'offline';
    this.memberId = undefined;
    this.applied = this.lastMessage = this.lastError = undefined;
    this.activityApplied = 0;
    this.read = this.incoming = this.replayCount = 0;
    this.expiredGap = false;
    this.inputError = this.draft.value = '';
    this.supportsReplies = false;
    this.supportsTyping = false;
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
          this.photos.enable(this.supportsImages, true);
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
        this.removeTyper(event.message.senderId);
        this.add(event.message);
        if (follow) this.jump();
        break;
      case 'chat_typing':
        if (this.supportsTyping && this.state === 'ready' && event.memberId !== this.memberId) {
          this.receiveTyping(event.memberId, event.active);
        }
        return;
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
        this.confirmPending();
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
    this.resetTyping();
    clearTimeout(this.syncTimer);
    this.lastError = code;
    this.state = 'unavailable';
    this.photos.enable(this.supportsImages, false);
    this.render();
  }

  private updateTyping() {
    if (!this.supportsTyping || this.state !== 'ready') return;
    if (!this.draft.value.trim() || this.panel.hidden || document.hidden) {
      this.stopTyping();
      return;
    }
    const now = performance.now();
    if (now >= this.nextTypingRefresh) {
      if (!this.send({ type: 'chat_typing', active: true })) {
        this.clearTypingTimer();
        return;
      }
      this.nextTypingRefresh = now + chatTypingRefreshMs;
    }
    clearTimeout(this.typingIdle);
    this.typingIdle = setTimeout(() => this.stopTyping(), chatTypingIdleMs);
  }

  private stopTyping() {
    const wasTyping = this.typingIdle !== undefined;
    this.clearTypingTimer();
    if (wasTyping && this.state === 'ready') this.send({ type: 'chat_typing', active: false });
  }

  private clearTypingTimer() {
    clearTimeout(this.typingIdle);
    this.typingIdle = undefined;
    this.nextTypingRefresh = 0;
  }

  private receiveTyping(memberId: string, active: boolean) {
    if (active === false) {
      this.removeTyper(memberId);
      return;
    }
    if (active !== true) return;
    clearTimeout(this.typingLeases.get(memberId)?.timer);
    this.typingLeases.set(memberId, {
      expires: performance.now() + chatTypingLeaseMs,
      timer: setTimeout(() => this.removeTyper(memberId), chatTypingLeaseMs),
    });
    this.renderTyping();
  }

  private removeTyper(memberId: string) {
    const lease = this.typingLeases.get(memberId);
    if (!lease) return;
    clearTimeout(lease.timer);
    this.typingLeases.delete(memberId);
    this.renderTyping();
  }

  private resetTyping() {
    this.clearTypingTimer();
    for (const lease of this.typingLeases.values()) clearTimeout(lease.timer);
    this.typingLeases.clear();
  }

  private renderTyping(refreshAvatars = false) {
    const now = performance.now();
    const typers = this.state === 'ready' && !this.panel.hidden && !document.hidden && this.nearBottom
      ? this.members.filter((member) => member.connected && (this.typingLeases.get(member.memberId)?.expires ?? 0) > now)
      : [];
    const signature = typers.map((member) => member.memberId).join(' ');
    if (signature !== this.visibleTypers || (signature && refreshAvatars)) {
      this.visibleTypers = signature;
      chatElement('chat-typing-avatars').replaceChildren(...typers.map((member) => {
        const avatar = this.avatar(member);
        avatar.title = this.name(member);
        return avatar;
      }));
    }
    chatElement('chat-typing').hidden = typers.length === 0;
    const names = typers.map(this.name);
    const label = names.length ? typerNames.format(names) + (names.length === 1 ? ' is typing' : ' are typing') : '';
    const status = chatElement('chat-typing-status');
    if (status.textContent !== label) status.textContent = label;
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

  private messageAvatar(message: ChatMessage) {
    const member = this.members.find(({ memberId }) => memberId === message.senderId);
    if (member) return this.avatar(member);
    const fallback = document.createElement('span');
    fallback.className = 'member-avatar';
    fallback.textContent = [...message.senderName][0]?.toUpperCase() ?? '?';
    return fallback;
  }

  private add(message: ChatMessage): boolean {
    const own = this.memberId === message.senderId;
    if (own && this.pending?.clientId === message.clientId) this.confirmPending();
    this.photos.receive(message);
    if (message.sequence <= (this.applied ?? 0)) return false;
    this.applied = message.sequence;
    if ((message.media && message.media.expiresAt <= this.now()) ||
        (message.kind === 'song_moment' && message.acceptedAt + chatRetentionMs <= this.now())) return false;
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
    const expiration = message.kind === 'image' ? this.photos.add(message, row, bubble) : undefined;
    if (message.kind === 'song_moment') this.moments.add(message, row, bubble);
    if (message.body) {
      const text = document.createElement('div');
      text.textContent = message.body;
      bubble.append(text);
    }
    if (expiration) bubble.append(expiration);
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
      this.setQuote(message.media ? { sequence, senderName, body: 'Photo', photoExpiresAt: message.media.expiresAt } : { sequence, senderName, body: message.moment ? momentExcerpt(message.moment) : body });
      this.draft.focus({ preventScroll: true });
      if (follow) this.jump();
    };
    reply.onclick = selectQuote;
    if (message.media && !own) {
      const avatar = document.createElement('span');
      avatar.className = 'chat-photo-avatar';
      if (showTime || this.lastMessage?.senderId !== message.senderId) avatar.append(this.messageAvatar(message));
      entry.append(avatar);
    }
    entry.append(bubble, reply);
    row.append(entry);
    this.bindQuoteSwipe(row, selectQuote);
    this.messages.append(row);
    if (!own) {
      this.incoming = message.sequence;
      if (message.sequence > this.read) this.incomingSequences.add(message.sequence);
    }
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

  private removeExpired(sequence: number) {
    this.incomingSequences.delete(sequence);
    this.incoming = Math.max(0, ...this.incomingSequences);
    if (this.lastMessage?.sequence === sequence) this.lastMessage = undefined;
    this.render();
  }

  private get canShareMoment() {
    return this.state === 'ready' && this.supportsMoments && !this.pending && this.momentRoom().ready;
  }

  private renderMomentControls() {
    const link = chatElement<HTMLButtonElement>('chat-share-moment');
    link.hidden = !this.supportsMoments;
    link.disabled = !this.canShareMoment || !this.momentRoom().entry;
    this.photos.updateAttachmentMenu();
    this.moments.update();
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

  private startPending(body: string, quote?: ChatQuote, moment?: SongMoment) {
    this.pending = { clientId: newChatId(), body, quote, moment, firstAttempt: performance.now(), sending: false };
    const card = chatElement('chat-pending-body');
    card.replaceChildren(...(moment ? [momentCard(moment)] : []), document.createTextNode(body));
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
    if (!open) { this.stopTyping(); this.photos.closeMenu(); }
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
      this.incomingSequences.clear();
    }
    this.render();
  }

  private confirmPending() {
    if (this.pending?.moment && this.pending.quote === this.quote) this.setQuote();
    this.clearPending();
  }

  private clearPending() {
    clearTimeout(this.sendTimer);
    this.pending = undefined;
    chatElement('chat-pending-quote').replaceChildren();
    chatElement('chat-pending-body').replaceChildren();
    this.render();
  }

  private get canRetry() {
    const pending = this.pending;
    if (!pending || pending.sending || (pending.moment && !this.supportsMoments) || this.state !== 'ready' || (pending.quote && !this.supportsReplies)) return false;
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
      type: 'chat_send', clientId: pending.clientId, body: pending.body, replyTo: pending.quote?.sequence, moment: pending.moment,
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
    this.renderTyping();
    this.renderMomentControls();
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
