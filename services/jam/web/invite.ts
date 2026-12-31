import { opaque, roomPattern } from '../src/protocol';

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  return document.getElementById(id) as T;
}

for (const trigger of document.querySelectorAll<HTMLButtonElement>('[data-dialog]')) {
  const dialog = element<HTMLDialogElement>(trigger.dataset.dialog!);
  trigger.addEventListener('click', () => dialog.showModal());
}

const openMusii = element<HTMLAnchorElement>('open-musii');
const copyInvite = element<HTMLButtonElement>('copy-invite');
const copyStatus = element('copy-status');
const manualCopy = element('manual-copy');
const inviteField = element<HTMLInputElement>('invite-link');

function currentInvite() {
  if (location.pathname !== '/join') return;

  const params = new URLSearchParams(location.hash.slice(1));
  const room = params.get('room') ?? '';
  const invite = params.get('invite') ?? '';
  if (!roomPattern.test(room) || !opaque.test(invite)) return;

  const url = new URL('/join', location.origin);
  url.hash = new URLSearchParams({ room, invite }).toString();
  return url;
}

function updateInviteActions() {
  const invite = currentInvite();
  copyInvite.hidden = !invite;
  manualCopy.hidden = true;
  inviteField.value = '';
  copyStatus.textContent = '';

  if (invite && invite.protocol === 'https:' && /Android/i.test(navigator.userAgent)) {
    openMusii.href = 'intent://' + invite.host + invite.pathname + invite.hash +
      '#Intent;scheme=https;package=com.blackpirateapps.musii;end';
    openMusii.hidden = false;
  } else {
    openMusii.removeAttribute('href');
    openMusii.hidden = true;
  }
}

copyInvite.addEventListener('click', async () => {
  const invite = currentInvite();
  if (!invite) return;

  try {
    await navigator.clipboard.writeText(invite.href);
    copyStatus.textContent = 'Invitation copied.';
  } catch {
    inviteField.value = invite.href;
    manualCopy.hidden = false;
    inviteField.select();
    copyStatus.textContent = 'Select and copy the invitation link.';
  }
});

updateInviteActions();
window.addEventListener('hashchange', updateInviteActions);
