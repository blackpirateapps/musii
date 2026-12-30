import { type ChatImage, type ImageMime, jamImageBytes, id, RequestError } from './protocol';
import type { State } from './reducer';
import { isTerminal } from './reducer';

export interface MediaBindings {
  JAM_MEDIA_BUCKET?: R2Bucket;
  JAM_CHAT_IMAGES?: string;
  JAM_MEDIA_PER_MINUTE?: string;
  JAM_MEDIA_ROOM_LIMIT?: string;
  JAM_MEDIA_ROOM_BYTES?: string;
  JAM_MEDIA_MEMBER_PENDING?: string;
}

export function imagesEnabled(env: MediaBindings) {
  return !!env.JAM_MEDIA_BUCKET && env.JAM_CHAT_IMAGES === 'enabled';
}

export const reservationMs = 5 * 60_000;
const minute = 60_000;
const batchSize = 8;
const retryDelay = 5_000;
const writeLeaseMs = minute;

type MediaRow = {
  id: string; epoch: string; member: string; client: string; created: number; deadline: number;
  status: 'reserved' | 'uploaded' | 'accepted' | 'cleanup' | 'deleted';
  bytes: number; mime: ImageMime; width: number; height: number; size: number;
  attempts: number; holdUntil: number; result: string | null;
};

export function mediaKey(row: Pick<MediaRow, 'epoch' | 'id'>) { return `jam-media/${row.epoch}/${row.id}`; }

function limit(value: string | undefined, fallback: number, max: number) {
  const number = Number(value);
  return Number.isSafeInteger(number) && number > 0 ? Math.min(number, max) : fallback;
}

export class RoomMedia {
  readonly writing = new Set<string>();
  readonly reading = new Map<string, number>();

  constructor(private readonly storage: DurableObjectStorage, private readonly env: MediaBindings) {}

  private get sql() { return this.storage.sql; }
  private get initialized() { return this.storage.kv.get<boolean>('roomMedia') === true; }

  private init() {
    if (this.initialized) return;
    this.storage.transactionSync(() => {
      this.sql.exec(`CREATE TABLE IF NOT EXISTS jam_media (
        id TEXT PRIMARY KEY, epoch TEXT NOT NULL, member TEXT NOT NULL, client TEXT NOT NULL,
        created INTEGER NOT NULL, deadline INTEGER NOT NULL, status TEXT NOT NULL,
        bytes INTEGER NOT NULL, mime TEXT NOT NULL DEFAULT '', width INTEGER NOT NULL DEFAULT 0,
        height INTEGER NOT NULL DEFAULT 0, size INTEGER NOT NULL DEFAULT 0,
        attempts INTEGER NOT NULL DEFAULT 0, holdUntil INTEGER NOT NULL DEFAULT 0, result TEXT
      )`);
      this.sql.exec('CREATE INDEX IF NOT EXISTS jam_media_client ON jam_media(epoch, member, client)');
      this.sql.exec('CREATE INDEX IF NOT EXISTS jam_media_deadline ON jam_media(status, deadline)');
      this.sql.exec(`CREATE TABLE IF NOT EXISTS jam_media_rate (
        member TEXT NOT NULL, created INTEGER NOT NULL
      )`);
      this.storage.kv.put('roomMedia', true);
    });
  }

  get deadline() {
    if (!this.initialized) return Infinity;
    return this.sql.exec<{ next: number | null }>(
      "SELECT min(max(deadline, holdUntil)) AS next FROM jam_media WHERE status != 'deleted'",
    ).one().next ?? Infinity;
  }

  prepareRoom(state: State, now: number) {
    if (!this.initialized) return;
    if (isTerminal(state)) {
      this.sql.exec("UPDATE jam_media SET status = 'cleanup', deadline = ?, result = NULL WHERE status IN ('reserved', 'uploaded', 'accepted')", now);
      this.sql.exec("DELETE FROM jam_media WHERE status = 'deleted'");
      this.sql.exec('UPDATE jam_media SET result = NULL WHERE result IS NOT NULL');
      this.sql.exec('DELETE FROM jam_media_rate');
      this.sql.exec('DROP TABLE IF EXISTS jam_media_cancelled');
    } else {
      this.sql.exec(`UPDATE jam_media SET status = 'cleanup', deadline = ?
        WHERE status IN ('reserved', 'uploaded') AND (epoch != ? OR member NOT IN (${state.members.map(() => '?').join(',')}))`,
      now, state.clockEpoch, ...state.members.map(({ memberId }) => memberId));
    }
  }

  private cleanCancellations(now: number) {
    this.sql.exec(`CREATE TABLE IF NOT EXISTS jam_media_cancelled (
      epoch TEXT NOT NULL, member TEXT NOT NULL, client TEXT NOT NULL, until INTEGER NOT NULL,
      PRIMARY KEY (epoch, member, client)
    )`);
    this.sql.exec('DELETE FROM jam_media_cancelled WHERE until <= ?', now);
  }

  cancelClient(epoch: string, member: string, client: string, now: number) {
    this.init();
    this.cleanCancellations(now);
    if (this.sql.exec(`SELECT 1 FROM jam_media WHERE epoch = ? AND member = ? AND client = ? AND status = 'accepted'`,
      epoch, member, client).toArray().length) throw new RequestError('MEDIA_ALREADY_SENT', 409);
    this.storage.transactionSync(() => {
      // Store a tombstone only when a real reservation exists. A client
      // aborting before it learns the ID otherwise waits out the HTTP race.
      this.sql.exec(`INSERT OR IGNORE INTO jam_media_cancelled
        SELECT epoch, member, client, ? FROM jam_media
        WHERE epoch = ? AND member = ? AND client = ? AND status IN ('reserved', 'uploaded')`,
        now + reservationMs, epoch, member, client);
      this.sql.exec(`UPDATE jam_media SET status = 'cleanup', deadline = ? WHERE epoch = ? AND member = ? AND client = ?
        AND status IN ('reserved', 'uploaded')`, now, epoch, member, client);
    });
  }

  reserve(epoch: string, member: string, client: string, bytes: number, now: number) {
    this.init();
    this.cleanCancellations(now);
    if (this.sql.exec('SELECT 1 FROM jam_media_cancelled WHERE epoch = ? AND member = ? AND client = ?',
      epoch, member, client).toArray().length) throw new RequestError('MEDIA_CANCELLED', 409);
    const previous = this.sql.exec<MediaRow>(`SELECT * FROM jam_media
      WHERE epoch = ? AND member = ? AND client = ? AND
        (result IS NOT NULL OR status IN ('reserved', 'uploaded', 'accepted') AND deadline > ?)
      ORDER BY created DESC LIMIT 1`, epoch, member, client, now).toArray()[0];
    if (previous) {
      if (previous.bytes !== bytes && previous.result === null) throw new RequestError('MEDIA_ID_REUSED', 409);
      if (previous.result !== null) {
        if (previous.status !== 'accepted' || previous.deadline <= now) throw new RequestError('MEDIA_EXPIRED', 410);
        return { id: previous.id, state: 'accepted', sequence: Number(previous.result) };
      }
      return { id: previous.id, state: previous.status };
    }
    this.sql.exec('DELETE FROM jam_media_rate WHERE created <= ?', now - minute);
    const recent = this.sql.exec<{ total: number }>('SELECT count(*) AS total FROM jam_media_rate WHERE member = ?', member).one().total;
    if (recent >= limit(this.env.JAM_MEDIA_PER_MINUTE, 5, 50)) throw new RequestError('MEDIA_RATE_LIMIT', 429);
    const quota = this.sql.exec<{ total: number; bytes: number; pending: number }>(`SELECT count(*) AS total,
      coalesce(sum(bytes), 0) AS bytes,
      count(CASE WHEN member = ? AND status != 'accepted' THEN 1 END) AS pending
      FROM jam_media WHERE epoch = ? AND deadline > ? AND status IN ('reserved', 'uploaded', 'accepted')`, member, epoch, now).one();
    if (quota.pending >= limit(this.env.JAM_MEDIA_MEMBER_PENDING, 2, 10)) throw new RequestError('MEDIA_CONCURRENT_LIMIT', 429);
    if (quota.total >= limit(this.env.JAM_MEDIA_ROOM_LIMIT, 20, 100) ||
      quota.bytes + bytes > limit(this.env.JAM_MEDIA_ROOM_BYTES, 40_000_000, 200_000_000)) {
      throw new RequestError('MEDIA_ROOM_LIMIT', 429);
    }
    const mediaId = id();
    this.storage.transactionSync(() => {
      this.sql.exec(`INSERT INTO jam_media (id, epoch, member, client, created, deadline, status, bytes)
        VALUES (?, ?, ?, ?, ?, ?, 'reserved', ?)`, mediaId, epoch, member, client, now, now + reservationMs, bytes);
      this.sql.exec('INSERT INTO jam_media_rate VALUES (?, ?)', member, now);
    });
    return { id: mediaId, state: 'reserved' };
  }

  get(epoch: string, mediaId: string) {
    return this.initialized ? this.sql.exec<MediaRow>(
      'SELECT * FROM jam_media WHERE epoch = ? AND id = ?', epoch, mediaId,
    ).toArray()[0] : undefined;
  }

  own(epoch: string, mediaId: string, member: string, now: number) {
    const row = this.get(epoch, mediaId);
    if (!row || row.member !== member) throw new RequestError('MEDIA_NOT_FOUND', 404);
    if (row.deadline <= now || row.status === 'cleanup' || row.status === 'deleted') throw new RequestError('MEDIA_EXPIRED', 410);
    return row;
  }

  startWrite(row: MediaRow, now: number) {
    if (row.holdUntil > now) throw new RequestError('MEDIA_BUSY', 409);
    this.sql.exec('UPDATE jam_media SET holdUntil = ? WHERE id = ?', now + writeLeaseMs, row.id);
  }

  finishWrite(mediaId: string, validated?: { width: number; height: number; mime: ImageMime; bytes: Uint8Array }) {
    if (validated) {
      this.sql.exec(`UPDATE jam_media SET holdUntil = 0, status = 'uploaded', width = ?, height = ?, mime = ?, size = ?
        WHERE id = ? AND status = 'reserved'`, validated.width, validated.height, validated.mime, validated.bytes.length, mediaId);
    } else {
      this.sql.exec('UPDATE jam_media SET holdUntil = 0 WHERE id = ?', mediaId);
    }
  }

  accept(image: ChatImage, sequence: number) {
    this.sql.exec(`UPDATE jam_media SET status = 'accepted', deadline = ?, result = ? WHERE id = ?`,
      image.expiresAt, String(sequence), image.id);
  }

  cancel(row: MediaRow, now: number) {
    if (row.status === 'accepted') throw new RequestError('MEDIA_ALREADY_SENT', 409);
    this.cancelClient(row.epoch, row.member, row.client, now);
  }

  claimCleanup(now: number) {
    if (!this.initialized || this.deadline > now) return [];
    const rows = this.sql.exec<MediaRow>(`SELECT * FROM jam_media WHERE status != 'deleted' AND deadline <= ? AND holdUntil <= ?
      ORDER BY deadline LIMIT ?`, now, now, batchSize).toArray();
    this.storage.transactionSync(() => {
      for (const row of rows) {
        if (this.writing.has(row.id)) {
          this.sql.exec('UPDATE jam_media SET holdUntil = ? WHERE id = ?', now + writeLeaseMs, row.id);
          continue;
        }
        const delay = Math.min(60 * minute, retryDelay * 2 ** Math.min(10, row.attempts));
        this.sql.exec(`UPDATE jam_media SET status = 'cleanup', deadline = ?, attempts = attempts + 1
          WHERE id = ?`, now + delay, row.id);
      }
    });
    return rows.filter((row) => !this.writing.has(row.id));
  }

  deleted(rows: MediaRow[]) {
    this.storage.transactionSync(() => {
      for (const { id } of rows) {
        this.sql.exec("DELETE FROM jam_media WHERE id = ? AND status = 'cleanup' AND result IS NULL", id);
        // A compact tombstone prevents retries from publishing a second photo.
        this.sql.exec(`UPDATE jam_media SET status = 'deleted', bytes = 0, size = 0, mime = '', width = 0, height = 0
          WHERE id = ? AND status = 'cleanup'`, id);
      }
    });
  }
}

export function reservationBytes(value: unknown) {
  if (typeof value !== 'number' || !Number.isSafeInteger(value) || value < 1) throw new RequestError('INVALID_REQUEST');
  if (value > jamImageBytes) throw new RequestError('MEDIA_TOO_LARGE', 413);
  return value;
}
