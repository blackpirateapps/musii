import { type Anchor, playbackDriftMs, project } from '../src/protocol';

function positionSync(anchor: Anchor | undefined) {
  return anchor?.positionSyncId ?? anchor?.transitionId;
}

export interface LocalPlayer {
  state: string;
  position(): number | null;
  duration(): number | null;
  follow(anchor: Anchor, serverNow: () => number, force?: boolean): void;
  stop(): void;
}

export class SimulatedPlayer implements LocalPlayer {
  state = 'Idle';
  private measured = 0;
  private started = 0;
  private length = 0;
  private blockedUntil = 0;
  private applied?: Anchor;
  private target?: Anchor;
  private timer?: ReturnType<typeof setTimeout>;

  constructor(private readonly now = () => performance.now(), public loadDelay = 0) {}

  position() {
    return Math.min(this.length, this.measured + (this.state === 'Playing' ? this.now() - this.started : 0));
  }

  duration() { return this.length || null; }

  buffer(ms: number) {
    this.measured = this.position();
    this.blockedUntil = this.now() + ms;
    this.state = 'Buffering';
  }

  follow(anchor: Anchor, serverNow: () => number, force = false) {
    const changed = this.target?.entryId !== anchor.entryId;
    this.target = anchor;
    if (changed && this.loadDelay) this.buffer(this.loadDelay);
    clearTimeout(this.timer);
    const remaining = this.blockedUntil - this.now();
    if (remaining > 0) {
      this.timer = setTimeout(() => this.follow(anchor, serverNow, force), remaining);
      return;
    }
    if (anchor.transitionId === this.applied?.transitionId && !force && this.state !== 'Buffering') return;
    const projected = project(anchor, serverNow());
    const measured = this.position();
    this.measured = force || positionSync(anchor) !== positionSync(this.applied) ||
      Math.abs(projected - measured) >= playbackDriftMs ? projected : measured;
    this.applied = anchor;
    this.length = anchor.durationMs;
    this.started = this.now();
    this.state = anchor.playing && projected < anchor.durationMs ? 'Playing' : 'Paused';
  }

  stop() {
    clearTimeout(this.timer);
    this.target = undefined;
    this.applied = undefined;
    this.state = 'Idle';
    this.measured = this.length = this.blockedUntil = 0;
  }
}

export interface YouTubePlayer {
  cueVideoById(options: { videoId: string; startSeconds: number }): void;
  loadVideoById(options: { videoId: string; startSeconds: number }): void;
  playVideo(): void;
  pauseVideo(): void;
  seekTo(seconds: number, allowSeekAhead: boolean): void;
  getCurrentTime(): number;
  getDuration(): number;
  getPlayerState(): number;
}

export class IFramePlayer implements LocalPlayer {
  state = 'Loading YouTube player';
  private player?: YouTubePlayer;
  private anchor?: Anchor;
  private readTime?: () => number;
  private entry?: string;
  private applied?: Anchor;
  private stopped = false;
  private blocked = false;
  private failed = false;

  ready(player: YouTubePlayer) {
    this.player = player;
    this.state = 'Ready';
    if (this.anchor && this.readTime) this.follow(this.anchor, this.readTime, true);
  }

  change(state: number) {
    if (this.stopped || this.failed || this.blocked) return;
    this.state = ({ '-1': 'Loading', 0: 'Ended', 1: 'Playing', 2: 'Paused', 3: 'Buffering', 5: 'Cued' })[state] ?? 'Ready';
  }

  autoplayBlocked() {
    this.blocked = true;
    this.state = 'Playback blocked. Select Enable playback.';
  }

  error(code: number) {
    this.failed = true;
    this.state = 'Local video unavailable (YouTube ' + code + ')';
  }

  scriptFailed() {
    this.state = 'Could not load the YouTube player. Switch to Simulated player and back to retry.';
  }

  enable() {
    this.blocked = false;
    if (this.anchor && this.readTime) this.follow(this.anchor, this.readTime, true);
  }

  position() { return this.entry && !this.failed ? Math.round((this.player?.getCurrentTime() ?? 0) * 1000) : null; }

  duration() { return this.entry && !this.failed ? (this.player?.getDuration() || 0) * 1000 || null : null; }

  follow(anchor: Anchor, serverNow: () => number, force = false) {
    this.anchor = anchor;
    this.readTime = serverNow;
    const player = this.player;
    if (!player) return;
    this.stopped = false;
    const changed = this.entry !== anchor.entryId;
    if (changed) this.failed = false;
    const seconds = project(anchor, serverNow()) / 1000;
    if (changed) {
      this.entry = anchor.entryId;
      this.applied = anchor;
      const selection = { videoId: anchor.videoId, startSeconds: seconds };
      if (anchor.playing && !this.blocked) player.loadVideoById(selection);
      else player.cueVideoById(selection);
    } else if (this.applied?.transitionId !== anchor.transitionId || force) {
      const previous = this.applied;
      this.applied = anchor;
      if (!this.failed && !this.blocked) {
        if (force || positionSync(anchor) !== positionSync(previous) ||
            Math.abs(seconds * 1000 - player.getCurrentTime() * 1000) >= playbackDriftMs) {
          player.seekTo(seconds, true);
        }
        if (anchor.playing && seconds * 1000 < anchor.durationMs) {
          if (force || anchor.replay || !previous?.playing || this.state === 'Ended') player.playVideo();
        } else if (force || previous?.playing) player.pauseVideo();
      }
    }
  }

  stop() {
    this.stopped = true;
    this.player?.pauseVideo();
    this.entry = this.applied = undefined;
    this.anchor = undefined;
    this.blocked = this.failed = false;
    this.state = this.player ? 'Idle' : 'Loading YouTube player';
  }
}

type IFrameApi = {
  Player: new (target: string, options: {
    height: string; width: string;
    playerVars: { origin: string; playsinline: number };
    events: {
      onReady: (e: { target: YouTubePlayer }) => void;
      onStateChange: (e: { data: number }) => void;
      onError: (e: { data: number }) => void;
      onAutoplayBlocked: () => void;
    };
  }) => YouTubePlayer;
};

export function attachYouTube(adapter: IFramePlayer, onScriptFailure: () => void) {
  const page = window as Window & { YT?: IFrameApi; onYouTubeIframeAPIReady?: () => void };
  let script: HTMLScriptElement | undefined;
  const attach = () => {
    if (!page.YT?.Player) return;
    delete page.onYouTubeIframeAPIReady;
    if (script) script.onerror = null;
    new page.YT.Player('youtube-player', {
      height: '100%', width: '100%',
      playerVars: { origin: location.origin, playsinline: 1 },
      events: {
        onReady: (e) => adapter.ready(e.target),
        onStateChange: (e) => adapter.change(e.data),
        onError: (e) => adapter.error(e.data),
        onAutoplayBlocked: () => adapter.autoplayBlocked(),
      },
    });
  };
  if (page.YT?.Player) attach();
  else {
    page.onYouTubeIframeAPIReady = attach;
    const loader = document.createElement('script');
    script = loader;
    loader.src = 'https://www.youtube.com/iframe_api';
    loader.onerror = () => {
      loader.remove();
      delete page.onYouTubeIframeAPIReady;
      adapter.scriptFailed();
      onScriptFailure();
    };
    document.head.append(loader);
  }
}
