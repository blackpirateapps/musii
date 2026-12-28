import { type Snapshot, type SongReaction, type SongReactionEvent, type SongReactionState, songReactionIds } from '../src/protocol';

const options: Record<SongReaction, [emoji: string, label: string]> = {
  love: ['❤️', 'Love'],
  fire: ['🔥', 'Banger'],
  emotional: ['😭', 'Emotional'],
  vibing: ['🎶', 'Vibing'],
  appreciation: ['👏', 'Appreciation'],
  chill: ['😴', 'Chill'],
};
const feedbackMs = 3000;

export class WebSongReactions {
  private readonly section = document.getElementById('song-reactions')!;
  private readonly feedback = document.getElementById('reaction-feedback')!;
  private readonly reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');
  private readonly buttons = new Map<SongReaction, { button: HTMLButtonElement; count: HTMLElement }>();
  private readonly badges = new Map<string, { node: HTMLElement; timer: ReturnType<typeof setTimeout> }>();
  private supported = false;
  private online = false;
  private state?: SongReactionState;
  private pending?: { id: string; reaction: SongReaction | null };
  private queued?: { reaction: SongReaction | null };
  private timeout?: ReturnType<typeof setTimeout>;
  private feedbackTimer?: ReturnType<typeof setTimeout>;
  private feedbackMember?: string;

  constructor(private readonly send: (frame: unknown) => boolean) {
    const container = document.getElementById('reaction-buttons')!;
    for (const id of songReactionIds) {
      const button = document.createElement('button');
      button.type = 'button';
      const emoji = document.createElement('span');
      emoji.className = 'reaction-emoji';
      emoji.textContent = options[id][0];
      const count = document.createElement('span');
      count.className = 'reaction-count';
      button.append(emoji, count);
      button.onclick = () => {
        if (!this.enabled) return;
        if (!this.reducedMotion.matches) {
          button.getAnimations().forEach((animation) => animation.cancel());
          button.animate([{ scale: '1' }, { scale: '.93' }, { scale: '1' }], { duration: 200, easing: 'ease-out' });
        }
        const reaction = this.selected === id ? null : id;
        if (this.pending) this.queued = { reaction };
        else this.submit(reaction);
        this.render();
      };
      this.buttons.set(id, { button, count });
      container.append(button);
    }
  }

  sync(room: Snapshot | undefined) {
    const previousRound = this.state?.roundId;
    this.supported = room?.songReactions === true;
    this.state = this.supported ? room?.songReactionState ?? undefined : undefined;
    if (previousRound !== this.state?.roundId || !room) {
      this.clearPending();
      this.clearFlashes();
    } else {
      const members = new Set(room.members.map((member) => member.memberId));
      for (const id of this.badges.keys()) {
        if (!members.has(id)) this.removeBadge(id);
      }
      if (this.feedbackMember && !members.has(this.feedbackMember)) this.hideFeedback();
    }
    this.render();
  }

  setOnline(online: boolean) {
    if (online === this.online) return;
    this.online = online;
    this.render();
  }

  disconnect() {
    this.online = false;
    this.clearPending();
    this.clearFlashes();
    this.render();
  }

  attachBadge(memberId: string, avatar: HTMLElement) {
    const badge = this.badges.get(memberId);
    if (badge) avatar.append(badge.node);
  }

  receive(frame: SongReactionEvent) {
    if (!this.state) return;
    const acknowledges = frame.commandId !== undefined && frame.commandId === this.pending?.id;
    if (frame.type === 'song_reaction_error') {
      if (!acknowledges) return;
      if (frame.state) this.accept(frame.state);
      this.clearPending();
    } else {
      if (!this.accept(frame)) return;
      if (frame.change && this.online) {
        const { memberId, displayName, reaction } = frame.change;
        if (reaction) this.flash(memberId, displayName, options[reaction][0]);
        else {
          this.removeBadge(memberId);
          if (this.feedbackMember === memberId) this.hideFeedback();
        }
      }
      if (acknowledges) {
        const queued = this.queued;
        this.clearPending();
        if (queued && this.enabled && queued.reaction !== this.state.selected) this.submit(queued.reaction);
      }
    }
    this.render();
  }

  private accept(state: SongReactionState) {
    if (state.roundId !== this.state?.roundId || state.entryId !== this.state.entryId ||
        state.version < this.state.version) return false;
    this.state = state;
    return true;
  }

  private get enabled() { return this.online && this.supported && !!this.state; }

  private get selected() {
    if (this.queued) return this.queued.reaction;
    if (this.pending) return this.pending.reaction;
    return this.state?.selected;
  }

  private submit(reaction: SongReaction | null) {
    const { roundId, entryId, version } = this.state!;
    const commandId = crypto.randomUUID();
    const frame = { type: 'song_react', commandId, roundId, entryId, expectedVersion: version, reaction };
    this.pending = { id: commandId, reaction };
    if (!this.send(frame)) {
      this.clearPending();
      return;
    }
    this.timeout = setTimeout(() => {
      if (this.send(frame)) {
        this.timeout = setTimeout(() => {
          this.clearPending();
          this.render();
        }, 3000);
      } else {
        this.clearPending();
        this.render();
      }
    }, 2000);
  }

  private clearPending() {
    clearTimeout(this.timeout);
    this.pending = this.queued = undefined;
  }

  private render() {
    this.section.hidden = !this.supported;
    const selected = this.selected;
    for (const [id, { button, count }] of this.buttons) {
      const total = (this.state?.counts[id] ?? 0) +
        Number(selected === id) - Number(this.state?.selected === id);
      count.textContent = total > 0 ? String(total) : '';
      button.disabled = !this.enabled;
      button.setAttribute('aria-pressed', String(selected === id));
      button.setAttribute('aria-label', options[id][1] + ', ' +
        (total === 0 ? 'no reactions' : total === 1 ? '1 reaction' : total + ' reactions'));
    }
  }

  private flash(memberId: string, name: string, emoji: string) {
    const avatar = document.querySelector<HTMLElement>('#members [data-member-id="' + CSS.escape(memberId) + '"] .member-avatar');
    const existing = this.badges.get(memberId);
    const node = existing?.node ?? document.createElement('span');
    clearTimeout(existing?.timer);
    node.className = 'reaction-badge reaction-emoji';
    node.textContent = emoji;
    if (avatar && !existing) {
      avatar.append(node);
      if (!this.reducedMotion.matches) {
        node.animate([{ opacity: 0, scale: '.78' }, { opacity: 1, scale: '1' }], 150);
      }
    }
    const timer = setTimeout(() => {
      node.classList.add('fading');
      this.badges.set(memberId, { node, timer: setTimeout(() => this.removeBadge(memberId), 150) });
    }, feedbackMs);
    this.badges.set(memberId, { node, timer });
    clearTimeout(this.feedbackTimer);
    this.feedbackMember = memberId;
    this.feedback.textContent = name + ' reacted ' + emoji;
    this.feedback.classList.add('visible');
    this.feedback.removeAttribute('aria-hidden');
    this.feedbackTimer = setTimeout(() => this.hideFeedback(), feedbackMs);
  }

  private removeBadge(memberId: string) {
    const badge = this.badges.get(memberId);
    if (!badge) return;
    clearTimeout(badge.timer);
    badge.node.remove();
    this.badges.delete(memberId);
  }

  private hideFeedback() {
    clearTimeout(this.feedbackTimer);
    this.feedbackMember = undefined;
    this.feedback.classList.remove('visible');
    this.feedback.setAttribute('aria-hidden', 'true');
  }

  private clearFlashes() {
    for (const id of this.badges.keys()) this.removeBadge(id);
    this.hideFeedback();
    this.feedback.textContent = '';
  }
}
