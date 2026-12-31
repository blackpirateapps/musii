import {
  type Action, type Anchor, type Command, type MomentCommand, type ServerMessage, type Session, type Snapshot,
  type TurnAction, type TurnData, entryCredits,
  maxMembers, opaque, playbackDriftMs, project, protocol, roomPattern,
} from '../src/protocol';
import { WebRoomChat } from './chat';
import { RoomClock } from './clock';
import { fixtures } from './fixtures';
import { attachYouTube, IFramePlayer, type LocalPlayer, SimulatedPlayer } from './player';
import { WebSongReactions } from './reactions';
import { WebSongTurn } from './song-turn';
import { WebProfiles } from './profiles';
import { RoomAvatars } from './profile-avatars';

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  return document.getElementById(id) as T;
}

const nameInput = element<HTMLInputElement>('name');
const inviteInput = element<HTMLInputElement>('invite');
const mode = element<HTMLSelectElement>('mode');
const fixtureSelect = element<HTMLSelectElement>('fixture');
const seekBar = element<HTMLInputElement>('seek');
const elapsedTime = element('elapsed');
const durationTime = element('duration');
const status = element('status');
const simulated = new SimulatedPlayer();
const youtube = new IFramePlayer();
const clock = new RoomClock();
const pendingCommands = new Map<string, { command: Command; sentAt: number }>();
const commandOutcomes = new Map<string, (code?: string) => void>();
const roomWaiters = new Set<() => void>();
const sessionKey = 'musii.jam.session';
const nameKey = 'musii.jam.name';
type BrowserStorage = 'localStorage' | 'sessionStorage';
type Membership = Pick<Session, 'roomId' | 'memberId' | 'credential'>;
type Invite = { roomId: string; invite: string };
let inviteFromFragment: Invite | undefined;
let membership: Membership | undefined;
let inviteUrl: string | undefined;
let inviteExpires = 0;
let inviteVersion = 0;
let permanentInviteRequest: Membership | undefined;
let permanentCopyVersion: number | undefined;
let snapshot: Snapshot | undefined;
let socket: WebSocket | undefined;
let attempt = 0;
let reconnectTimer: ReturnType<typeof setTimeout> | undefined;
let transitionTimer: ReturnType<typeof setTimeout> | undefined;
let reconnectDelay = 400;
let manuallyDropped = false;
let opening = false;
let leaving = false;
let updatingRoom = false;
let youtubeAttached = false;
let appliedTransition: string | undefined;
let correctionSamples = 0;
let lastCorrection = 0;
let correction = 'None';
let connection = 'Offline';
let pageMessage = '';
let guestDiagnostic = '';
let reportedEntry: string | undefined;
let scrubbedEntry: string | undefined;
let photoClock: { server: number; wall: number } | undefined;

const player = (): LocalPlayer => mode.value === 'youtube' ? youtube : simulated;
const serverNow = () => clock.serverTime(performance.now());
const chatTime = () => {
  const wall = Date.now();
  if (!photoClock) return serverNow() ?? wall;
  const elapsed = photoClock.server + Math.max(0, wall - photoClock.wall);
  return Math.max(serverNow() ?? elapsed, elapsed);
};
const ownMember = () => snapshot?.members.find((member) => member.memberId === membership?.memberId);
const socketOpen = () => socket?.readyState === WebSocket.OPEN;
const connected = () => socketOpen() && connection === 'Connected';
function sendRoomMessage(frame: unknown) {
  if (!connected() || leaving) return false;
  try {
    socket!.send(JSON.stringify(frame));
    return true;
  } catch {
    return false;
  }
}
const reactions = new WebSongReactions(sendRoomMessage);
const avatars = new RoomAvatars();
const chat = new WebRoomChat(
  sendRoomMessage, () => void connect(), (member) => avatars.avatar(member, membership), (member) => avatars.name(member),
  () => membership && snapshot ? { ...membership, epoch: snapshot.clockEpoch } : undefined,
  chatTime,
  () => {
    const anchor = playbackAnchor();
    const now = serverNow();
    const entry = anchor?.entryId === snapshot?.currentTrack?.entryId
      ? snapshot?.currentTrack : snapshot?.queue.find((item) => item.entryId === anchor?.entryId);
    return {
      entry, position: anchor && now !== undefined ? project(anchor, now) : anchor?.positionMs ?? 0,
      ready: connected() && !leaving, canControl: canControl(),
      offsets: snapshot?.momentPlaybackOffsets === true, revision: snapshot?.playbackRevision,
    };
  },
  sendMomentCommand,
);
const profiles = new WebProfiles(renderAdmission, () => leave(true), () =>
  !membership ? '' : ownMember()?.role === 'host' ? 'Continuing ends the Jam for everyone.' : 'Continuing leaves your active Jam.',
);
const seatFree = () => !!snapshot && snapshot.members.length < maxMembers;
const canControl = () => ownMember()?.role === 'host' || snapshot?.guestControls === true;
const isQueueEdit = (action: Action) =>
  action === 'playNext' || action === 'removeEntry' || action === 'moveEntry' || action === 'clearUpNext';
const isNewRoomAction = (action: Action) =>
  isQueueEdit(action) || action === 'playNow' || action === 'previous';
const roomActionPending = () =>
  [...pendingCommands.values()].some(({ command }) => isNewRoomAction(command.action));

function readStored(storage: BrowserStorage, key: string): string | null {
  try { return window[storage].getItem(key); } catch { return null; }
}

function writeStored(storage: BrowserStorage, key: string, value?: string) {
  try {
    if (value === undefined) window[storage].removeItem(key);
    else window[storage].setItem(key, value);
  } catch { /* The current page can continue using its in-memory state. */ }
}

function parseInvite(url: URL): Invite | undefined {
  const hash = new URLSearchParams(url.hash.slice(1));
  const roomId = hash.get('room') ?? '';
  const invite = hash.get('invite') ?? '';
  if (url.origin === location.origin && url.pathname === '/join' && roomPattern.test(roomId) && opaque.test(invite)) {
    return { roomId, invite };
  }
}

function readInviteFragment() {
  if (location.pathname !== '/join' || !location.hash) return;
  inviteFromFragment = parseInvite(new URL(location.href));
  history.replaceState(null, '', location.pathname + location.search);
  element('invite-loaded').hidden = !inviteFromFragment;
  if (inviteFromFragment && membership && inviteFromFragment.roomId !== membership.roomId) {
    report('Leave the current room before joining the new invite.');
  } else {
    report('');
  }
}

window.addEventListener('hashchange', readInviteFragment);
nameInput.value = readStored('localStorage', nameKey) ?? '';
for (const [index, fixture] of fixtures.entries()) {
  fixtureSelect.add(new Option(fixture.title + ' · ' + fixture.artist, String(index)));
}

function report(message: string) {
  pageMessage = message;
  render();
}

const messages: Record<string, string> = {
  SIGN_IN_REQUIRED: 'Your Musii session has ended. Sign in again.',
  INVITE_EXPIRED: 'This invite expired. Ask a participant for a fresh link.',
  ROOM_FULL: 'This room already has ' + maxMembers + ' participants.',
  ROOM_ENDED: 'This room has ended.',
  SLEEP_JAM_ENDED: 'The host’s sleep timer ended the Jam.',
  SLEEP_TIMER_EXPIRED: 'You left the Jam when your sleep timer ended.',
  INVALID_CREDENTIAL: 'Your seat has expired.',
  REMOVED: 'The host removed you from the Jam.',
  GUEST_NOT_FOUND: 'That guest has already left the Jam.',
  INVALID_NAME: 'Enter a display name with 1–24 characters and no control characters.',
  QUEUE_EMPTY: 'Add a track to the queue first.',
  QUEUE_FULL: 'The room queue is full.',
  QUEUE_METADATA_LIMIT: 'Track titles and artists reached the queue size limit. Let a queued track start before adding more.',
  STALE_PLAYBACK: 'Playback changed before your request. Try again.',
  STALE_QUEUE: 'The queue changed. Check the updated order and try again.',
  MOMENT_EXPIRED: 'This moment has expired.',
  MOMENT_UNAVAILABLE: 'This recording is unavailable at that timestamp.',
  HISTORY_EMPTY: 'There is no previous song in this Jam.',
  RATE_LIMITED: 'Too many requests. Try again in a moment.',
  HOST_ONLY: 'Only the host can do that in this Jam.',
  TURN_DISABLED: 'The host turned off guest playback control.',
  TURN_STALE: 'The Song Turn changed.',
  TURN_UNAVAILABLE: 'That participant is no longer available.',
  TURN_INVALID_TRACK: 'This song is unavailable for Jam. Choose another song.',
  TURN_TRANSITION: 'Playback is changing. Try again in a moment.',
  TURN_TIMEOUT: 'The room could not confirm the change. Check the room before trying again.',
  RECONNECTING: 'Reconnecting to the Jam.',
  HOST_LEFT: 'The host ended the room.',
  HOST_DISCONNECTED: 'The host could not reconnect. The room ended.',
  ROOM_EXPIRED: 'The room reached its six-hour limit.',
  ROOM_IDLE: 'The room expired after inactivity.',
};

const songTurn = new WebSongTurn(
  sendTurnCommand,
  () => updateRoom('settings', { guestControls: true }),
  (code) => messages[code] ?? 'The room rejected the command.',
  report,
  (member) => avatars.avatar(member, membership),
  (member) => avatars.name(member),
);

class ApiError extends Error {}

async function post<T>(path: string, data?: unknown, session?: Membership, useProfile = false): Promise<T> {
  const response = await fetch('/api/v1/rooms' + path, {
    method: 'POST',
    headers: {
      ...(data ? { 'Content-Type': 'application/json' } : {}),
      ...(session ? { Authorization: 'Bearer ' + session.credential } : {}),
      ...(useProfile ? profiles.admissionHeaders : {}),
    },
    body: data ? JSON.stringify(data) : undefined,
    signal: AbortSignal.timeout(10_000),
  });
  const answer = await response.json();
  if (!response.ok) throw new ApiError(answer.code);
  return answer as T;
}

function describe(error: unknown): string {
  return error instanceof ApiError ? messages[error.message] ?? 'The room service could not complete the request.' : 'Could not reach the room service.';
}

function setMembership(session: Session) {
  membership = { roomId: session.roomId, memberId: session.memberId, credential: session.credential };
  chat.start();
  writeStored('sessionStorage', sessionKey, JSON.stringify(membership));
  inviteUrl = session.inviteUrl;
  inviteExpires = performance.now() + 29 * 60_000;
  inviteVersion = session.snapshot.inviteVersion ?? 0;
  snapshot = session.snapshot;
  inviteFromFragment = undefined;
  inviteInput.value = '';
  element('invite-loaded').hidden = true;
  clock.reset(snapshot.clockEpoch);
  report('');
  void connect();
}

async function enter(create: boolean) {
  if (opening) return;
  if (membership) return report('Leave the current room before joining a different one.');
  await profiles.restore();
  if (opening || membership) return;
  if (profiles.blocked) return report('Sign in to use your Musii profile in this Jam.');
  const displayName = profiles.supported && profiles.profile
    ? profiles.profile.displayName
    : nameInput.value.trim().normalize('NFC');
  if (!displayName || [...displayName].length > 24 || /[\p{Cc}\p{Cs}]/u.test(displayName) ||
      (profiles.supported && (/[\p{Cf}\p{Zl}\p{Zp}]/u.test(displayName.replace(/[\u200c\u200d]/g, '')) ||
        !/[^\p{White_Space}\p{Cf}\p{M}]/u.test(displayName)))) {
    return report(messages.INVALID_NAME);
  }
  let invite = inviteFromFragment;
  if (!create && inviteInput.value.trim()) {
    try { invite = parseInvite(new URL(inviteInput.value.trim())); } catch { invite = undefined; }
  }
  if (!create && !invite) return report('Paste a Musii invite link to join.');
  opening = true;
  report(create ? 'Creating room…' : 'Joining room…');
  writeStored('localStorage', nameKey, displayName);
  try {
    const path = create ? '' : '/' + invite!.roomId + '/join';
    const payload = create ? { displayName } : { displayName, invite: invite!.invite };
    let session: Session;
    try {
      session = await post<Session>(path, payload, undefined, true);
    } catch (error) {
      if (!(error instanceof ApiError) || error.message !== 'PROFILE_ADMISSION_UNAVAILABLE') throw error;
      session = await post<Session>(path, payload);
    }
    setMembership(session);
  } catch (error) {
    if (error instanceof ApiError && error.message === 'SIGN_IN_REQUIRED') void profiles.restore(true);
    report(error instanceof ApiError && error.message !== 'INTERNAL_ERROR' ? describe(error) : create
      ? 'Creation could not be confirmed. An unconnected room expires after 60 seconds.'
      : 'Joining could not be confirmed. The seat may be held for 60 seconds, then the host can share a fresh invite.');
  } finally {
    opening = false;
    render();
  }
}

function clearRoom(message: string) {
  attempt++;
  socket?.close();
  socket = undefined;
  clearTimeout(reconnectTimer);
  clearTimeout(transitionTimer);
  membership = undefined;
  avatars.clear();
  profiles.detach();
  writeStored('sessionStorage', sessionKey);
  snapshot = undefined;
  photoClock = undefined;
  chat.reset();
  reactions.sync(undefined);
  inviteUrl = undefined;
  inviteVersion = 0;
  showCopyFallback();
  pendingCommands.clear();
  for (const resolve of commandOutcomes.values()) resolve('ROOM_ENDED');
  commandOutcomes.clear();
  for (const inspect of roomWaiters) inspect();
  guestDiagnostic = '';
  reportedEntry = undefined;
  appPlayerStop();
  manuallyDropped = false;
  reconnectDelay = 400;
  connection = 'Offline';
  report(message);
}

async function connect() {
  if (!membership || manuallyDropped) return;
  clearTimeout(reconnectTimer);
  const currentAttempt = ++attempt;
  socket?.close();
  if (connection !== 'Offline') chat.disconnect();
  reactions.disconnect();
  connection = snapshot ? 'Reconnecting' : 'Connecting';
  render();
  try {
    const { ticket } = await post<{ ticket: string }>(
      '/' + membership.roomId + '/socket-ticket', { songTurn: true, sleepTimer: true, largeQueue: true, songReactions: true, musiiProfiles: true, chatTyping: true, chatImages: true, chatSongMoments: true, momentPlaybackOffsets: true }, membership,
    );
    if (attempt !== currentAttempt || !membership) return;
    const address = new URL('/api/v1/rooms/' + membership.roomId + '/ws', location.href);
    address.protocol = location.protocol === 'https:' ? 'wss:' : 'ws:';
    const current = new WebSocket(address, [protocol, 'ticket.' + ticket]);
    socket = current;
    const timeout = setTimeout(() => current.close(), 7000);
    current.onopen = () => {
      clearTimeout(timeout);
      if (attempt !== currentAttempt) return;
      reconnectDelay = 400;
      clock.reset(snapshot?.clockEpoch);
      probe();
      render();
    };
    current.onmessage = (event: MessageEvent) => {
      if (attempt === currentAttempt) receive(JSON.parse(event.data) as ServerMessage);
    };
    current.onclose = () => { clearTimeout(timeout); retryConnection(currentAttempt); };
    current.onerror = () => current.close();
  } catch (error) {
    if (attempt !== currentAttempt) return;
    if (error instanceof ApiError && ['ROOM_ENDED', 'INVALID_CREDENTIAL'].includes(error.message)) {
      if (!leaving) clearRoom(describe(error));
    } else {
      retryConnection(currentAttempt);
    }
  }
}

function retryConnection(currentAttempt: number) {
  if (attempt !== currentAttempt || !membership || manuallyDropped || leaving) return;
  connection = 'Reconnecting';
  chat.disconnect();
  reactions.disconnect();
  render();
  clearTimeout(reconnectTimer);
  reconnectTimer = setTimeout(() => void connect(), reconnectDelay);
  reconnectDelay = Math.min(reconnectDelay * 2, 8000);
}

function probe() {
  if (!socketOpen()) return;
  clock.begin();
  const current = socket;
  for (let i = 0; i < 5; i++) {
    setTimeout(() => {
      if (current !== socket || !socketOpen()) return;
      const probeId = crypto.randomUUID();
      clock.probe(probeId, performance.now());
      const now = serverNow();
      const active = now === undefined ? undefined : currentAnchor(now);
      const local = player();
      const position = local.position();
      socket!.send(JSON.stringify({
        type: 'clock_ping', probeId,
        ...(i === 0 && active && active.transitionId === appliedTransition &&
          (local.state === 'Playing' || local.state === 'Paused') && position !== null
          ? { entryId: active.entryId, transitionId: active.transitionId, positionMs: Math.round(position) } : {}),
      }));
    }, i * 60);
  }
}

function retryCommands() {
  for (const [id, { command, sentAt }] of pendingCommands) {
    const age = performance.now() - sentAt;
    if (isNewRoomAction(command.action)) {
      if (!connected() || age > 8000) {
        pendingCommands.delete(id);
        if (connected()) {
          connection = 'Reconnecting';
          socket!.close();
          report('The room did not confirm the change. Check the queue after reconnecting.');
        }
      }
    } else if (age > 60_000) {
      pendingCommands.delete(id);
      commandOutcomes.get(id)?.('TURN_TIMEOUT');
      commandOutcomes.delete(id);
    }
    else if (age > 2000 && connected()) socket!.send(JSON.stringify(command));
  }
}

function receive(message: ServerMessage) {
  switch (message.type) {
    case 'musii_profiles': {
      const previous = avatars.profile(membership?.memberId);
      if (avatars.accept(message)) {
        const next = avatars.profile(membership?.memberId);
        const cached = profiles.profile;
        if (cached && ((next && next.userId === cached.userId && next.profileRevision > cached.profileRevision) ||
            (previous?.userId === cached.userId && !next))) void profiles.restore(true);
        renderMembers();
        chat.updateRoom(snapshot, true);
        songTurn.update(snapshot, membership?.memberId, connected() && !leaving);
      }
      break;
    }
    case 'room_snapshot':
      if (snapshot?.clockEpoch !== message.clockEpoch) {
        clock.reset(message.clockEpoch);
        photoClock = undefined;
        appliedTransition = undefined;
        probe();
      } else if (snapshot.revision > message.revision) {
        return;
      }
      const version = message.inviteVersion ?? 0;
      if (version > inviteVersion) {
        inviteVersion = version;
        inviteUrl = undefined;
      }
      if (permanentCopyVersion !== undefined
        ? (message.permanentInviteVersion ?? 0) > permanentCopyVersion
        : !inviteUrl || message.members.length >= maxMembers) {
        showCopyFallback();
      }
      const reconnected = connection !== 'Connected';
      if (reconnected) {
        for (const [id, { command }] of pendingCommands) {
          if (isNewRoomAction(command.action)) pendingCommands.delete(id);
        }
        connection = 'Connected';
      }
      if (message.active?.entryId !== snapshot?.active?.entryId) guestDiagnostic = '';
      snapshot = message;
      if (membership && reconnected) profiles.attach(membership);
      reactions.sync(message);
      if (reconnected) {
        if (membership) chat.connect(message, membership.memberId);
        retryCommands();
      }
      applyTimeline();
      render();
      for (const inspect of roomWaiters) inspect();
      break;
    case 'clock_pong':
      clock.accept(message, performance.now());
      if (snapshot?.chatImages && snapshot.clockEpoch === message.clockEpoch) {
        photoClock = { server: Math.max(serverNow() ?? message.serverSentAtMs, message.serverSentAtMs), wall: Date.now() };
        chat.photos.tick();
      }
      applyTimeline();
      break;
    case 'command_ack': {
      pendingCommands.delete(message.commandId);
      const outcome = commandOutcomes.get(message.commandId);
      if (outcome) {
        commandOutcomes.delete(message.commandId);
        outcome(message.accepted ? undefined : message.code ?? 'INTERNAL_ERROR');
        break;
      }
      if (!message.accepted) report(messages[message.code ?? ''] ?? 'The room rejected the command.');
      else render();
      break;
    }
    case 'playback_diagnostic':
      guestDiagnostic = 'Guest player duration differs by ' + Math.round(Math.abs(message.deltaMs) / 1000) + 's.';
      break;
    case 'room_ended':
      if (!leaving) clearRoom(messages[message.reason] ?? messages.ROOM_ENDED);
      break;
    case 'chat_ack':
    case 'chat_error':
    case 'chat_message':
    case 'chat_activity':
    case 'chat_typing':
    case 'chat_replay':
      chat.receive(message);
      break;
    case 'song_reaction_state':
    case 'song_reaction_error':
      reactions.receive(message);
      break;
  }
}

function currentAnchor(now: number): Anchor | null | undefined {
  return snapshot?.pending && snapshot.pending.effectiveAtServerMs <= now ? snapshot.pending : snapshot?.active;
}

function playbackAnchor() {
  const now = serverNow();
  return now === undefined ? snapshot?.active : currentAnchor(now);
}

function formatPlaybackTime(seconds: number) {
  const whole = Math.max(0, Math.floor(seconds));
  const minutes = Math.floor(whole / 60);
  const remainder = String(whole % 60).padStart(2, '0');
  return minutes < 60
    ? minutes + ':' + remainder
    : Math.floor(minutes / 60) + ':' + String(minutes % 60).padStart(2, '0') + ':' + remainder;
}

function renderSeekbar(preview = false) {
  const active = playbackAnchor();
  seekBar.disabled = !active || !connected() || !canControl();
  const duration = active?.durationMs ?? 0;
  if (!preview && scrubbedEntry === undefined) {
    const now = serverNow();
    const local = player();
    const measured = active && active.transitionId === appliedTransition &&
      (local.state === 'Playing' || local.state === 'Paused' || local.state === 'Cued')
      ? local.position() : null;
    const pending = snapshot?.pending;
    const scheduledSeek = pending && active && pending.entryId === active.entryId &&
      pending.playing === active.playing &&
      pending.positionSyncId !== active.positionSyncId ? pending.positionMs : null;
    const position = scheduledSeek ?? measured ?? (active && now !== undefined ? project(active, now) : active?.positionMs ?? 0);
    seekBar.max = String(Math.ceil(duration / 1000));
    seekBar.value = String(Math.floor(Math.min(duration, position) / 1000));
  }
  const elapsed = formatPlaybackTime(Math.min(duration / 1000, seekBar.valueAsNumber));
  const total = formatPlaybackTime(duration / 1000);
  elapsedTime.textContent = elapsed;
  durationTime.textContent = total;
  seekBar.setAttribute('aria-valuetext', elapsed + ' of ' + total);
}

function applyTimeline(force = false) {
  clearTimeout(transitionTimer);
  const now = serverNow();
  if (now === undefined || !snapshot) return;
  const active = currentAnchor(now);
  if (active && (force || appliedTransition !== active.transitionId)) {
    appliedTransition = active.transitionId;
    player().follow(active, () => serverNow() ?? now, force);
    correctionSamples = 0;
  }
  const pending = snapshot.pending;
  if (pending && pending.effectiveAtServerMs > now) {
    transitionTimer = setTimeout(() => applyTimeline(), Math.ceil(pending.effectiveAtServerMs - now));
  }
}

function appPlayerStop() {
  simulated.stop();
  youtube.stop();
  appliedTransition = undefined;
  correctionSamples = 0;
  correction = 'None';
}

function sendCommand(action: Action, data?: Command['data']) {
  if (!snapshot || !connected() || (action !== 'enqueue' && !canControl())) return;
  if (action === 'clearUpNext' && !snapshot.clearUpNext) return;
  if (isNewRoomAction(action) && (snapshot.canGoPrevious === undefined || roomActionPending())) return;
  const command: Command = {
    type: 'command', commandId: crypto.randomUUID(), action, data,
    ...(action === 'enqueue' || isQueueEdit(action) ? {} : { expectedPlaybackRevision: snapshot.playbackRevision }),
  };
  pendingCommands.set(command.commandId, { command, sentAt: performance.now() });
  socket!.send(JSON.stringify(command));
  report('');
}

function sendMomentCommand(data: MomentCommand, revision?: number): Promise<string | undefined> {
  if (!snapshot?.momentPlaybackOffsets || !connected() || leaving ||
      (data.operation !== 'append' && !canControl())) {
    return Promise.resolve('This action is unavailable.');
  }
  const command: Command = {
    type: 'command', commandId: crypto.randomUUID(), action: 'songMoment', data,
    expectedPlaybackRevision: revision,
  };
  return new Promise((resolve) => {
    const timer = setTimeout(() => {
      commandOutcomes.delete(command.commandId);
      resolve('The Jam did not confirm this action. Check playback or the queue before trying again.');
    }, 8000);
    commandOutcomes.set(command.commandId, (code) => {
      clearTimeout(timer);
      resolve(code ? messages[code] ?? 'The Jam rejected this action.' : undefined);
    });
    if (!sendRoomMessage(command)) {
      commandOutcomes.get(command.commandId)?.('RECONNECTING');
      commandOutcomes.delete(command.commandId);
    }
  });
}

function sendTurnCommand(action: TurnAction, data: TurnData): Promise<string | undefined> {
  if (!connected() || leaving) return Promise.resolve('RECONNECTING');
  const command: Command = { type: 'command', commandId: crypto.randomUUID(), action, data };
  pendingCommands.set(command.commandId, { command, sentAt: performance.now() });
  return new Promise((resolve) => {
    commandOutcomes.set(command.commandId, resolve);
    try { socket!.send(JSON.stringify(command)); }
    catch { void connect(); }
  });
}

function renderSleepCountdowns() {
  const list = element('sleep-countdowns');
  const timers = snapshot?.sleepTimers ?? [];
  list.hidden = timers.length === 0;
  const now = clock.serverTime(performance.now()) ?? Date.now();
  timers.forEach((timer, index) => {
    const owner = snapshot?.members.find((member) => member.memberId === timer.memberId);
    const successor = snapshot?.members.find((member) => member.memberId === timer.successorId && member.connected);
    const title = owner?.role === 'host'
      ? (successor ? successor.displayName + ' takes over' : 'Jam ends')
      : owner?.memberId === membership?.memberId ? 'You’ll leave' : (owner?.displayName ?? 'Guest') + ' leaves';
    const paused = timer.endsAtServerMs === undefined;
    const remaining = paused ? timer.remainingMs ?? 0 : timer.endsAtServerMs! - now;
    const seconds = Math.max(0, Math.ceil(remaining / 1000));
    const time = Math.floor(seconds / 60) + ':' + String(seconds % 60).padStart(2, '0');
    const item = list.children[index] ?? list.appendChild(document.createElement('li'));
    const finishing = timer.finishingSong ? title + ' after this song' : title;
    const label = paused
      ? finishing + ' · ' + time + ' remaining · Paused'
      : finishing + (timer.finishingSong ? ' · ' : ' in ') + time;
    if (item.textContent !== label) item.textContent = label;
  });
  while (list.children.length > timers.length) list.lastElementChild?.remove();
}

function renderAdmission() {
  const blocked = opening || profiles.blocked;
  element<HTMLButtonElement>('create').disabled = blocked;
  element<HTMLButtonElement>('join').disabled = blocked;
  element('invite-loaded').textContent = profiles.profile && profiles.supported
    ? 'Invite ready. Join with your Musii profile.' : 'Invite ready. Enter your name to join.';
}

function renderMembers() {
  const host = ownMember()?.role === 'host';
  const online = connected();
  element('members').replaceChildren(...(snapshot?.members.slice().sort((a, b) => Number(b.role === 'host') - Number(a.role === 'host')).map((m) => {
    const item = document.createElement('li');
    const displayName = avatars.name(m);
    const name = document.createElement('span');
    const holding = snapshot?.songTurn?.memberId === m.memberId;
    item.dataset.memberId = m.memberId;
    name.className = 'member-name';
    name.textContent = displayName + ' · ' + (m.role === 'host' ? 'Host' : 'Guest') + (m.connected ? '' : ' · reconnecting');
    name.title = name.textContent;
    if (holding) {
      const turnLabel = document.createElement('span');
      turnLabel.className = 'visually-hidden';
      turnLabel.textContent = ' · turn to pick';
      name.append(turnLabel);
    }
    const avatar = avatars.avatar(m, membership, holding);
    reactions.attachBadge(m.memberId, avatar);
    item.append(avatar, name);
    if (host && m.role === 'guest') {
      const remove = document.createElement('button');
      remove.textContent = 'Remove';
      remove.setAttribute('aria-label', 'Remove ' + displayName);
      remove.disabled = !online || updatingRoom;
      remove.onclick = () => {
        const notice = (snapshot?.permanentInviteVersion ?? 0) > 0
          ? 'Temporary invites will expire. They can rejoin with the permanent link until you reset it.'
          : 'Existing invite links will expire.';
        if (confirm('Remove ' + displayName + '? ' + notice)) {
          void updateRoom('remove', { memberId: m.memberId });
        }
      };
      item.append(' ', remove);
    }
    return item;
  }) ?? []));
}

function render() {
  const active = !!membership;
  const host = ownMember()?.role === 'host';
  const online = connected();
  element('lobby').hidden = active;
  element('room').hidden = !active;
  renderSleepCountdowns();
  renderAdmission();
  const roomStatus = online && snapshot?.members.length === 1 && host ? 'Connected · waiting for a guest' : connection;
  status.textContent = active
    ? [roomStatus, pageMessage].filter(Boolean).join(' · ')
    : pageMessage || 'Ready to create or join a room.';
  const track = snapshot?.currentTrack;
  chat.updateRoom(snapshot);
  reactions.setOnline(online && !leaving);
  songTurn.update(snapshot, membership?.memberId, online && !leaving);
  element('track').textContent = track ? track.title + (track.artist ? ' · ' + track.artist : '') : 'No track cued';
  if (track) appendCredits(element('track'), track);
  element('pending').hidden = !snapshot?.pending;
  const nextEntry = snapshot?.queue.find((entry) => entry.entryId === snapshot?.pending?.entryId);
  element('pending').textContent = snapshot?.pending ? (nextEntry ? 'Up next: ' + nextEntry.title : 'Playback change scheduled') : '';
  element('copy-invite').hidden = !seatFree();
  element('rotate-invite').hidden = !seatFree();
  element<HTMLButtonElement>('rotate-invite').disabled = !online;
  element<HTMLButtonElement>('copy-invite').disabled = !online && (!inviteUrl || performance.now() >= inviteExpires);
  element('permanent-invites').hidden = snapshot?.permanentInviteVersion === undefined;
  const permanentUnavailable = !online || leaving || permanentInviteRequest === membership;
  element<HTMLButtonElement>('copy-permanent-invite').disabled = permanentUnavailable;
  const resetInvite = element<HTMLButtonElement>('reset-permanent-invite');
  resetInvite.hidden = !host;
  resetInvite.disabled = permanentUnavailable;
  for (const id of ['play', 'pause', 'next', 'play-track']) element<HTMLButtonElement>(id).disabled = !canControl() || !online;
  renderSeekbar();
  element<HTMLButtonElement>('enqueue').disabled = !online;
  element<HTMLButtonElement>('leave').disabled = leaving;
  const previous = element<HTMLButtonElement>('previous');
  previous.hidden = snapshot?.canGoPrevious === undefined;
  previous.disabled = !online || !canControl() || !snapshot?.canGoPrevious || roomActionPending();
  element('participants').textContent = 'Participants (' + (snapshot?.members.length ?? 0) + '/' + maxMembers + ')';
  element('guest-controls-setting').hidden = !host;
  const guestControls = element<HTMLInputElement>('guest-controls');
  if (!updatingRoom) guestControls.checked = snapshot?.guestControls === true;
  guestControls.disabled = !online || updatingRoom;
  renderMembers();
  const entries = snapshot?.queue ?? [];
  const editable = online && canControl() && !roomActionPending();
  const clearUpNext = element<HTMLButtonElement>('clear-up-next');
  clearUpNext.hidden = snapshot?.clearUpNext !== true || !canControl();
  clearUpNext.disabled = !editable || entries.length === 0;
  element('queue').replaceChildren(...entries.map((entry, index) => {
    const item = document.createElement('li');
    item.dataset.entryId = entry.entryId;
    item.textContent = entry.title + (entry.artist ? ' · ' + entry.artist : '');
    appendCredits(item, entry);
    if (snapshot?.canGoPrevious === undefined) return item;
    const add = (label: string, action: Action, data: Command['data'], enabled = true) => {
      const button = document.createElement('button');
      button.textContent = label;
      button.disabled = !editable || !enabled;
      button.onclick = () => sendCommand(action, data);
      item.append(' ', button);
    };
    const data = { entryId: entry.entryId };
    add('Play queued song', 'playNow', data);
    add('Play next', 'playNext', data, index > 0);
    add('Remove from queue', 'removeEntry', data);
    if (index > 0) add('Move up', 'moveEntry', { ...data, neighborId: entries[index - 1].entryId, placement: 'before' });
    if (index + 1 < entries.length) {
      add('Move down', 'moveEntry', { ...data, neighborId: entries[index + 1].entryId, placement: 'after' });
    }
    return item;
  }));
}

function appendCredits(item: HTMLElement, entry: Parameters<typeof entryCredits>[0]) {
  for (const credit of entryCredits(entry)) {
    const label = document.createElement('span');
    label.className = 'queue-credits';
    label.textContent = credit;
    item.append(label);
  }
}

function updateDiagnostics() {
  const now = serverNow();
  const active = now === undefined ? snapshot?.active : currentAnchor(now);
  const projected = active && now !== undefined ? project(active, now) : undefined;
  const measured = player().position();
  const duration = player().duration();
  const drift = projected !== undefined && measured !== null ? projected - measured : undefined;
  const mismatch = active && duration !== null && Math.abs(duration - active.durationMs) > 3000;
  if (mode.value === 'youtube' && mismatch && active && active.entryId === snapshot?.active?.entryId &&
      ownMember()?.role === 'guest' && connected() && reportedEntry !== active.entryId) {
    reportedEntry = active.entryId;
    socket!.send(JSON.stringify({ type: 'playback_diagnostic', entryId: active.entryId, durationMs: Math.round(duration) }));
  }
  element('player-status').textContent = [player().state,
    mismatch ? 'Video duration differs from room metadata.' : '', guestDiagnostic].filter(Boolean).join(' · ');
  element('enable').hidden = mode.value !== 'youtube' || !youtube.state.startsWith('Playback blocked');
  element('diagnostics').textContent = JSON.stringify({
    connection, mode: mode.value, playerState: player().state, videoId: active?.videoId,
    entryId: active?.entryId, revision: snapshot?.revision, playbackRevision: snapshot?.playbackRevision,
    active: snapshot?.active, pending: snapshot?.pending, rttMs: clock.rtt,
    offsetMs: clock.offset, projectedMs: projected, measuredMs: measured, measuredDurationMs: duration,
    driftMs: drift, lastCorrection: correction, chat: chat.diagnostics,
  }, null, 2);
  return { active, drift, duration, mismatch };
}

function showCopyFallback(url?: string, version?: number) {
  permanentCopyVersion = version;
  const input = element<HTMLInputElement>('copy-fallback');
  input.hidden = !url;
  input.value = url ?? '';
  if (url) {
    input.focus();
    input.select();
  }
}

async function share(rotate: boolean) {
  const session = membership;
  if (!session || !seatFree()) return;
  const requestedAt = performance.now();
  let link = !rotate && requestedAt < inviteExpires ? inviteUrl : undefined;
  if (!link) {
    try {
      const result = await post<{ inviteUrl: string; inviteVersion?: number; inviteTtlMs?: number }>(
        '/' + session.roomId + (rotate ? '/rotate-invite' : '/invite'), undefined, session);
      const version = result.inviteVersion ?? 0;
      if (membership !== session || !seatFree() || version < inviteVersion) return;
      inviteVersion = version;
      inviteUrl = link = result.inviteUrl;
      inviteExpires = requestedAt + (result.inviteTtlMs ?? 30 * 60_000) - 60_000;
    } catch (error) {
      if (membership === session) report(error instanceof ApiError ? describe(error) : 'Could not get an invite link.');
      return;
    }
  }
  await copyInvite(link, () => membership === session && inviteUrl === link);
}

async function copyInvite(link: string, current: () => boolean, version?: number) {
  try {
    await navigator.clipboard.writeText(link);
    if (!current()) return;
    showCopyFallback();
    report(version === undefined ? 'Invite copied.' : 'Permanent link copied.');
  } catch {
    if (!current() || (version === undefined && !seatFree())) return;
    showCopyFallback(link, version);
    report('Select and copy the invite link.');
  }
}

async function permanentInvite(reset: boolean) {
  const session = membership;
  if (!session || !connected() || leaving || permanentInviteRequest === session ||
      snapshot?.permanentInviteVersion === undefined || (reset && ownMember()?.role !== 'host')) return;
  permanentInviteRequest = session;
  render();
  try {
    const result = await post<{ inviteUrl: string; permanentInviteVersion: number }>(
      '/' + session.roomId + (reset ? '/reset-permanent-invite' : '/permanent-invite'), undefined, session);
    const current = () => membership === session && !leaving &&
      (snapshot?.permanentInviteVersion ?? 0) <= result.permanentInviteVersion;
    if (!current()) return;
    if (reset) {
      showCopyFallback();
      report('Permanent link reset.');
    } else {
      await copyInvite(result.inviteUrl, current, result.permanentInviteVersion);
    }
  } catch (error) {
    if (membership === session) report(error instanceof ApiError ? describe(error) : 'Could not get an invite link.');
  } finally {
    if (permanentInviteRequest === session) {
      permanentInviteRequest = undefined;
      render();
    }
  }
}

async function updateRoom(operation: 'settings' | 'remove', data: unknown) {
  if (!membership || !connected() || updatingRoom || ownMember()?.role !== 'host') return;
  const session = membership;
  updatingRoom = true;
  render();
  try {
    const reply = await post<{ revision?: number }>('/' + session.roomId + '/' + operation, data, session);
    if (operation === 'settings' && reply.revision !== undefined &&
        !await waitForRoom(session, reply.revision)) throw new Error('Missing room confirmation');
  } catch (error) {
    report(describe(error));
    if (operation === 'settings' && membership === session &&
        (!(error instanceof ApiError) || error.message === 'INTERNAL_ERROR')) {
      void connect();
      if (await waitForRoom(session) && operation === 'settings' &&
          snapshot?.guestControls === (data as { guestControls: boolean }).guestControls) report('');
    }
  } finally {
    updatingRoom = false;
    render();
  }
}

function waitForRoom(session: Membership, revision = 0): Promise<boolean> {
  return new Promise((resolve) => {
    const finish = (confirmed: boolean) => {
      clearTimeout(timer);
      roomWaiters.delete(inspect);
      resolve(confirmed);
    };
    const inspect = () => {
      if (membership !== session) finish(false);
      else if (connected() && (snapshot?.revision ?? -1) >= revision) finish(true);
    };
    const timer = setTimeout(() => finish(false), 8000);
    roomWaiters.add(inspect);
    inspect();
  });
}

async function leave(forAccount = false): Promise<boolean> {
  if (!membership) return true;
  if (leaving) return false;
  if (!forAccount && ownMember()?.role === 'host' && !confirm('End the Jam for everyone?')) return false;
  leaving = true;
  render();
  try {
    await post('/' + membership.roomId + '/leave', undefined, membership);
    clearRoom('You left the room.');
  } catch (error) {
    if (error instanceof ApiError && ['ROOM_ENDED', 'INVALID_CREDENTIAL'].includes(error.message)) {
      clearRoom(describe(error));
    } else if (!forAccount && confirm('Departure could not be confirmed. Leave this device now? Your seat expires if you do not reconnect.')) {
      clearRoom('Left on this device. The room service could not confirm departure.');
    } else if (!connected()) {
      void connect();
    }
  } finally {
    leaving = false;
    render();
  }
  return !membership;
}

element('room-form').onsubmit = (event) => { event.preventDefault(); void enter(false); };
element('create').onclick = () => void enter(true);
element('leave').onclick = () => void leave();
element('copy-invite').onclick = () => void share(false);
element('rotate-invite').onclick = () => void share(true);
element('copy-permanent-invite').onclick = () => void permanentInvite(false);
element('reset-permanent-invite').onclick = () => void permanentInvite(true);
element<HTMLInputElement>('guest-controls').onchange = (event) => {
  void updateRoom('settings', { guestControls: (event.target as HTMLInputElement).checked });
};
for (const action of ['play', 'pause', 'next', 'previous'] as const) element(action).onclick = () => sendCommand(action);
element('clear-up-next').onclick = () => sendCommand('clearUpNext');
seekBar.onpointerdown = () => { scrubbedEntry = playbackAnchor()?.entryId; };
seekBar.oninput = () => renderSeekbar(true);
seekBar.onchange = () => {
  const active = playbackAnchor();
  if (!active || (scrubbedEntry !== undefined && active.entryId !== scrubbedEntry)) return;
  sendCommand('seek', { positionMs: Math.min(active.durationMs, seekBar.valueAsNumber * 1000) });
};
for (const event of ['pointerup', 'pointercancel']) {
  window.addEventListener(event, () => {
    if (scrubbedEntry !== undefined) setTimeout(() => { scrubbedEntry = undefined; }, 0);
  });
}
element('enqueue-form').onsubmit = (event) => {
  event.preventDefault();
  sendCommand('enqueue', fixtures[Number(fixtureSelect.value)]);
};
element('play-track').onclick = () => sendCommand('playTrack', fixtures[Number(fixtureSelect.value)]);
mode.onchange = () => {
  appPlayerStop();
  const real = mode.value === 'youtube';
  element('embed').hidden = !real;
  element('simulation').hidden = real;
  if (real && !youtubeAttached) {
    youtubeAttached = true;
    attachYouTube(youtube, () => { youtubeAttached = false; });
  }
  applyTimeline(true);
};
element('enable').onclick = () => youtube.enable();
element('resync').onclick = () => { applyTimeline(true); correction = 'Manual resync'; };
element<HTMLInputElement>('load-delay').onchange = (event) => {
  simulated.loadDelay = Math.max(0, Math.min(30_000, (event.target as HTMLInputElement).valueAsNumber || 0));
};
element('buffer').onclick = () => {
  simulated.buffer(3000);
  const now = serverNow();
  const active = now === undefined ? undefined : currentAnchor(now);
  if (active && now !== undefined) simulated.follow(active, () => serverNow() ?? now);
};
element('drop').onclick = () => {
  manuallyDropped = true;
  attempt++;
  clearTimeout(reconnectTimer);
  socket?.close();
  socket = undefined;
  chat.disconnect();
  reactions.disconnect();
  connection = 'Reconnecting · simulation paused the connection';
  render();
};
element('reconnect').onclick = () => { manuallyDropped = false; void connect(); };
element('copy-diagnostics').onclick = async () => {
  try {
    updateDiagnostics();
    await navigator.clipboard.writeText(element('diagnostics').textContent ?? '');
    report('Diagnostics copied.');
  } catch { report('Could not copy diagnostics.'); }
};

setInterval(() => { if (membership) renderSeekbar(); }, 250);
setInterval(() => { if (snapshot?.sleepTimers?.length) renderSleepCountdowns(); }, 1000);
setInterval(() => {
  if (!membership) return;
  const { active, drift, duration, mismatch } = updateDiagnostics();
  if (active?.playing && active.transitionId === appliedTransition && player().state === 'Playing') {
    const entry = snapshot?.currentTrack?.entryId === active.entryId
      ? snapshot.currentTrack : snapshot?.queue.find((entry) => entry.entryId === active.entryId);
    if (entry) songTurn.recordPlayback(entry);
  }
  if (!active?.playing || player().state !== 'Playing' ||
      duration === null || mismatch || drift === undefined || Math.abs(drift) < playbackDriftMs) {
    correctionSamples = 0;
    return;
  }
  if (++correctionSamples >= 2 && performance.now() - lastCorrection > 5000) {
    applyTimeline(true);
    lastCorrection = performance.now();
    correction = 'Seek correction (' + Math.round(drift) + ' ms)';
  }
}, 2000);
setInterval(probe, 20_000);
setInterval(retryCommands, 4000);
document.addEventListener('visibilitychange', () => {
  if (!document.hidden) void profiles.restore();
  if (!document.hidden && membership) {
    probe();
    applyTimeline();
  }
});
window.addEventListener('online', () => {
  void profiles.restore(true).then(() => profiles.sync());
  if (!socketOpen()) void connect();
  else probe();
});

readInviteFragment();
void profiles.restore().then(() => profiles.sync());
try {
  const stored = JSON.parse(readStored('sessionStorage', sessionKey) ?? 'null') as Membership | null;
  if (stored && roomPattern.test(stored.roomId) && opaque.test(stored.credential)) {
    membership = stored;
    chat.start();
    if (inviteFromFragment && inviteFromFragment.roomId !== stored.roomId) {
      pageMessage = 'Leave the current room before joining the new invite.';
    }
    void connect();
  }
} catch { writeStored('sessionStorage', sessionKey); }
render();
