import { track as parseTrack, type Entry, type MemberView, type Snapshot, type SongTurn, type Track,
  type TurnAction, type TurnData } from '../src/protocol';
import { fixtures } from './fixtures';

type DialogState = { kind: 'enable' } |
  { kind: 'prompt' | 'manage' | 'pass' | 'picker' | 'end'; id: string } |
  { kind: 'give'; id: string | null; revision: number } |
  { kind: 'replace'; id: string; target: MemberView };
const historyKey = 'musii.jam.recentSongs';

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  return document.getElementById(id) as T;
}

export function memberAvatar(member: MemberView, holding = false): HTMLElement {
  const avatar = document.createElement('span');
  avatar.className = 'member-avatar';
  avatar.setAttribute('aria-hidden', 'true');
  avatar.textContent = Array.from(member.displayName)[0]?.toLocaleUpperCase() ?? '?';
  if (holding) {
    const badge = document.createElement('span');
    badge.className = 'turn-badge';
    badge.textContent = '🎧';
    avatar.append(badge);
  }
  return avatar;
}

export class WebSongTurn {
  private readonly dialog = element<HTMLDialogElement>('turn-dialog');
  private readonly actions = element('turn-actions');
  private readonly search = element<HTMLInputElement>('turn-search');
  private readonly feedback = element('turn-feedback');
  private history: Track[] = [];
  private room?: Snapshot;
  private memberId?: string;
  private online = false;
  private state?: DialogState;
  private presented?: string;
  private pending = false;
  private turnEpoch = 0;
  private resultKey = '';
  private confirmation?: ReturnType<typeof setTimeout>;

  constructor(
    private readonly send: (action: TurnAction, data: TurnData) => Promise<string | undefined>,
    private readonly enable: () => Promise<void>,
    private readonly describe: (code: string) => string,
    private readonly report: (message: string) => void,
  ) {
    try {
      const stored: unknown = JSON.parse(sessionStorage.getItem(historyKey) ?? '[]');
      if (Array.isArray(stored)) this.history = stored.slice(0, 25).map(parseTrack);
    } catch { /* The current page can still keep local history in memory. */ }
    element('song-turn').onclick = () => this.hostControl();
    element('turn-choose').onclick = () => this.openOwn('picker');
    element('turn-pass').onclick = () => this.openOwn('pass');
    element('turn-close').onclick = () => this.close();
    this.dialog.oncancel = (event) => { event.preventDefault(); this.close(); };
    this.dialog.onclick = (event) => {
      const rect = this.dialog.getBoundingClientRect();
      if (event.target === this.dialog && (event.clientX < rect.left || event.clientX > rect.right ||
        event.clientY < rect.top || event.clientY > rect.bottom)) this.close();
    };
    this.search.oninput = () => this.renderPicker();
    document.addEventListener('visibilitychange', () => this.syncDialog());
    new MutationObserver(() => this.syncDialog()).observe(element('room-chat'), {
      attributes: true,
      attributeFilter: ['hidden'],
    });
  }

  private get storageKey() { return 'musii.jam.turn.' + this.room?.roomId + '.' + this.memberId; }
  private get assignment() { return this.room?.guestControls ? this.room.songTurn ?? null : null; }
  private get ownTurn() { return this.assignment?.memberId === this.memberId ? this.assignment : null; }
  private get host() { return this.room?.members.some((member) => member.memberId === this.memberId && member.role === 'host'); }

  update(room: Snapshot | undefined, memberId: string | undefined, online: boolean) {
    if ((this.room?.guestControls && !room?.guestControls) ||
        (room?.songTurn && room.songTurn.assignmentId !== this.assignment?.assignmentId)) {
      this.turnEpoch++;
      this.pending = false;
      this.clearConfirmation();
    }
    if (this.memberId !== memberId || (room && this.room?.roomId !== room.roomId)) {
      if (!memberId && this.memberId) {
        try { sessionStorage.removeItem(this.storageKey); } catch { /* Memory fallback. */ }
      }
      this.presented = undefined;
      this.close();
      this.clearConfirmation();
    }
    this.room = room;
    this.memberId = memberId;
    this.online = online;
    const turn = this.assignment;
    const hostButton = element<HTMLButtonElement>('song-turn');
    hostButton.hidden = !this.host || room?.songTurn === undefined;
    hostButton.disabled = !online || this.pending;
    element('turn-reminder').hidden = !turn;
    element('turn-status').textContent = this.ownTurn ? 'Your turn to pick' : turn ? this.holderStatus(turn) : '';
    for (const id of ['turn-choose', 'turn-pass']) {
      const button = element<HTMLButtonElement>(id);
      button.hidden = !this.ownTurn;
      button.disabled = !online || this.pending;
    }
    this.syncDialog();
  }

  recordPlayback({ videoId, title, durationMs, artist }: Entry) {
    if (this.history[0]?.videoId === videoId) return;
    const song = { videoId, title, durationMs, artist };
    this.history = [song, ...this.history.filter((recent) => recent.videoId !== videoId)].slice(0, 25);
    try { sessionStorage.setItem(historyKey, JSON.stringify(this.history)); } catch { /* Memory fallback. */ }
    if (this.state?.kind === 'picker' && this.search.value === '') this.renderPicker();
  }

  private holderStatus(turn: SongTurn) {
    const holder = this.room?.members.find((member) => member.memberId === turn.memberId);
    return holder ? holder.displayName + '’s turn to pick' : 'Song Turn';
  }

  private syncDialog() {
    if (this.state?.kind === 'enable' && (!this.host || this.room?.guestControls)) this.close();
    const state = this.state;
    if (state && 'id' in state && (!this.room?.guestControls || state.id !== (this.assignment?.assignmentId ?? null) ||
        (state.kind === 'give' && state.id === null && state.revision !== this.room.songTurnRevision))) this.close();
    if (this.state?.kind === 'pass') this.renderTargets('pass', this.state.id);
    if (this.state?.kind === 'give') this.renderTargets('give', this.state.id, this.state.revision);
    if (this.state?.kind === 'picker') this.renderPicker();
    const turn = this.ownTurn;
    if (!turn || !this.online || this.state || document.hidden || !element('room-chat').hidden ||
        document.querySelector('dialog[open]')) return;
    let prior = this.presented;
    try { prior ??= sessionStorage.getItem(this.storageKey) ?? undefined; } catch { /* Memory fallback. */ }
    if (prior === turn.assignmentId) return;
    this.presented = turn.assignmentId;
    try { sessionStorage.setItem(this.storageKey, turn.assignmentId); } catch { /* Memory fallback. */ }
    this.open({ kind: 'prompt', id: turn.assignmentId });
  }

  private hostControl() {
    if (!this.online || !this.host || this.pending) return;
    if (!this.room?.guestControls) this.open({ kind: 'enable' });
    else if (this.assignment) this.open({ kind: 'manage', id: this.assignment.assignmentId });
    else this.open({ kind: 'give', id: null, revision: this.room.songTurnRevision ?? 0 });
  }

  private openOwn(kind: 'picker' | 'pass') {
    if (this.online && this.ownTurn) this.open({ kind, id: this.ownTurn.assignmentId });
  }

  private close() {
    this.state = undefined;
    if (this.dialog.open) this.dialog.close();
  }

  private option(label: string, choose: () => void, primary = false, avatar?: HTMLElement) {
    const button = document.createElement('button');
    button.type = 'button';
    button.onclick = choose;
    button.disabled = this.pending;
    if (primary) button.classList.add('primary');
    if (avatar) {
      button.classList.add('turn-option');
      button.append(avatar);
    }
    button.append(label);
    this.actions.append(button);
  }

  private open(state: DialogState) {
    this.state = state;
    this.actions.replaceChildren();
    this.resultKey = '';
    this.setFeedback('');
    this.search.hidden = state.kind !== 'picker';
    const title = element('turn-title');
    const detail = element('turn-detail');
    detail.textContent = '';
    switch (state.kind) {
      case 'enable':
        title.textContent = 'Turn on guest playback control?';
        detail.textContent = 'Song Turn requires Let guests control playback. Turning it on also lets guests use the room’s playback controls.';
        this.option('Turn on', async () => {
          this.close();
          await this.enable();
          if (this.online && this.host && this.room?.guestControls && !this.state && !document.hidden) this.hostControl();
        }, true);
        this.option('Cancel', () => this.close());
        break;
      case 'prompt':
        title.textContent = 'You’re up!';
        detail.textContent = 'Choose one song to play next.';
        this.option('Choose a song', () => this.openOwn('picker'), true);
        this.option('Pass my turn', () => this.openOwn('pass'));
        this.option('Not now', () => this.close());
        break;
      case 'manage':
        title.textContent = 'Song Turn';
        detail.textContent = this.assignment ? this.holderStatus(this.assignment) : '';
        this.option('Give to someone else', () => this.open({ kind: 'give', id: state.id, revision: this.room?.songTurnRevision ?? 0 }));
        this.option('End turn', () => this.open({ kind: 'end', id: state.id }));
        this.option('Cancel', () => this.close());
        break;
      case 'end':
        title.textContent = 'End turn?';
        detail.textContent = 'The current Song Turn will end.';
        this.option('End turn', () => void this.submit('endTurn', { assignmentId: state.id }), true);
        this.option('Cancel', () => this.close());
        break;
      case 'replace':
        title.textContent = 'Replace the current turn?';
        detail.textContent = state.target.displayName + ' will pick the next song.';
        this.option('Give a turn', () => void this.submit('giveTurn', {
          assignmentId: state.id, targetId: state.target.memberId,
        }), true);
        this.option('Cancel', () => this.close());
        break;
      case 'give':
      case 'pass':
        title.textContent = state.kind === 'give' ? 'Give a turn' : 'Pass my turn';
        detail.textContent = 'Who should pick the next song?';
        this.renderTargets(state.kind, state.id, state.kind === 'give' ? state.revision : undefined);
        break;
      case 'picker':
        title.textContent = 'Choose a song';
        this.search.value = '';
        this.renderPicker();
        break;
    }
    detail.hidden = !detail.textContent;
    if (!this.dialog.open) this.dialog.showModal();
    if (state.kind === 'picker') this.search.focus();
    else this.actions.querySelector('button')?.focus();
  }

  private renderTargets(kind: 'give' | 'pass', id: string | null, revision?: number) {
    const members = this.room?.members.filter((member) =>
      member.connected && member.songTurn && member.memberId !== this.memberId) ?? [];
    const targets = [...members.filter((member) => member.role === 'host'), ...members.filter((member) => member.role === 'guest')];
    const key = JSON.stringify([targets, this.online, this.pending]);
    if (key === this.resultKey) return;
    this.resultKey = key;
    this.actions.replaceChildren();
    if (targets.length === 0) this.actions.textContent = 'No one else is available';
    for (const target of targets) {
      this.option(target.displayName + (target.role === 'host' ? ' · Host' : ''), () => {
        if (!this.online) return;
        if (kind === 'give' && target.memberId === this.assignment?.memberId) this.close();
        else if (kind === 'give' && id) this.open({ kind: 'replace', id, target });
        else void this.submit(kind === 'give' ? 'giveTurn' : 'passTurn', {
          assignmentId: id, targetId: target.memberId,
          ...(id === null ? { expectedTurnRevision: revision } : {}),
        });
      }, false, memberAvatar(target));
    }
    this.setOptionsEnabled();
  }

  private renderPicker() {
    const state = this.state;
    if (state?.kind !== 'picker') return;
    const query = this.search.value.trim().toLocaleLowerCase();
    const catalog = new Map([...fixtures, ...this.history].map((song) => [song.videoId, song]));
    const tracks = query ? [...catalog.values()].filter((song) =>
      (song.title + ' ' + (song.artist ?? '')).toLocaleLowerCase().includes(query)) : this.history;
    const key = JSON.stringify([query, tracks, this.online, this.pending]);
    if (key === this.resultKey) return;
    this.resultKey = key;
    this.actions.replaceChildren();
    if (!query || tracks.length === 0) {
      const message = document.createElement('span');
      message.textContent = query ? 'No matching songs.' : tracks.length ? 'Recently played' : 'Search test songs to choose a song.';
      this.actions.append(message);
    }
    for (const { videoId, title, artist, durationMs } of tracks) {
      const track = { videoId, title, artist, durationMs };
      this.option(title + (artist ? ' · ' + artist : ''), () => void this.submit('pickTurn', { assignmentId: state.id, track }));
    }
    this.setOptionsEnabled();
  }

  private setOptionsEnabled() {
    for (const option of this.actions.querySelectorAll('button')) option.disabled = this.pending || !this.online;
  }

  private setFeedback(message: string) {
    this.feedback.textContent = message;
    this.feedback.hidden = !message;
  }

  private clearConfirmation() {
    clearTimeout(this.confirmation);
    const notice = element('turn-confirmation');
    notice.hidden = true;
    notice.textContent = '';
  }

  private async submit(action: TurnAction, data: TurnData) {
    if (!this.online || this.pending) return;
    this.pending = true;
    const state = this.state;
    const member = this.memberId;
    const epoch = this.turnEpoch;
    const revision = this.room?.songTurnRevision;
    this.setOptionsEnabled();
    this.setFeedback('Waiting for the room to confirm…');
    const error = await this.send(action, data);
    if (member !== this.memberId || epoch !== this.turnEpoch) return;
    this.pending = false;
    if (this.state === state) {
      if (!error) this.close();
      else {
        this.setFeedback(this.describe(error));
        this.setOptionsEnabled();
      }
    } else if (error && this.assignment?.assignmentId === data.assignmentId) {
      this.report(this.describe(error));
    }
    if (!error && data.track && revision !== undefined &&
        this.room?.songTurnRevision === revision + 1 && this.room.guestControls && !this.assignment) {
      const notice = element('turn-confirmation');
      notice.hidden = false;
      notice.textContent = data.track.title + ' will play next';
      this.confirmation = setTimeout(() => this.clearConfirmation(), 3200);
    }
    this.update(this.room, this.memberId, this.online);
  }
}
