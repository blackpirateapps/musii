import type { ProfileRoster, MemberView, Session } from '../src/protocol';

type Access = Pick<Session, 'roomId' | 'credential'>;
type ImageRequest = { result: Promise<string | undefined>; url?: string };

export class RoomAvatars {
  private version = -1;
  private members = new Map<string, ProfileRoster['members'][number]>();
  private cache = new Map<string, ImageRequest>();

  clear() {
    this.version = -1;
    this.members.clear();
    for (const image of this.cache.values()) if (image.url) URL.revokeObjectURL(image.url);
    this.cache.clear();
  }

  accept(roster: ProfileRoster) {
    if (roster.version <= this.version) return false;
    this.version = roster.version;
    this.members = new Map(roster.members.map((member) => [member.memberId, member]));
    const active = new Set(roster.members.flatMap(({ profile }) =>
      profile?.hasAvatar ? [profile.userId + '/' + profile.avatarRevision] : [],
    ));
    for (const [key, request] of this.cache) {
      if (active.has(key)) continue;
      if (request.url) URL.revokeObjectURL(request.url);
      this.cache.delete(key);
    }
    return true;
  }

  profile(memberId: string | undefined) {
    return memberId ? this.members.get(memberId)?.profile : undefined;
  }

  name(member: MemberView) { return this.members.get(member.memberId)?.displayName ?? member.displayName; }

  avatar(member: MemberView, access?: Access, holding = false) {
    const profile = this.members.get(member.memberId)?.profile;
    const avatar = document.createElement('span');
    avatar.className = 'member-avatar';
    avatar.setAttribute('aria-hidden', 'true');
    const name = this.name(member);
    const graphemes = typeof Intl.Segmenter === 'function'
      ? Array.from(new Intl.Segmenter(undefined, { granularity: 'grapheme' }).segment(name), (part) => part.segment)
      : Array.from(name);
    avatar.textContent = graphemes.find((part) => /[\p{L}\p{N}\p{S}]/u.test(part))?.toLocaleUpperCase() ?? '?';
    if (profile) {
      const palette = ['#81416d', '#5d438c', '#355c8b', '#246954', '#93404d', '#7d542f'];
      let index = 0;
      for (const char of profile.userId) index = (index * 31 + char.charCodeAt(0)) % palette.length;
      avatar.style.backgroundColor = palette[index];
    }
    if (holding) {
      const badge = document.createElement('span');
      badge.className = 'turn-badge';
      badge.textContent = '🎧';
      avatar.append(badge);
    }
    if (access && profile?.hasAvatar) {
      const key = profile.userId + '/' + profile.avatarRevision;
      void this.image(key, access).then((url) => {
        if (!url) return;
        const image = document.createElement('img');
        image.alt = '';
        image.src = url;
        image.addEventListener('error', () => image.remove(), { once: true });
        avatar.prepend(image);
      });
    }
    return avatar;
  }

  private image(key: string, access: Access) {
    const existing = this.cache.get(key);
    if (existing) return existing.result;
    const request: ImageRequest = {
      result: fetch('/api/v1/profiles/avatars/' + key, {
        headers: { Authorization: 'Bearer ' + access.credential, 'X-Musii-Room': access.roomId },
        signal: AbortSignal.timeout(8000),
        redirect: 'error',
      }).then(async (response) => {
        if (!response.ok || response.headers.get('Content-Type') !== 'image/png') return undefined;
        const blob = await response.blob();
        if (this.cache.get(key) !== request) return undefined;
        return request.url = URL.createObjectURL(blob);
      }).catch(() => undefined),
    };
    this.cache.set(key, request);
    return request.result;
  }
}
