import { opaque, roomPattern, type PublicProfile, type Session } from '../src/protocol';

type Profile = PublicProfile & { hasPassword: boolean };
type Membership = Pick<Session, 'roomId' | 'memberId' | 'credential'>;
const seenKey = 'musii.profile.returning';
const pendingKey = 'musii.profile.pendingRoom';
const recoveryMs = 2 * 86_400_000;
type PendingRoom = { room: Membership; startedAt: number };

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  return document.getElementById(id) as T;
}

class ProfileError extends Error {}

function accountLock<T>(operation: () => Promise<T>) {
  return navigator.locks ? navigator.locks.request('musii-profile-account', operation) : operation();
}

async function api<T>(path: string, data?: object): Promise<T> {
  const response = await fetch('/api/v1/profiles/' + path, {
    method: data ? 'POST' : 'GET',
    headers: { 'X-Musii-Profile': '1', ...(data ? { 'Content-Type': 'application/json' } : {}) },
    body: data ? JSON.stringify(data) : undefined,
    signal: AbortSignal.timeout(15_000),
    redirect: 'error',
  });
  const answer = await response.json();
  if (!response.ok) throw new ProfileError(answer.code);
  return answer as T;
}

export class WebProfiles {
  supported?: boolean;
  profile?: Profile;
  private returning = false;
  private loading = true;
  private active?: Membership;
  private pending?: PendingRoom;
  private syncing?: Promise<void>;
  private restoring?: Promise<void>;
  private restoredAt = 0;
  private retry?: ReturnType<typeof setTimeout>;
  private backoff = 2000;
  private generation = 0;
  private busy = false;
  private error = '';
  private readonly dialog = element<HTMLDialogElement>('profile-dialog');
  private readonly name = element<HTMLInputElement>('name');
  private readonly input = element<HTMLInputElement>('profile-username');
  private readonly password = element<HTMLInputElement>('profile-password');

  constructor(private readonly changed: () => void, private readonly leave: () => Promise<boolean>,
              private readonly roomNotice: () => string) {
    try { this.returning = localStorage.getItem(seenKey) === 'yes'; } catch { /* storage unavailable */ }
    try {
      const saved = JSON.parse(sessionStorage.getItem(pendingKey) ?? 'null') as PendingRoom | null;
      if (saved && roomPattern.test(saved.room.roomId) && opaque.test(saved.room.credential) &&
          Number.isSafeInteger(saved.startedAt)) this.pending = saved;
    } catch { /* The current room can still establish a fresh account. */ }
    element('profile-open').onclick = () => this.open();
    element('profile-sign-in').onclick = () => this.open();
    element('profile-close').onclick = () => this.dialog.close();
    element('profile-show-password').onclick = () => {
      const reveal = this.password.type === 'password';
      this.password.type = reveal ? 'text' : 'password';
      element('profile-show-password').textContent = reveal ? 'Hide password' : 'Show password';
    };
    this.dialog.addEventListener('close', () => {
      this.password.value = '';
      this.password.type = 'password';
      element('profile-show-password').textContent = 'Show password';
    });
    element('profile-new').onclick = () => {
      if (confirm('Your next Jam will create a separate Musii account. Continue?')) {
        this.returning = false;
        this.error = '';
        this.render();
      }
    };
    element<HTMLFormElement>('profile-form').onsubmit = (event) => {
      event.preventDefault();
      void this.signIn();
    };
    element('profile-sign-out').onclick = () => void this.signOut();
    element('profile-retry').onclick = () => {
      void this.restore(true).then(() => this.sync());
    };
  }

  get blocked() { return this.loading || (this.supported !== false && this.returning && !this.profile); }

  get admissionHeaders(): Record<string, string> {
    return this.supported && this.profile ? { 'X-Musii-Profile': '1' } : {};
  }

  restore(force = false) {
    if (!force && this.restoredAt && Date.now() - this.restoredAt < 120_000) return Promise.resolve();
    return this.restoring ??= this.load().finally(() => {
      this.loading = false;
      this.restoring = undefined;
      this.render();
    });
  }

  private async load() {
    const generation = this.generation;
    try {
      const capabilities = await api<{ musiiProfiles: boolean }>('capabilities');
      if (generation !== this.generation) return;
      this.supported = capabilities.musiiProfiles;
      this.restoredAt = Date.now();
      if (!this.supported) return;
      const { profile } = await accountLock(() => api<{ profile: Profile }>('renew', {}));
      if (generation === this.generation) this.accept(profile);
    } catch (error) {
      if (generation !== this.generation) return;
      if (error instanceof ProfileError && error.message === 'NOT_FOUND') this.supported = false;
      else if (error instanceof ProfileError && error.message === 'SIGN_IN_REQUIRED') {
        if (this.profile) this.markReturning();
        this.profile = undefined;
      } else if (this.supported !== false) {
        this.error = 'Could not reach Musii Profile. Try again.';
      }
    }
  }

  attach(room: Membership) {
    this.active = room;
    this.sync();
  }

  detach() {
    this.active = undefined;
    if (!this.pending) clearTimeout(this.retry);
  }

  private rememberPending(room?: Membership) {
    this.pending = room ? { room, startedAt: this.pending?.startedAt ?? Date.now() } : undefined;
    try {
      if (this.pending) sessionStorage.setItem(pendingKey, JSON.stringify(this.pending));
      else sessionStorage.removeItem(pendingKey);
    } catch { /* The proof remains available in memory. */ }
  }

  private async synchronize() {
    await this.restore();
    if (!this.supported || this.busy || this.blocked) return;
    if (!this.active && !this.pending) return;
    const generation = this.generation;
    try {
      if (!this.profile) {
        // Same-origin tabs share the cookies. Serialize preparation and
        // provisioning so simultaneous room admissions reuse that account.
        const provision = async () => {
          const existing = await api<{ profile: Profile }>('renew', {}).catch((error: unknown) => {
            if (error instanceof ProfileError && error.message === 'SIGN_IN_REQUIRED') return undefined;
            throw error;
          });
          if (existing) return existing.profile;
          const room = this.pending?.room ?? this.active;
          if (!room || generation !== this.generation) return undefined;
          await api('prepare', {});
          this.rememberPending(room);
          try {
            return (await api<{ profile: Profile }>('provision', room)).profile;
          } catch (error) {
            if (this.active && this.active.roomId !== room.roomId && error instanceof ProfileError &&
                ['INVALID_CREDENTIAL', 'ROOM_ENDED'].includes(error.message) &&
                Date.now() - this.pending!.startedAt < recoveryMs) {
              this.rememberPending(this.active);
              return (await api<{ profile: Profile }>('provision', this.active)).profile;
            }
            throw error;
          }
        };
        const profile = await accountLock(provision);
        if (generation !== this.generation || !profile) return;
        this.accept(profile);
        this.rememberPending();
      }
      if (this.active) await api('link', this.active);
      if (this.profile && this.pending) this.rememberPending();
      this.backoff = 2000;
      this.error = '';
    } catch (error) {
      if (generation !== this.generation) return;
      const code = error instanceof ProfileError ? error.message : '';
      if (code === 'SIGN_IN_REQUIRED') {
        await this.restore(true);
      } else if (['INVALID_CREDENTIAL', 'ROOM_ENDED', 'PROVISION_EXPIRED', 'INVALID_NAME', 'MEMBERSHIP_ALREADY_CLAIMED'].includes(code)) {
        this.error = this.pending ? 'Profile setup needs a valid Jam membership and display name.' : 'Could not link this profile to the Jam.';
        if (code === 'PROVISION_EXPIRED' || (this.pending && Date.now() - this.pending.startedAt >= recoveryMs)) {
          this.markReturning();
          this.rememberPending();
        }
      } else {
        this.error = this.profile ? 'Could not link your profile. Jam can continue.' : 'Account setup is pending. Jam can continue.';
        clearTimeout(this.retry);
        this.retry = setTimeout(() => this.sync(), this.backoff);
        this.backoff = Math.min(120_000, this.backoff * 2);
      }
    } finally {
      this.render();
    }
  }

  sync() {
    if (!this.syncing) {
      const target = this.active;
      this.syncing = this.synchronize().finally(() => {
        this.syncing = undefined;
        if (this.active && this.active !== target) this.sync();
      });
    }
  }

  private markReturning() {
    this.returning = true;
    try { localStorage.setItem(seenKey, 'yes'); } catch { /* storage unavailable */ }
  }

  private accept(profile: Profile) {
    if (this.profile?.userId === profile.userId && this.profile.profileRevision > profile.profileRevision) return;
    this.profile = profile;
    this.error = '';
    this.markReturning();
  }

  private open() {
    if (!this.dialog.open) this.dialog.showModal();
    this.render();
    void this.restore(true);
  }

  private async signIn() {
    if (this.busy || (this.active && !confirm(this.roomNotice()))) return;
    this.busy = true;
    this.error = '';
    this.generation++;
    this.render();
    try {
      if (this.active && !await this.leave()) {
        this.error = 'Could not leave your current Jam. Try again.';
        return;
      }
      const { profile } = await accountLock(() => api<{ profile: Profile }>('sign-in', {
        username: this.input.value,
        password: this.password.value,
      }));
      this.accept(profile);
      this.rememberPending();
      clearTimeout(this.retry);
      this.password.value = '';
      this.dialog.close();
    } catch (error) {
      this.error = error instanceof ProfileError && error.message === 'INVALID_CREDENTIALS'
        ? 'The username or password is incorrect.' : 'Could not sign in. Try again.';
    } finally {
      this.busy = false;
      this.render();
    }
  }

  private async signOut() {
    if (this.busy || !this.profile) return;
    const warning = this.profile.hasPassword ? 'You can sign in again with your username and password.'
      : "You haven't set a password. If you sign out, you may permanently lose access to this Musii account. Set a password in the Android app to keep access.";
    if (!confirm([warning, this.roomNotice()].filter(Boolean).join('\n\n'))) return;
    this.busy = true;
    this.error = '';
    this.generation++;
    this.render();
    try {
      if (this.active && !await this.leave()) {
        this.error = 'Could not leave your current Jam. Try again.';
        return;
      }
      await accountLock(() => api('sign-out', {}));
      this.profile = undefined;
      this.rememberPending();
      clearTimeout(this.retry);
      this.markReturning();
    } catch {
      this.error = 'Musii could not confirm sign-out. Try again.';
    } finally {
      this.busy = false;
      this.render();
    }
  }

  render() {
    const supported = this.supported === true;
    const profile = supported ? this.profile : undefined;
    const requiresSignIn = supported && this.returning && !profile;
    element('profile-open').hidden = !supported;
    element('profile-open').textContent = profile ? 'Musii Profile · @' + profile.username : 'Musii Profile';
    element('profile-form').hidden = !!profile;
    element('profile-sign-out').hidden = !profile;
    element<HTMLButtonElement>('profile-submit').disabled = this.busy;
    element<HTMLButtonElement>('profile-sign-out').disabled = this.busy;
    element('profile-summary').textContent = profile ? profile.displayName + ' · @' + profile.username
      : 'Sign in with your Musii username and password. Passwords can be set from a device already signed in. Musii has no password reset.';
    element('profile-status').textContent = this.error;
    element('profile-retry').hidden = !this.error || this.busy;
    element('profile-sign-in').hidden = !requiresSignIn;
    element('profile-new').hidden = !requiresSignIn;
    element('lobby-profile').hidden = !profile;
    element('lobby-profile').textContent = profile ? 'Using your Musii profile · ' + profile.displayName : '';
    this.name.closest('label')!.hidden = !!profile || requiresSignIn || (this.loading && this.returning);
    this.name.disabled = !!profile || requiresSignIn;
    this.changed();
  }
}
