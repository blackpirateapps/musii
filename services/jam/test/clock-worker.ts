import worker, { JamRoom as ProductionRoom } from '../src/worker';

export { ProfileCompute } from '../src/worker';
export default worker;

// This entry point is only bundled by the tests. Controls are called through
// Miniflare's internal namespace stub, never through the public Worker.
export class JamRoom extends ProductionRoom {
  private clock?: number;
  private failedMediaDeletes = 0;

  protected override async deleteMedia(keys: string[]) {
    if (this.failedMediaDeletes > 0) {
      this.failedMediaDeletes--;
      throw new Error('Test R2 deletion failure');
    }
    await super.deleteMedia(keys);
  }

  protected override now() { return this.clock ?? super.now(); }

  override async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);
    if (url.pathname !== '/test-clock') return super.fetch(request);
    this.clock = Number(url.searchParams.get('now'));
    if (url.searchParams.has('failDelete')) this.failedMediaDeletes++;
    if (url.searchParams.has('alarm')) await this.alarm();
    const metadata = this.ctx.storage.kv.get('chat');
    const exists = this.ctx.storage.sql.exec(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'chat_messages'",
    ).toArray().length > 0;
    const rows = exists ? this.ctx.storage.sql.exec('SELECT count(*) AS total FROM chat_messages').one().total : null;
    const activityRows = this.ctx.storage.kv.get('chatActivity')
      ? this.ctx.storage.sql.exec('SELECT count(*) AS total FROM chat_activity').one().total : null;
    return Response.json({ alarm: await this.ctx.storage.getAlarm(), metadata, rows, activityRows, songReactions: this.ctx.storage.kv.get('songReactions') });
  }
}
