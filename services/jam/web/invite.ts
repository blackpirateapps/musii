import { opaque, roomPattern } from '../src/protocol';

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  return document.getElementById(id) as T;
}

for (const trigger of document.querySelectorAll<HTMLButtonElement>('[data-dialog]')) {
  const dialog = element<HTMLDialogElement>(trigger.dataset.dialog!);
  trigger.addEventListener('click', () => dialog.showModal());
}

const photoDialog = element<HTMLDialogElement>('photo-dialog');
const photoPreview = element<HTMLImageElement>('photo-preview');
for (const trigger of document.querySelectorAll<HTMLButtonElement>('[data-screenshot]')) {
  const image = trigger.querySelector('img')!;
  trigger.addEventListener('click', () => {
    photoPreview.src = image.currentSrc || image.src;
    photoPreview.alt = image.alt;
    photoDialog.showModal();
  });
}

const tabs = Array.from(document.querySelectorAll<HTMLButtonElement>('[role="tab"]'));
const panels = tabs.map((tab) => element(tab.getAttribute('aria-controls')!));

function selectTab(index: number) {
  for (const [position, tab] of tabs.entries()) {
    const selected = position === index;
    tab.setAttribute('aria-selected', String(selected));
    tab.tabIndex = selected ? 0 : -1;
    panels[position].hidden = !selected;
  }
}

for (const [index, tab] of tabs.entries()) {
  tab.addEventListener('click', () => selectTab(index));
  tab.addEventListener('keydown', (event) => {
    let next: number;
    switch (event.key) {
      case 'ArrowRight': next = (index + 1) % tabs.length; break;
      case 'ArrowLeft': next = (index + tabs.length - 1) % tabs.length; break;
      case 'Home': next = 0; break;
      case 'End': next = tabs.length - 1; break;
      default: return;
    }
    event.preventDefault();
    selectTab(next);
    tabs[next].focus();
  });
}

const play = element<HTMLButtonElement>('demo-play');
const posterPlay = element<HTMLButtonElement>('poster-play');
const playingStatus = element('play-status');
const progress = element<HTMLProgressElement>('demo-progress');
const posterProgress = element<HTMLInputElement>('poster-progress');
const demoTrackTitle = element('demo-track-title');
const posterTrackTitle = element('poster-track-title');
const demoTracks = ['After the Glow', 'Paper Sun', 'Slow Motion'];
let demoTrack = 0;
let playing = true;

function togglePlayback() {
  playing = !playing;
  play.setAttribute('aria-label', playing ? 'Pause simulated playback' : 'Play simulated playback');
  posterPlay.setAttribute('aria-label', playing ? 'Pause poster preview' : 'Play poster preview');
  posterPlay.toggleAttribute('data-paused', !playing);
  play.firstElementChild!.textContent = playing ? 'Ⅱ' : '▶';
  playingStatus.textContent = playing ? 'Playing in sync' : 'Paused together';
}

function setProgress(position: number) {
  progress.value = position;
  posterProgress.valueAsNumber = position;
}

function skipDemoTrack(direction: number) {
  demoTrack = (demoTrack + direction + demoTracks.length) % demoTracks.length;
  demoTrackTitle.textContent = demoTracks[demoTrack];
  posterTrackTitle.textContent = 'Demo track: ' + demoTracks[demoTrack];
  setProgress(0);
}

play.addEventListener('click', togglePlayback);
posterPlay.addEventListener('click', togglePlayback);
posterProgress.addEventListener('input', () => setProgress(posterProgress.valueAsNumber));
element('poster-previous').addEventListener('click', () => skipDemoTrack(-1));
element('poster-next').addEventListener('click', () => skipDemoTrack(1));

window.setInterval(() => {
  if (playing && !document.hidden) setProgress((progress.value + .5) % progress.max);
}, 1000);

const extraTrack = element('demo-extra-track');
const queueButton = element('demo-queue');
queueButton.addEventListener('click', () => {
  extraTrack.hidden = !extraTrack.hidden;
  queueButton.textContent = extraTrack.hidden ? 'Add a demo track' : 'Remove demo track';
});

const messages = element('demo-messages');
const message = element<HTMLInputElement>('demo-message');
element('demo-chat').addEventListener('submit', (event) => {
  event.preventDefault();
  const text = message.value.trim();
  if (!text) return;

  const bubble = document.createElement('p');
  bubble.className = 'bubble mine';
  const sender = document.createElement('small');
  sender.textContent = 'You';
  bubble.append(sender, text);
  messages.append(bubble);
  if (messages.childElementCount > 30) messages.firstElementChild?.remove();
  messages.scrollTop = messages.scrollHeight;
  message.value = '';
  message.focus();
});

const reactionStatus = element('reaction-status');
let reactionsSent = 0;
for (const button of document.querySelectorAll<HTMLButtonElement>('.reactions button')) {
  button.addEventListener('click', () => {
    reactionsSent++;
    const count = reactionsSent === 1 ? '1 demo reaction' : reactionsSent + ' demo reactions';
    reactionStatus.textContent = button.textContent + ' ' + count + ' sent';
  });
}

const browserLink = element<HTMLAnchorElement>('browser-link');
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
  const browser = new URL('/join?web=1', location.origin);
  browser.hash = invite?.hash ?? '';
  browserLink.href = browser.href;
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

element('back-to-top').addEventListener('click', () => window.scrollTo({ top: 0 }));

if ('IntersectionObserver' in window) {
  const sticky = element('sticky-download');
  const hero = element('hero-download');
  const finish = element('finish-download');
  let pastHero = false;
  let finishVisible = false;
  const observer = new IntersectionObserver((entries) => {
    for (const entry of entries) {
      if (entry.target === hero) {
        pastHero = !entry.isIntersecting && entry.boundingClientRect.bottom <= 0;
      } else {
        finishVisible = entry.isIntersecting;
      }
    }
    sticky.hidden = !pastHero || finishVisible;
  });
  observer.observe(hero);
  observer.observe(finish);
}
