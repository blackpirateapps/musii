import {
  type ChatEvent, type ChatMessage, type ChatQuote, chatCleanupDelayMs, chatMemberLimit, chatRateWindowMs, chatRetentionMs,
  chatRoomLimit, encoder, maxMessageBytes,
} from './protocol';
import type { Member } from './reducer';

const metadataKey = 'chat';
type ChatMetadata = { sequence: number; cleanupAt: number | null; quotes?: true };
type ChatRow = Omit<ChatMessage, 'quote'> & { quote?: string | null };
type SendResult =
  | { message: ChatMessage; duplicate: boolean }
  | { error: 'CHAT_ID_REUSED' | 'CHAT_RATE_LIMIT' | 'CHAT_BUFFER_FULL' | 'CHAT_QUOTE_UNAVAILABLE'; retryAt?: number };

const messageColumns = 'sequence, senderId, senderName, body, clientId, acceptedAt';

function fromRow({ quote, ...message }: ChatRow): ChatMessage {
  return quote ? { ...message, quote: JSON.parse(quote) as ChatQuote } : message;
}

export class RoomChat {
  constructor(private readonly storage: DurableObjectStorage) {}

  private get sql() { return this.storage.sql; }
  private get metadata() { return this.storage.kv.get<ChatMetadata>(metadataKey); }
  get deadline() { return this.metadata?.cleanupAt ?? Infinity; }

  clear() {
    this.sql.exec('DROP TABLE IF EXISTS chat_messages');
    this.storage.kv.delete(metadataKey);
  }

  clean(now: number) {
    const metadata = this.metadata;
    if (!metadata?.cleanupAt || metadata.cleanupAt > now) return;
    this.sql.exec('DELETE FROM chat_messages WHERE expiresAt <= ?', now);
    const { expiry } = this.sql.exec<{ expiry: number | null }>(
      'SELECT min(expiresAt) AS expiry FROM chat_messages',
    ).one();
    this.storage.kv.put(metadataKey, {
      ...metadata, cleanupAt: expiry === null ? null : expiry + chatCleanupDelayMs,
    });
  }

  replay(now: number, after: number | undefined, deliver: (event: ChatEvent) => void) {
    const metadata = this.metadata;
    const highWater = metadata?.sequence ?? 0;
    const cursor = after ?? 0;
    const rows = cursor < highWater ? this.sql.exec<ChatRow>(
      `SELECT ${messageColumns}${metadata?.quotes ? ', quote' : ''}
       FROM chat_messages WHERE sequence > ? AND sequence <= ? AND expiresAt > ? ORDER BY sequence`,
      cursor, highWater, now,
    ) : [];
    let expiredGap = false;
    let previous = cursor;
    let page: ChatMessage[] = [];
    let bytes = encoder.encode(JSON.stringify({ type: 'chat_replay', messages: [] })).length;
    const envelopeBytes = bytes;
    for (const row of rows) {
      const message = fromRow(row);
      if (after !== undefined && row.sequence !== previous + 1) expiredGap = true;
      previous = row.sequence;
      const cost = encoder.encode(JSON.stringify(message)).length + 1;
      if (bytes + cost > maxMessageBytes) {
        deliver({ type: 'chat_replay', messages: page });
        page = [];
        bytes = envelopeBytes;
      }
      page.push(message);
      bytes += cost;
    }
    if (page.length) deliver({ type: 'chat_replay', messages: page });
    deliver({ type: 'chat_replay', complete: true, highWater, expiredGap: expiredGap || (after !== undefined && previous < highWater) });
  }

  async accept(sender: Member, clientId: string, body: string, now: number, roomDeadline: number,
               replyTo?: number): Promise<SendResult> {
    const metadata = this.metadata;
    if (metadata) {
      const row = this.sql.exec<ChatRow>(
        `SELECT ${messageColumns}${metadata.quotes ? ', quote' : ''}
         FROM chat_messages WHERE senderId = ? AND clientId = ? AND expiresAt > ?`,
        sender.memberId, clientId, now,
      ).toArray()[0];
      if (row) {
        const duplicate = fromRow(row);
        return duplicate.body === body && duplicate.quote?.sequence === replyTo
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

    let quote: ChatQuote | undefined;
    if (replyTo !== undefined) {
      const source = metadata && this.sql.exec<ChatQuote>(
        'SELECT sequence, senderName, body FROM chat_messages WHERE sequence = ? AND expiresAt > ?',
        replyTo, now,
      ).toArray()[0];
      if (!source) return { error: 'CHAT_QUOTE_UNAVAILABLE' };
      const points = [...source.body];
      quote = { ...source, body: points.length > 120 ? points.slice(0, 120).join('') + '…' : source.body };
    }

    const message: ChatMessage = {
      sequence: (metadata?.sequence ?? 0) + 1,
      senderId: sender.memberId, senderName: sender.displayName, body, clientId, acceptedAt: now,
      ...(quote && { quote }),
    };
    const expiresAt = now + chatRetentionMs;
    const cleanupAt = Math.min(metadata?.cleanupAt ?? Infinity, expiresAt + chatCleanupDelayMs);
    const nextAlarm = Math.min(roomDeadline, cleanupAt);
    const previousAlarm = Math.min(roomDeadline, metadata?.cleanupAt ?? Infinity);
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
      const values = [message.sequence, message.senderId, message.senderName, message.body, message.clientId, now, expiresAt];
      if (quote) {
        this.sql.exec(`INSERT INTO chat_messages (${messageColumns}, expiresAt, quote) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
          ...values, JSON.stringify(quote));
      } else {
        this.sql.exec(`INSERT INTO chat_messages (${messageColumns}, expiresAt) VALUES (?, ?, ?, ?, ?, ?, ?)`, ...values);
      }
      this.storage.kv.put(metadataKey, { sequence: message.sequence, cleanupAt, ...((quote || metadata?.quotes) && { quotes: true }) });
    });
    await this.storage.sync();
    return { message, duplicate: false };
  }
}
