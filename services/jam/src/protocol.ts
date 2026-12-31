export type RoomProfile = PublicProfile | { userId: string; profileRevision: number; deleted: true };
export type PublicProfile = {
  userId: string;
  displayName: string;
  username: string;
  hasAvatar: boolean;
  avatarRevision: number;
  profileRevision: number;
};

export const protocol = 'musii-jam.v1';
export const maxMessageBytes = 8192;
export const maxCollectionMessageBytes = 160 * 1024;
export const maxMembers = 5;
export const maxQueueEntries = 50;
export const maxLargeQueueEntries = 200;
export const chatRetentionMs = 15 * 60_000;
export const chatCleanupDelayMs = 30_000;
export const chatRateWindowMs = 10_000;
export const chatMemberLimit = 5;
export const chatRoomLimit = 300;
export const chatBodyCodePoints = 500;
export const chatBodyBytes = 2048;
export const chatRetryMs = 60_000;
export const chatTypingIdleMs = 4000;
export const chatTypingRefreshMs = 1250;
export const chatTypingLeaseMs = chatTypingIdleMs + 2 * chatTypingRefreshMs;
export const trackChangeQuietMs = 900;
export const playbackDriftMs = 5000;
export const graceMs = 60_000;
export const idleMs = 30 * 60_000;
export const maxRoomMs = 6 * 60 * 60_000;
export const terminalMs = 24 * 60 * 60_000;
export const allowedVideo = /^[\w-]{11}$/;
export const opaque = /^[\w-]{43}$/;
export const roomPattern = /^[\w-]{22}$/;
export const encoder = new TextEncoder();

export type Role = 'host' | 'guest';
export type Track = { videoId: string; title: string; artist?: string; durationMs: number };
export type Credit = { memberId: string; displayName: string };
export type Entry = Track & { entryId: string; initialPositionMs?: number; addedBy?: Credit | 'system'; pickedBy?: Credit };
export type SongTurn = { assignmentId: string; memberId: string };
export const sleepMinutes = [5, 15, 30, 45, 60];
export type SleepTimerData = (
  { minutes: number; finishCurrentSong?: false } | { entryId: string }
) & { successorId?: string };
export type SleepTimerView = SleepTimerData & {
  memberId: string; endsAtServerMs?: number; remainingMs?: number; finishingSong?: boolean;
};
export type Anchor = {
  transitionId: string;
  positionSyncId?: string;
  replay?: true;
  entryId: string;
  videoId: string;
  positionMs: number;
  effectiveAtServerMs: number;
  playing: boolean;
  durationMs: number;
};
export type RepeatMode = 'off' | 'all' | 'one';
export type MemberView = { memberId: string; displayName: string; role: Role; connected: boolean; songTurn?: boolean };
export type Snapshot = {
  type: 'room_snapshot';
  roomId: string;
  clockEpoch: string;
  revision: number;
  playbackRevision: number;
  guestControls?: boolean;
  inviteVersion?: number;
  permanentInviteVersion?: number;
  canGoPrevious?: boolean;
  shuffle?: boolean;
  repeatMode?: RepeatMode;
  collectionPlayback?: boolean;
  enqueueNext?: true;
  collectionQueueLimit?: number;
  clearUpNext?: boolean;
  chat?: boolean;
  chatReplies?: true;
  chatActivity?: true;
  chatTyping?: true;
  chatImages?: true;
  chatSongs?: true;
  chatSongMoments?: true;
  momentPlaybackOffsets?: true;
  songReactions?: true;
  songReactionState?: SongReactionState | null;
  songTurn?: SongTurn | null;
  songTurnRevision?: number;
  sleepTimers?: SleepTimerView[];
  sleepTimerFinishesSong?: true;
  sleepTimerFinishSongOptional?: true;
  active: Anchor | null;
  pending: Anchor | null;
  currentTrack: Entry | null;
  queue: Entry[];
  members: MemberView[];
};
export type Session = { roomId: string; memberId: string; credential: string; inviteUrl?: string; snapshot: Snapshot };
export type QueueMove = { entryId: string; neighborId: string; placement: 'before' | 'after' };
export type TurnAction = 'giveTurn' | 'endTurn' | 'passTurn' | 'pickTurn';
export type TurnData = {
  assignmentId: string | null; expectedTurnRevision?: number; targetId?: string; track?: Track;
};
export const isTurnAction = (action: unknown): action is TurnAction =>
  action === 'giveTurn' || action === 'endTurn' || action === 'passTurn' || action === 'pickTurn';
export type CollectionData = { tracks: Track[]; largeQueue?: true; collectionId?: string; reportsCompletion?: true };
export const isCollectionAction = (action: unknown): action is 'playCollection' | 'enqueueCollection' | 'enqueueNext' | 'appendCollection' =>
  action === 'playCollection' || action === 'enqueueCollection' || action === 'enqueueNext' || action === 'appendCollection';
export type Action = 'enqueue' | 'playTrack' | 'playCollection' | 'enqueueCollection' | 'enqueueNext' | 'play' | 'pause' | 'seek' | 'next' | 'previous'
  | 'setShuffle' | 'setRepeat' | 'playNow' | 'playNext' | 'removeEntry' | 'moveEntry' | 'clearUpNext' | 'appendCollection' | 'finishCollection' | 'setSleepTimer' | 'cancelSleepTimer' | 'songMoment' | TurnAction;
export type MomentCommand = {
  sequence: number; operation: 'jump' | 'now' | 'next' | 'append'; entryId?: string; resolvedDurationMs?: number;
};
export type Command = {
  type: 'command'; commandId: string; action: Action; expectedPlaybackRevision?: number;
  data?: (Track & { initialPositionMs?: number }) | CollectionData | { collectionId: string } | { positionMs: number } | { entryId: string } | QueueMove | TurnData | SleepTimerData | MomentCommand | { enabled: boolean } | { mode: RepeatMode };
};
export type Ack = {
  type: 'command_ack'; commandId: string; accepted: boolean; code?: string;
  revision: number; playbackRevision: number;
  addedTracks?: number;
};
export type Pong = {
  type: 'clock_pong'; probeId: string; clockEpoch: string; serverReceivedAtMs: number; serverSentAtMs: number;
};
export const jamImageBytes = 2_000_000;
export const jamImageSide = 1600;
export type ImageMime = 'image/jpeg' | 'image/png' | 'image/webp';
export type ChatImage = {
  id: string; mime: ImageMime; width: number; height: number; size: number; expiresAt: number;
};
export type ChatQuote = { sequence: number; senderName: string; body: string; photoExpiresAt?: number };
export const maxMomentSegmentMs = 30_000;
export const maxLyricTimingSegmentMs = 60_000;
export const momentLyricSources = ['lrclib', 'youtube_music', 'netease', 'qq_music'] as const;
export type MomentLyrics = {
  source: typeof momentLyricSources[number]; timing: 'synchronized' | 'manual'; lines: string[];
};
export type SongMoment = {
  schemaVersion: 1; track: Track; startMs?: number; endMs?: number; lyrics?: MomentLyrics;
};
export type ChatMessage = {
  sequence: number; senderId: string; senderName: string; body: string; clientId: string; acceptedAt: number;
  quote?: ChatQuote;
} & (
  { kind?: 'text'; media?: never; song?: never; moment?: never } |
  { kind: 'image'; media: ChatImage; song?: never; moment?: never } |
  { kind: 'song'; song: Track; media?: never; moment?: never }
  | { kind: 'song_moment'; moment: SongMoment; song?: never; media?: never }
);
export type ActivityDraft = {
  kind: 'presence' | 'sleepTimer' | 'settings' | 'songTurn' | 'track' | 'queue';
  text: string;
};
export type ChatActivity = ActivityDraft & { sequence: number; acceptedAt: number };
export type ChatErrorCode = 'CHAT_INVALID_ID' | 'CHAT_INVALID_BODY' | 'CHAT_ID_REUSED' | 'CHAT_INVALID_CURSOR'
  | 'CHAT_INVALID_QUOTE' | 'CHAT_QUOTE_UNAVAILABLE' | 'CHAT_INVALID_SONG' | 'CHAT_INVALID_MOMENT'
  | 'CHAT_RATE_LIMIT' | 'CHAT_BUFFER_FULL' | 'CHAT_REQUEST_LIMIT' | 'CHAT_NOT_SYNCED'
  | 'CHAT_MEMBERSHIP' | 'CHAT_ROOM_ENDED' | 'CHAT_TEMPORARY';
export type ChatEvent =
  | { type: 'chat_replay'; messages: ChatMessage[] }
  | { type: 'chat_replay'; activities: ChatActivity[] }
  | { type: 'chat_replay'; complete: true; highWater: number; activityHighWater?: number; expiredGap: boolean }
  | { type: 'chat_message'; message: ChatMessage }
  | { type: 'chat_activity'; activity: ChatActivity }
  | { type: 'chat_typing'; memberId: string; active: boolean }
  | { type: 'chat_ack'; clientId: string; sequence: number }
  | { type: 'chat_error'; code: ChatErrorCode; clientId?: string; retryAt?: number; retryAfterMs?: number };
export const songReactionIds = ['love', 'fire', 'emotional', 'vibing', 'appreciation', 'chill'] as const;
export type SongReaction = typeof songReactionIds[number];
export type SongReactionState = {
  roundId: string; entryId: string; counts: Partial<Record<SongReaction, number>>;
  selected: SongReaction | null; version: number;
};
export type SongReactionEvent =
  | ({ type: 'song_reaction_state'; commandId?: string;
       change?: { memberId: string; displayName: string; reaction: SongReaction | null } } & SongReactionState)
  | { type: 'song_reaction_error'; commandId: string; code: string; state?: SongReactionState };
export type ProfileRoster = {
  type: 'musii_profiles'; version: number;
  members: { memberId: string; displayName: string; profile?: PublicProfile }[];
};
export type ServerMessage = ProfileRoster | Snapshot | Ack | Pong | ChatEvent | SongReactionEvent
  | { type: 'room_ended'; reason: string }
  | { type: 'playback_diagnostic'; entryId: string; deltaMs: number };

export class RequestError extends Error {
  constructor(readonly code: string, readonly status = 400) { super(code); }
}

export function object(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) throw new RequestError('INVALID_REQUEST');
  return value as Record<string, unknown>;
}

export function whole(value: unknown, code = 'INVALID_REQUEST'): number {
  if (typeof value !== 'number' || !Number.isSafeInteger(value)) throw new RequestError(code);
  return value;
}

function cleanText(value: unknown, points: number, bytes: number, code: string): string {
  if (typeof value !== 'string' || /[\p{Cc}\p{Cs}]/u.test(value)) throw new RequestError(code);
  const text = value.normalize('NFC').trim();
  if (!text || [...text].length > points || encoder.encode(text).length > bytes) throw new RequestError(code);
  return text;
}

export function displayName(value: unknown): string {
  return cleanText(value, 24, 96, 'INVALID_NAME');
}

export function chatClientId(value: unknown): value is string {
  return typeof value === 'string' && /^[\w-]{1,64}$/.test(value);
}

export function chatBody(value: unknown, allowEmpty = false): string {
  if (typeof value !== 'string') throw new RequestError('CHAT_INVALID_BODY');
  const text = value.replace(/\r\n?/g, '\n');
  if (/[\x00-\x09\x0b-\x1f\x7f-\x9f\p{Cs}]/u.test(text)) throw new RequestError('CHAT_INVALID_BODY');
  const trimmed = text.trim();
  if ((!trimmed && !allowEmpty) || [...trimmed].length > chatBodyCodePoints || encoder.encode(trimmed).length > chatBodyBytes) {
    throw new RequestError('CHAT_INVALID_BODY');
  }
  return trimmed;
}

export function track(value: unknown): Track {
  return trackMetadata(value, 1);
}

function trackMetadata(value: unknown, minimumDuration: number): Track {
  const data = object(value);
  const { videoId } = data;
  const durationMs = whole(data.durationMs, 'INVALID_TRACK');
  if (typeof videoId !== 'string' || !allowedVideo.test(videoId) || durationMs < minimumDuration || durationMs > 7_200_000) {
    throw new RequestError('INVALID_TRACK');
  }
  return {
    videoId, durationMs,
    title: cleanText(data.title, 100, 200, 'INVALID_TRACK'),
    ...(data.artist == null ? {} : { artist: cleanText(data.artist, 70, 120, 'INVALID_TRACK') }),
  };
}

export function songMoment(value: unknown, knownDuration?: (videoId: string) => number | undefined): SongMoment {
  const code = 'CHAT_INVALID_MOMENT';
  const data = object(value);
  const song = trackMetadata(data.track, 0);
  if (data.schemaVersion !== 1 ||
      Object.keys(data).some((key) => !['schemaVersion', 'track', 'startMs', 'endMs', 'lyrics'].includes(key)) ||
      Object.keys(object(data.track)).some((key) => !['videoId', 'title', 'artist', 'durationMs'].includes(key))) throw new RequestError(code);
  let lyrics: MomentLyrics | undefined;
  if (data.lyrics !== undefined) {
    const { source, timing, lines } = object(data.lyrics);
    const approved = momentLyricSources.find((item) => item === source);
    if (!approved || (timing !== 'synchronized' && timing !== 'manual') ||
        !Array.isArray(lines) || lines.length < 1 || lines.length > 4 ||
        Object.keys(object(data.lyrics)).some((key) => !['source', 'timing', 'lines'].includes(key))) throw new RequestError(code);
    const excerpt = lines.map((line) => cleanText(line, 400, 1024, code));
    const text = excerpt.join('\n');
    if ([...text].length > 400 || encoder.encode(text).length > 1024) throw new RequestError(code);
    lyrics = { source: approved, timing, lines: excerpt };
  }
  const startMs = data.startMs === undefined ? undefined : whole(data.startMs, code);
  const endMs = data.endMs === undefined ? undefined : whole(data.endMs, code);
  const known = knownDuration?.(song.videoId);
  const duration = song.durationMs > 0 ? Math.min(song.durationMs, known ?? song.durationMs) : known;
  const timedLyrics = lyrics?.timing === 'synchronized';
  const limit = timedLyrics ? maxLyricTimingSegmentMs : maxMomentSegmentMs;
  if (startMs === undefined ? (!lyrics || timedLyrics || endMs !== undefined) :
      (startMs < 0 || startMs >= (duration ?? 7_200_000) || (endMs !== undefined &&
      (song.durationMs === 0 || duration === undefined || endMs > duration || endMs <= startMs || endMs - startMs > limit ||
        (!timedLyrics && endMs - startMs < 1000))))) throw new RequestError(code);
  return { schemaVersion: 1, track: song, ...(startMs !== undefined && { startMs }),
    ...(endMs !== undefined && { endMs }), ...(lyrics && { lyrics }) };
}

export function momentTime(ms: number): string {
  const seconds = Math.floor(ms / 1000);
  const minutes = Math.floor(seconds / 60);
  const remainder = String(seconds % 60).padStart(2, '0');
  return minutes < 60 ? `${minutes}:${remainder}` :
    `${Math.floor(minutes / 60)}:${String(minutes % 60).padStart(2, '0')}:${remainder}`;
}

export function momentLabel(moment: SongMoment): string {
  if (moment.startMs === undefined) return 'Lyrics';
  return momentTime(moment.startMs) + (moment.endMs === undefined ? '' : `–${momentTime(moment.endMs)}`);
}

export function command(value: Record<string, unknown>, supportsLargeQueue = false): Command {
  const { commandId, action, expectedPlaybackRevision } = value;
  if (typeof commandId !== 'string' || !/^[\w-]{1,64}$/.test(commandId)) throw new RequestError('INVALID_COMMAND');
  if (action === 'songMoment') {
    const { sequence, operation, entryId, resolvedDurationMs } = object(value.data);
    const target = whole(sequence, 'INVALID_COMMAND');
    if (target < 1 || (operation !== 'jump' && operation !== 'now' && operation !== 'next' && operation !== 'append')) {
      throw new RequestError('INVALID_COMMAND');
    }
    const measured = resolvedDurationMs === undefined ? undefined : whole(resolvedDurationMs, 'INVALID_COMMAND');
    if (measured !== undefined && (measured < 1 || measured > 7_200_000)) throw new RequestError('INVALID_COMMAND');
    return { type: 'command', commandId, action, data: { sequence: target, operation,
      ...(measured !== undefined && { resolvedDurationMs: measured }),
      ...(operation === 'jump' && { entryId: queueEntryId(entryId) }) },
      ...((operation === 'jump' || operation === 'now') &&
        { expectedPlaybackRevision: whole(expectedPlaybackRevision, 'INVALID_COMMAND') }) };
  }
  if (action === 'cancelSleepTimer') return { type: 'command', commandId, action };
  if (action === 'setSleepTimer') {
    const data = object(value.data);
    const successor = data.successorId === undefined ? {} : { successorId: turnId(data.successorId) };
    if (data.entryId !== undefined && data.minutes === undefined) {
      if (data.finishCurrentSong !== undefined) throw new RequestError('INVALID_COMMAND');
      return { type: 'command', commandId, action, data: { entryId: queueEntryId(data.entryId), ...successor } };
    }
    const minutes = whole(data.minutes, 'INVALID_COMMAND');
    if (data.entryId !== undefined || !sleepMinutes.includes(minutes)) throw new RequestError('INVALID_COMMAND');
    if (data.finishCurrentSong !== undefined && typeof data.finishCurrentSong !== 'boolean') {
      throw new RequestError('INVALID_COMMAND');
    }
    return { type: 'command', commandId, action, data: {
      minutes, ...successor, ...(data.finishCurrentSong === false ? { finishCurrentSong: false } : {}),
    } };
  }
  if (isTurnAction(action)) {
    const data = object(value.data);
    const parsed: TurnData = {
      assignmentId: action === 'giveTurn' && data.assignmentId === null ? null : turnId(data.assignmentId),
    };
    if (parsed.assignmentId === null) {
      parsed.expectedTurnRevision = whole(data.expectedTurnRevision, 'INVALID_COMMAND');
      if (parsed.expectedTurnRevision < 0) throw new RequestError('INVALID_COMMAND');
    }
    if (action === 'giveTurn' || action === 'passTurn') parsed.targetId = turnId(data.targetId);
    if (action === 'pickTurn') {
      try { parsed.track = track(data.track); }
      catch (error) {
        if (!(error instanceof RequestError)) throw error;
        throw new RequestError('TURN_INVALID_TRACK');
      }
    }
    return { type: 'command', commandId, action, data: parsed };
  }
  if (action === 'enqueue') return { type: 'command', commandId, action, data: track(value.data) };
  if (action === 'setShuffle' || action === 'setRepeat') {
    const data = object(value.data);
    const revision = whole(expectedPlaybackRevision, 'INVALID_COMMAND');
    if (action === 'setShuffle' && typeof data.enabled === 'boolean') {
      return { type: 'command', commandId, action, expectedPlaybackRevision: revision, data: { enabled: data.enabled } };
    }
    if (action === 'setRepeat' && (data.mode === 'off' || data.mode === 'all' || data.mode === 'one')) {
      return { type: 'command', commandId, action, expectedPlaybackRevision: revision, data: { mode: data.mode } };
    }
    throw new RequestError('INVALID_COMMAND');
  }
  if (action === 'clearUpNext') return { type: 'command', commandId, action };
  if (action === 'finishCollection') {
    return { type: 'command', commandId, action, data: { collectionId: turnId(object(value.data).collectionId) } };
  }
  if (isCollectionAction(action)) {
    const { tracks, collectionId, reportsCompletion } = object(value.data);
    if (action === 'enqueueNext' && collectionId !== undefined) throw new RequestError('INVALID_COMMAND');
    if ((action === 'appendCollection' || collectionId !== undefined) && !supportsLargeQueue) {
      throw new RequestError('INVALID_COMMAND');
    }
    const limit = (supportsLargeQueue ? maxLargeQueueEntries : maxQueueEntries) + Number(action === 'playCollection');
    if (!Array.isArray(tracks) || tracks.length === 0 || tracks.length > limit) throw new RequestError('INVALID_COMMAND');
    return {
      type: 'command', commandId, action,
      data: {
        tracks: tracks.map(track),
        ...(supportsLargeQueue ? { largeQueue: true } : {}),
        ...(action === 'appendCollection' || collectionId !== undefined ? { collectionId: turnId(collectionId) } : {}),
        ...(reportsCompletion === true && collectionId !== undefined ? { reportsCompletion: true } : {}),
      },
      ...(action === 'playCollection' ? { expectedPlaybackRevision: whole(expectedPlaybackRevision, 'INVALID_COMMAND') } : {}),
    };
  }
  if (action === 'playNext' || action === 'removeEntry' || action === 'playNow' || action === 'moveEntry') {
    const data = object(value.data);
    const entryId = queueEntryId(data.entryId);
    if (action === 'moveEntry') {
      const neighborId = queueEntryId(data.neighborId);
      const placement = data.placement;
      if (entryId === neighborId || (placement !== 'before' && placement !== 'after')) {
        throw new RequestError('INVALID_COMMAND');
      }
      return { type: 'command', commandId, action, data: { entryId, neighborId, placement } };
    }
    if (action !== 'playNow') return { type: 'command', commandId, action, data: { entryId } };
    return {
      type: 'command', commandId, action, data: { entryId },
      expectedPlaybackRevision: whole(expectedPlaybackRevision, 'INVALID_COMMAND'),
    };
  }
  if (action !== 'playTrack' && action !== 'play' && action !== 'pause' &&
      action !== 'seek' && action !== 'next' && action !== 'previous') throw new RequestError('INVALID_COMMAND');
  return {
    type: 'command', commandId, action,
    expectedPlaybackRevision: whole(expectedPlaybackRevision, 'INVALID_COMMAND'),
    ...(action === 'playTrack' ? { data: track(value.data) } : {}),
    ...(action === 'seek' ? { data: { positionMs: whole(object(value.data).positionMs, 'INVALID_COMMAND') } } : {}),
  };
}

function queueEntryId(value: unknown): string {
  if (typeof value !== 'string' || !/^[\w-]{12}$/.test(value)) throw new RequestError('INVALID_COMMAND');
  return value;
}

function turnId(value: unknown): string {
  if (typeof value !== 'string' || !roomPattern.test(value)) throw new RequestError('INVALID_COMMAND');
  return value;
}

export function entryCredits(entry: Entry): string[] {
  const adder = entry.addedBy;
  const lines = [adder === 'system' ? 'Added automatically' : 'Added by ' + (adder?.displayName ?? 'unknown')];
  if (entry.pickedBy && (adder === 'system' || adder?.memberId !== entry.pickedBy.memberId)) {
    lines.push('Picked by ' + entry.pickedBy.displayName);
  }
  return lines;
}

export const coalescesTrackChange = (action: Action) => action === 'next' || action === 'playTrack';

export function project(anchor: Anchor, now: number): number {
  const elapsed = anchor.playing ? Math.max(0, now - anchor.effectiveAtServerMs) : 0;
  return Math.max(0, Math.min(anchor.durationMs, anchor.positionMs + elapsed));
}

export function id(bytes = 16): string {
  return btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(bytes))))
    .replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
}

export async function digest(secret: string): Promise<string> {
  const data = await crypto.subtle.digest('SHA-256', encoder.encode(secret));
  return btoa(String.fromCharCode(...new Uint8Array(data)));
}

export function sameHash(a: string, b: string): boolean {
  let mismatch = a.length ^ b.length;
  // Every input is a base64 SHA-256 digest.
  for (let i = 0; i < 44; i++) mismatch |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return mismatch === 0;
}
