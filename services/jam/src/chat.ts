import {
  type ActivityDraft, type ChatActivity, type ChatEvent, type ChatImage, type ChatMessage, type ChatQuote, type Track, type SongMoment, momentLabel,
  chatCleanupDelayMs, chatMemberLimit, chatRateWindowMs, chatRetentionMs,
  chatRoomLimit, encoder, maxMessageBytes,
} from './protocol';
import type { Member } from './reducer';

const metadataKey = 'chat';
const activityKey = 'chatActivity';
type ChatMetadata = { sequence: number; cleanupAt: number | null; quotes?: true; media?: true; songs?: true; moments?: true };
type ChatRow = Omit<ChatMessage, 'quote' | 'kind' | 'media' | 'song' | 'moment'> & {
  quote?: string | null; media?: string | null; song?: string | null; moment?: string | null;
};
type ChatCapabilities = { images: boolean; songs: boolean; moments: boolean };
type SendOptions = {
  replyTo?: number;
  attachment?: { media: ChatImage; song?: never; moment?: never } | { song: Track; media?: never; moment?: never } | { moment: SongMoment; media?: never; song?: never };
  validateMoment?: () => boolean;
  onInsert?: (message: ChatMessage) => void;
};
type ActivityRow = ChatActivity & { messageSequence: number };
type SendResult =
  | { message: ChatMessage; duplicate: boolean }
  | { error: 'CHAT_ID_REUSED' | 'CHAT_RATE_LIMIT' | 'CHAT_BUFFER_FULL' | 'CHAT_QUOTE_UNAVAILABLE' | 'CHAT_INVALID_MOMENT'; retryAt?: number };

const messageColumns = 'sequence, senderId, senderName, body, clientId, acceptedAt';

function fromRow({ quote, media, song, moment, ...row }: ChatRow): ChatMessage {
  const message = { ...row, ...(quote && { quote: JSON.parse(quote) as ChatQuote }) };
  if (moment) return { ...message, kind: 'song_moment', moment: JSON.parse(moment) as SongMoment };
  if (song) return { ...message, kind: 'song', song: JSON.parse(song) as Track };
  return media ? { ...message, kind: 'image', media: JSON.parse(media) as ChatImage } : message;
}

function columns(metadata: ChatMetadata | undefined) {
  return messageColumns + (metadata?.quotes ? ', quote' : '') +
    (metadata?.media ? ', media' : '') + (metadata?.songs ? ', song' : '') + (metadata?.moments ? ', moment' : '');
}

function projectMessage(message: ChatMessage, { images, songs, moments }: ChatCapabilities): ChatMessage {
  const { quote } = message;
  const projected = !images && quote?.photoExpiresAt !== undefined
    ? { ...message, quote: { sequence: quote.sequence, senderName: quote.senderName, body: quote.body } }
    : message;
  if (projected.kind === 'song_moment' && !moments) {
    const { kind, moment, ...base } = projected;
    return { ...base, body: momentExcerpt(moment) };
  }
  if (projected.kind === 'song' && !songs) {
    const { kind, song, ...base } = projected;
    return { ...base, body: `♫ ${song.title}${base.body ? ` · ${base.body}` : ''}` };
  }
  if (projected.kind === 'image' && !images) {
    const { kind, media, ...base } = projected;
    return { ...base, body: '📷 Photo — update Musii to view' };
  }
  return projected;
}

function momentExcerpt(moment: SongMoment) {
  return `♫ ${moment.track.title} · ${momentLabel(moment)}`;
}

export function projectChat(event: ChatEvent, capabilities: ChatCapabilities): ChatEvent {
  if (event.type === 'chat_message') return { ...event, message: projectMessage(event.message, capabilities) };
  return event;
}

export class RoomChat {
  constructor(private readonly storage: DurableObjectStorage) {}

  private get sql() { return this.storage.sql; }
  private get metadata() { return this.storage.kv.get<ChatMetadata>(metadataKey); }
  private get activityMetadata() { return this.storage.kv.get<ChatMetadata>(activityKey); }
  get deadline() {
    return Math.min(this.metadata?.cleanupAt ?? Infinity, this.activityMetadata?.cleanupAt ?? Infinity);
  }

  clear() {
    this.sql.exec('DROP TABLE IF EXISTS chat_messages');
    this.sql.exec('DROP TABLE IF EXISTS chat_activity');
    this.storage.kv.delete(metadataKey);
    this.storage.kv.delete(activityKey);
  }

  clean(now: number) {
    this.cleanTable('chat_messages', metadataKey, this.metadata, now);
    this.cleanTable('chat_activity', activityKey, this.activityMetadata, now);
  }

  private cleanTable(table: 'chat_messages' | 'chat_activity', key: string, metadata: ChatMetadata | undefined, now: number) {
    if (!metadata?.cleanupAt || metadata.cleanupAt > now) return;
    const hasMedia = table === 'chat_messages' && metadata.media;
    const cleanup = hasMedia ? `CASE WHEN media IS NULL THEN expiresAt + ${chatCleanupDelayMs} ELSE expiresAt END`
      : `expiresAt + ${chatCleanupDelayMs}`;
    this.sql.exec(`DELETE FROM ${table} WHERE expiresAt <= ?`, now);
    const { expiry } = this.sql.exec<{ expiry: number | null }>(
      `SELECT min(${cleanup}) AS expiry FROM ${table}`,
    ).one();
    this.storage.kv.put(key, { ...metadata, cleanupAt: expiry });
  }

  // Called inside the room transaction. Each row follows the last chat message
  // accepted before it, without consuming a message sequence or quota slot.
  addActivities(drafts: ActivityDraft[], now: number): ChatActivity[] {
    if (!drafts.length) return [];
    const metadata = this.activityMetadata;
    if (!metadata) {
      this.sql.exec(`CREATE TABLE IF NOT EXISTS chat_activity (
        sequence INTEGER PRIMARY KEY, messageSequence INTEGER NOT NULL,
        kind TEXT NOT NULL, text TEXT NOT NULL, acceptedAt INTEGER NOT NULL, expiresAt INTEGER NOT NULL
      )`);
    }
    const messageSequence = this.metadata?.sequence ?? 0;
    const expiresAt = now + chatRetentionMs;
    let sequence = metadata?.sequence ?? 0;
    const activities = drafts.map((draft) => {
      const activity = { ...draft, sequence: ++sequence, acceptedAt: now };
      this.sql.exec('INSERT INTO chat_activity VALUES (?, ?, ?, ?, ?, ?)',
        sequence, messageSequence, activity.kind, activity.text, now, expiresAt);
      return activity;
    });
    this.storage.kv.put(activityKey, {
      sequence, cleanupAt: Math.min(metadata?.cleanupAt ?? Infinity, expiresAt + chatCleanupDelayMs),
    });
    return activities;
  }

  replay(now: number, after: number | undefined, activityAfter: number | undefined, capabilities: ChatCapabilities, deliver: (event: ChatEvent) => void) {
    const metadata = this.metadata;
    const highWater = metadata?.sequence ?? 0;
    const cursor = after ?? 0;
    const rows = cursor < highWater ? this.sql.exec<ChatRow>(
      `SELECT ${columns(metadata)}
       FROM chat_messages WHERE sequence > ? AND sequence <= ? AND expiresAt > ? ORDER BY sequence`,
      cursor, highWater, now,
    ) : [];
    const activityHighWater = activityAfter === undefined ? undefined : this.activityMetadata?.sequence ?? 0;
    const activityRows = activityAfter !== undefined && activityHighWater !== undefined && activityAfter < activityHighWater
      ? this.sql.exec<ActivityRow>(
        `SELECT sequence, messageSequence, kind, text, acceptedAt FROM chat_activity
         WHERE sequence > ? AND sequence <= ? AND expiresAt > ? ORDER BY sequence`,
        activityAfter, activityHighWater, now,
      ) : [];
    const activities = activityRows[Symbol.iterator]();
    let nextActivity = activities.next();
    let expiredGap = false;
    let previous = cursor;
    let page: ChatMessage[] = [];
    let activityPage: ChatActivity[] = [];
    const envelopeBytes = encoder.encode(JSON.stringify({ type: 'chat_replay', activities: [] })).length;
    let bytes = envelopeBytes;
    const flush = () => {
      if (page.length) deliver({ type: 'chat_replay', messages: page });
      if (activityPage.length) deliver({ type: 'chat_replay', activities: activityPage });
      page = [];
      activityPage = [];
      bytes = envelopeBytes;
    };
    const sendActivitiesBefore = (messageSequence: number) => {
      while (!nextActivity.done && nextActivity.value.messageSequence < messageSequence) {
        const { messageSequence: _, ...activity } = nextActivity.value;
        const cost = encoder.encode(JSON.stringify(activity)).length + 1;
        if (page.length || bytes + cost > maxMessageBytes) flush();
        activityPage.push(activity);
        bytes += cost;
        nextActivity = activities.next();
      }
    };
    for (const row of rows) {
      sendActivitiesBefore(row.sequence);
      const message = projectMessage(fromRow(row), capabilities);
      if (after !== undefined && row.sequence !== previous + 1) expiredGap = true;
      previous = row.sequence;
      const cost = encoder.encode(JSON.stringify(message)).length + 1;
      if (activityPage.length || bytes + cost > maxMessageBytes) flush();
      page.push(message);
      bytes += cost;
    }
    sendActivitiesBefore(Infinity);
    flush();
    deliver({
      type: 'chat_replay', complete: true, highWater, activityHighWater,
      expiredGap: expiredGap || (after !== undefined && previous < highWater),
    });
  }

  findMoment(sequence: number, now: number): SongMoment | undefined {
    if (!this.metadata?.moments) return;
    const row = this.sql.exec<{ moment: string }>(
      'SELECT moment FROM chat_messages WHERE sequence = ? AND expiresAt > ? AND moment IS NOT NULL', sequence, now,
    ).toArray()[0];
    return row && JSON.parse(row.moment) as SongMoment;
  }

  async accept(sender: Member, clientId: string, body: string, now: number, roomDeadline: number,
               { replyTo, attachment, onInsert, validateMoment }: SendOptions): Promise<SendResult> {
    const metadata = this.metadata;
    const { media, song, moment } = attachment ?? {};
    const songJson = song ? JSON.stringify(song) : null;
    const momentJson = moment ? JSON.stringify(moment) : null;
    if (metadata) {
      const row = this.sql.exec<ChatRow>(
        `SELECT ${columns(metadata)}
         FROM chat_messages WHERE senderId = ? AND clientId = ? AND expiresAt > ?`,
        sender.memberId, clientId, now,
      ).toArray()[0];
      if (row) {
        const duplicate = fromRow(row);
        return duplicate.media?.id === media?.id && (row.song ?? null) === songJson && (row.moment ?? null) === momentJson &&
          duplicate.body === body && duplicate.quote?.sequence === replyTo
          ? { message: duplicate, duplicate: true } : { error: 'CHAT_ID_REUSED' };
      }
      const { total, oldestExpiry, recent, oldestSend } = this.sql.exec<{
        total: number; oldestExpiry: number; recent: number; oldestSend: number;
      }>(
        `SELECT count(*) AS total, min(expiresAt) AS oldestExpiry, count(recent) AS recent, min(recent) AS oldestSend
         FROM (SELECT expiresAt, CASE WHEN senderId = ? AND acceptedAt > ? THEN acceptedAt END AS recent
               FROM chat_messages WHERE expiresAt > ?)`,
        sender.memberId, now - chatRateWindowMs, now,
      ).one();
      if (recent >= chatMemberLimit) return { error: 'CHAT_RATE_LIMIT', retryAt: oldestSend + chatRateWindowMs };
      if (total >= chatRoomLimit) return { error: 'CHAT_BUFFER_FULL', retryAt: oldestExpiry };
    }

    if (validateMoment && !validateMoment()) return { error: 'CHAT_INVALID_MOMENT' };
    let quote: ChatQuote | undefined;
    if (replyTo !== undefined) {
      const source = metadata && this.sql.exec<ChatRow>(
        `SELECT ${columns(metadata)} FROM chat_messages WHERE sequence = ? AND expiresAt > ?`,
        replyTo, now,
      ).toArray()[0];
      if (!source) return { error: 'CHAT_QUOTE_UNAVAILABLE' };
      const original = fromRow(source);
      const excerpt = original.moment ? momentExcerpt(original.moment) : original.song?.title ?? original.body;
      const points = [...excerpt];
      quote = {
        sequence: original.sequence, senderName: original.senderName,
        ...(original.media
          ? { body: 'Photo', photoExpiresAt: original.media.expiresAt }
          : { body: points.length > 120 ? points.slice(0, 120).join('') + '…' : excerpt }),
      };
    }

    const base = {
      sequence: (metadata?.sequence ?? 0) + 1,
      senderId: sender.memberId, senderName: sender.displayName, body, clientId, acceptedAt: now,
      ...(quote && { quote }),
    };
    const message: ChatMessage = moment ? { ...base, kind: 'song_moment', moment }
      : song ? { ...base, kind: 'song', song }
      : media ? { ...base, kind: 'image', media } : base;
    const expiresAt = now + chatRetentionMs;
    const cleanupAt = Math.min(metadata?.cleanupAt ?? Infinity, expiresAt + (media ? 0 : chatCleanupDelayMs));
    const previousAlarm = Math.min(roomDeadline, this.deadline);
    const nextAlarm = Math.min(previousAlarm, cleanupAt);
    // Arm an earlier deadline before committing rows. An interrupted insert can leave a harmless early alarm.
    if (nextAlarm < previousAlarm) await this.storage.setAlarm(nextAlarm);
    this.storage.transactionSync(() => {
      if (!metadata) {
        this.sql.exec(`CREATE TABLE IF NOT EXISTS chat_messages (
          sequence INTEGER PRIMARY KEY, senderId TEXT NOT NULL, senderName TEXT NOT NULL,
          body TEXT NOT NULL, clientId TEXT NOT NULL, acceptedAt INTEGER NOT NULL, expiresAt INTEGER NOT NULL
        )`);
      }
      if (quote && !metadata?.quotes) this.sql.exec('ALTER TABLE chat_messages ADD COLUMN quote TEXT');
      if (media && !metadata?.media) this.sql.exec('ALTER TABLE chat_messages ADD COLUMN media TEXT');
      if (song && !metadata?.songs) this.sql.exec('ALTER TABLE chat_messages ADD COLUMN song TEXT');
      if (moment && !metadata?.moments) this.sql.exec('ALTER TABLE chat_messages ADD COLUMN moment TEXT');
      const next: ChatMetadata = {
        sequence: message.sequence, cleanupAt,
        ...((quote || metadata?.quotes) && { quotes: true }),
        ...((media || metadata?.media) && { media: true }),
        ...((song || metadata?.songs) && { songs: true }),
        ...((moment || metadata?.moments) && { moments: true }),
      };
      const values: (string | number | null)[] = [message.sequence, message.senderId, message.senderName, message.body, message.clientId, now];
      if (next.quotes) values.push(quote ? JSON.stringify(quote) : null);
      if (next.media) values.push(media ? JSON.stringify(media) : null);
      if (next.songs) values.push(songJson);
      if (next.moments) values.push(momentJson);
      values.push(expiresAt);
      this.sql.exec(`INSERT INTO chat_messages (${columns(next)}, expiresAt)
        VALUES (${values.map(() => '?').join(', ')})`, ...values);
      this.storage.kv.put(metadataKey, next);
      onInsert?.(message);
    });
    await this.storage.sync();
    return { message, duplicate: false };
  }
}
