import type { Pong } from '../src/protocol';

export class RoomClock {
  private readonly sent = new Map<string, number>();
  private samples: { offset: number; rtt: number }[] = [];
  private epoch?: string;
  offset?: number;
  rtt?: number;

  reset(epoch?: string) {
    this.epoch = epoch;
    this.offset = undefined;
    this.rtt = undefined;
    this.begin();
  }

  begin() {
    this.sent.clear();
    this.samples = [];
  }

  probe(id: string, now: number) { this.sent.set(id, now); }

  accept(pong: Pong, now: number) {
    const sent = this.sent.get(pong.probeId);
    this.sent.delete(pong.probeId);
    if (sent === undefined) return;
    if (pong.clockEpoch !== this.epoch) this.reset(pong.clockEpoch);
    const rtt = now - sent - (pong.serverSentAtMs - pong.serverReceivedAtMs);
    const offset = (pong.serverReceivedAtMs - sent + pong.serverSentAtMs - now) / 2;
    if (!Number.isFinite(offset) || !Number.isFinite(rtt) || rtt < 0 || now - sent > 5000) return;
    if (this.offset !== undefined && Math.abs(this.offset - offset) > 1500) {
      this.samples = [];
      this.offset = undefined;
      this.rtt = undefined;
    }
    this.samples.push({ offset, rtt });
    if (this.samples.length < 3) return;
    const best = [...this.samples].sort((a, b) => a.rtt - b.rtt).slice(0, 3);
    this.offset = best.map((sample) => sample.offset).sort((a, b) => a - b)[1];
    this.rtt = best[1].rtt;
  }

  serverTime(now: number) { return this.offset === undefined ? undefined : now + this.offset; }
}
