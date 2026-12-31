import { expect, type Page, test, type WebSocketRoute } from '@playwright/test';
import type { ServerMessage, Session } from '../src/protocol';
import { fixtures } from '../web/fixtures';

async function create(page: Page): Promise<string> {
  await page.goto('/');
  await page.getByLabel('Display name').fill('Host');
  // Give each independent test its own client address in the local Worker's rate limiter.
  const { line } = test.info();
  await page.route('**/api/v1/rooms', (route) => route.continue({
    headers: { ...route.request().headers(), 'cf-connecting-ip': `198.18.${Math.floor(line / 256)}.${line % 256}` },
  }));
  const response = page.waitForResponse((reply) => new URL(reply.url()).pathname === '/api/v1/rooms');
  await page.getByRole('button', { name: 'Create room' }).click();
  const reply = await response;
  expect(reply.status()).toBe(201);
  const session = await reply.json() as Session;
  await expect(page.getByRole('status')).toContainText('waiting for a guest');
  return session.inviteUrl!;
}

async function join(page: Page, invite: string, name: string) {
  await page.goto(invite);
  await page.getByRole('button', { name: 'Join the Jam', exact: true }).click();
  await page.getByRole('link', { name: 'Continue in browser' }).click();
  await expect.poll(() => new URL(page.url()).hash === '', { message: 'Invite fragment was cleared' }).toBe(true);
  await page.getByLabel('Display name').fill(name);
  await page.getByRole('button', { name: 'Join room' }).click();
}

const action = (page: Page, name: string) => page.getByRole('button', { name, exact: true });

test('participants can copy and reuse a permanent invite until the host resets it', async ({ context, page }) => {
  await create(page);
  await context.grantPermissions(['clipboard-read', 'clipboard-write']);
  await page.bringToFront();
  await action(page, 'Copy permanent link').click();
  await expect(page.getByRole('status')).toContainText('Permanent link copied.');
  const link = await page.evaluate(() => navigator.clipboard.readText());
  const guest = await context.newPage();
  await join(guest, link, 'Guest');
  await expect(guest.getByRole('status')).toHaveText('Connected');
  await expect(action(guest, 'Reset permanent link')).toBeHidden();
  await guest.bringToFront();
  await action(guest, 'Copy permanent link').click();
  await expect(guest.getByRole('status')).toHaveText('Connected · Permanent link copied.');
  expect(await guest.evaluate(() => navigator.clipboard.readText())).toBe(link);

  await action(guest, 'Leave').click();
  await expect(guest.getByRole('status')).toHaveText('You left the room.');
  await join(guest, link, 'Returning guest');
  await expect(guest.getByRole('status')).toHaveText('Connected');
  await action(page, 'Reset permanent link').click();
  await expect(page.getByRole('status')).toContainText('Permanent link reset.');
  const third = await context.newPage();
  await join(third, link, 'Old link');
  await expect(third.getByRole('status')).toContainText('invite expired');
  await page.bringToFront();
  await action(page, 'Copy permanent link').click();
  await expect(page.getByRole('status')).toContainText('Permanent link copied.');
  const replacement = await page.evaluate(() => navigator.clipboard.readText());
  expect(replacement).not.toBe(link);
  await join(third, replacement, 'New link');
  await expect(third.getByRole('status')).toHaveText('Connected');
});

test('room creation and joining work when browser storage is unavailable', async ({ context, page }) => {
  const errors: Error[] = [];
  page.on('pageerror', (error) => errors.push(error));
  await page.addInitScript(() => {
    const setItem = Storage.prototype.setItem;
    Storage.prototype.setItem = function (key, value) {
      if (key === 'musii.jam.name') throw new DOMException('Storage is full', 'QuotaExceededError');
      setItem.call(this, key, value);
    };
  });
  const invite = await create(page);
  const guest = await context.newPage();
  let socket: WebSocketRoute | undefined;
  await guest.routeWebSocket(/\/api\/v1\/rooms\/[^/]+\/ws$/, (route) => {
    socket = route.connectToServer();
  });
  guest.on('pageerror', (error) => errors.push(error));
  await guest.addInitScript(() => {
    for (const storage of ['localStorage', 'sessionStorage']) {
      Object.defineProperty(window, storage, {
        get: () => { throw new DOMException('Storage is blocked', 'SecurityError'); },
      });
    }
  });
  await join(guest, invite, 'Guest');
  await expect(guest.getByRole('status')).toHaveText('Connected');
  await test.step('both clients see the guest’s sleep countdown and its cancellation', async () => {
    expect(socket).toBeDefined();
    socket!.send(JSON.stringify({
      type: 'command', commandId: 'guest-sleep', action: 'setSleepTimer', data: { minutes: 5 },
    }));
    const countdown = (client: Page) => client.getByRole('list', { name: 'Sleep timers' });
    await expect(countdown(page)).toContainText(/Guest leaves in \d+:\d{2}/);
    await expect(countdown(guest)).toContainText(/You’ll leave in \d+:\d{2}/);
    socket!.send(JSON.stringify({ type: 'command', commandId: 'guest-cancel', action: 'cancelSleepTimer' }));
    await expect(countdown(page)).toBeHidden();
    await expect(countdown(guest)).toBeHidden();
  });
  await action(guest, 'Leave').click();
  await expect(guest.getByRole('status')).toHaveText('You left the room.');
  expect(errors).toEqual([]);
});

test('separate simulated tabs join, reconnect, share queue, and follow scheduled transport', async ({ context, page, baseURL }) => {
  const invite = await create(page);
  const preview = await context.request.get(invite.split('#')[0]);
  expect(preview.status()).toBe(200);
  const guest = await context.newPage();
  await join(guest, invite, 'Guest');
  await expect(guest.getByRole('status')).toHaveText('Connected');
  await expect(page.locator('#members')).toContainText('Guest · Guest');
  await expect(action(guest, 'Play')).toBeDisabled();
  const seekbar = guest.getByRole('slider', { name: 'Playback position' });
  await expect(seekbar).toBeDisabled();
  await expect(action(guest, 'Play now')).toBeDisabled();
  await action(guest, 'Add to queue').click();
  await expect(page.locator('#queue li')).toHaveCount(1);

  const third = await context.newPage();
  await join(third, invite, 'Expired invite');
  await expect(third.getByRole('status')).toContainText('invite expired');
  const fromHost = page.waitForResponse((reply) => reply.url().endsWith('/rotate-invite'));
  await action(page, 'New invite').click();
  const hostLink = ((await (await fromHost).json()) as { inviteUrl: string }).inviteUrl;
  const fromGuest = guest.waitForResponse((reply) => reply.url().endsWith('/rotate-invite'));
  await action(guest, 'New invite').click();
  await join(third, ((await (await fromGuest).json()) as { inviteUrl: string }).inviteUrl, 'Third');
  await expect(third.getByRole('status')).toHaveText('Connected');
  await expect(page.getByRole('heading', { name: 'Participants (3/5)' })).toBeVisible();
  await context.grantPermissions(['clipboard-read', 'clipboard-write']);
  await page.bringToFront();
  await action(page, 'Copy invite').click();
  await expect(page.getByRole('status')).toHaveText('Connected · Invite copied.');
  expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(hostLink);
  await page.locator('summary').click();
  await action(page, 'Drop connection').click();
  await expect(page.getByRole('status')).toContainText('Reconnecting');
  await expect(action(page, 'Play')).toBeDisabled();
  await expect(guest.locator('#members')).toContainText('Host · Host · reconnecting');
  await action(page, 'Reconnect').click();
  await expect(page.getByRole('status')).toContainText('Connected');
  const fourth = await context.newPage();
  await join(fourth, hostLink, 'Fourth');
  await expect(fourth.getByRole('status')).toHaveText('Connected');
  await action(fourth, 'Leave').click();
  await expect(page.getByRole('heading', { name: 'Participants (3/5)' })).toBeVisible();
  await expect(guest.getByRole('button', { name: 'Remove Third' })).toHaveCount(0);
  page.once('dialog', (dialog) => dialog.accept());
  await action(page, 'Remove Third').click();
  await expect(third.getByRole('status')).toContainText('removed you');
  await page.getByLabel('Let guests control playback').check();
  await expect(action(guest, 'Play')).toBeEnabled();
  await guest.locator('#fixture').selectOption('1');
  await action(guest, 'Play now').click();
  await expect(guest.locator('#track')).toContainText('Take On Me');
  await expect(page.locator('#track')).toContainText('Take On Me');
  await expect(page.locator('#queue li')).toHaveCount(1);
  await expect(guest.locator('#player-status')).toHaveText('Playing');
  await expect(seekbar).toBeEnabled();
  await expect(guest.locator('#duration')).toHaveText('3:48');
  await expect(guest.locator('#elapsed')).not.toHaveText('0:00');
  await action(guest, 'Add simulated buffer delay').click();
  await expect(guest.locator('#player-status')).toHaveText('Buffering');
  await expect(page.locator('#player-status')).toHaveText('Playing');
  await expect(guest.locator('#player-status')).toHaveText('Playing');
  await action(guest, 'Pause').click();
  await expect(guest.locator('#player-status')).toHaveText('Paused');

  await guest.locator('summary').click();
  const firstEntry = JSON.parse((await guest.locator('#diagnostics').textContent())!).entryId;
  await seekbar.evaluate((input: HTMLInputElement) => {
    input.value = '20';
    input.dispatchEvent(new Event('input', { bubbles: true }));
    input.dispatchEvent(new Event('change', { bubbles: true }));
  });
  await expect(guest.locator('#diagnostics')).toContainText('"projectedMs": 20000');
  await expect(page.locator('#elapsed')).toHaveText('0:20');
  await action(guest, 'Next').click();
  await expect(page.locator('#queue li')).toHaveCount(0);
  await expect(page.locator('#player-status')).toHaveText('Playing');
  await expect(guest.locator('#queue li')).toHaveCount(0);
  await expect(guest.locator('#diagnostics')).not.toContainText(firstEntry);
  await expect(guest.locator('#player-status')).toHaveText('Playing');
  await action(page, 'Pause').click();
  await expect(guest.locator('#player-status')).toHaveText('Paused');

  await action(guest, 'Drop connection').click();
  await expect(guest.getByRole('status')).toContainText('Reconnecting');
  await expect(page.locator('#members')).toContainText('reconnecting');
  await action(guest, 'Reconnect').click();
  await expect(guest.getByRole('status')).toHaveText('Connected');
  await guest.reload();
  await expect(guest.getByRole('status')).toHaveText('Connected');
  await expect(guest.locator('#player-status')).toHaveText('Paused');

  await action(guest, 'Leave').click();
  await expect(page.getByRole('status')).toContainText('waiting for a guest');
  const response = page.waitForResponse((reply) => reply.url().endsWith('/rotate-invite'));
  await action(page, 'New invite').click();
  const rotated = await (await response).json() as { inviteUrl: string };
  expect(new URL(rotated.inviteUrl).origin).toBe(baseURL);
  await join(third, rotated.inviteUrl, 'Replacement');
  await expect(third.getByRole('status')).toHaveText('Connected');
  page.once('dialog', (dialog) => dialog.accept());
  await action(page, 'Leave').click();
  await expect(third.getByRole('status')).toHaveText('The host ended the room.');
});

test('YouTube startup can retry, then report autoplay blocking and embed errors', async ({ page }) => {
  let scriptRequests = 0;
  await page.route('https://www.youtube.com/iframe_api', (route) => ++scriptRequests === 1 ? route.abort() : route.fulfill({
    contentType: 'application/javascript',
    body: `
      window.YT = { Player: class {
        constructor(_, config) {
          this.events = config.events;
          window.failTestEmbed = () => this.events.onError({ data: 101 });
          this.position = 0;
          setTimeout(() => this.events.onReady({ target: this }));
        }
        cueVideoById(selection) { this.position = selection.startSeconds; this.events.onStateChange({ data: 5 }); }
        loadVideoById(selection) { this.position = selection.startSeconds; this.events.onAutoplayBlocked(); }
        playVideo() { this.events.onStateChange({ data: 1 }); }
        pauseVideo() { this.events.onStateChange({ data: 2 }); }
        seekTo(seconds) { this.position = seconds; }
        getCurrentTime() { return this.position; }
        getDuration() { return 273.061; }
      }};
      window.onYouTubeIframeAPIReady();
    `,
  }));
  await create(page);
  const mode = page.getByLabel('Local player');
  await mode.selectOption('youtube');
  await expect(page.locator('#player-status')).toContainText('Could not load the YouTube player');
  await mode.selectOption('simulated');
  await mode.selectOption('youtube');
  await expect(page.locator('#player-status')).toHaveText('Ready');
  expect(scriptRequests).toBe(2);
  await action(page, 'Add to queue').click();
  await expect(page.locator('#queue li')).toHaveCount(1);
  await action(page, 'Play').click();
  await expect(action(page, 'Enable playback')).toBeVisible();
  await action(page, 'Enable playback').click();
  await expect(page.locator('#player-status')).toHaveText('Playing');
  await page.locator('summary').click();
  await expect(page.locator('#diagnostics')).toContainText('"videoId": "J2X5mJ3HDYE"');
  await expect(page.locator('#diagnostics')).not.toContainText('credential');
  await page.evaluate(() => window.dispatchEvent(new Event('online')));
  await action(page, 'Resync').click();
  await expect(page.locator('#diagnostics')).toContainText('Manual resync');
  await page.evaluate(() => (window as Window & { failTestEmbed?: () => void }).failTestEmbed?.());
  await expect(page.locator('#player-status')).toContainText('Local video unavailable');
  page.once('dialog', (dialog) => dialog.accept());
  await action(page, 'Leave').click();
});

test('the first start can be canceled and elapsed time follows playback until the end pause', async ({ page }) => {
  const endScheduled = new Promise<void>((resolve) => {
    page.on('websocket', (socket) => socket.on('framereceived', ({ payload }) => {
      if (typeof payload !== 'string') return;
      const message = JSON.parse(payload) as ServerMessage;
      if (message.type === 'room_snapshot' && message.active?.playing && message.pending?.playing === false) {
        resolve();
      }
    }));
  });
  await create(page);
  await action(page, 'Add to queue').click();
  await expect(page.locator('#queue li')).toHaveCount(1);
  await action(page, 'Play').click();
  await expect(page.locator('#pending')).toContainText('Up next: Invincible');
  await action(page, 'Pause').click();
  await expect(page.locator('#pending')).toBeHidden();
  await expect(page.locator('#track')).toHaveText('No track cued');
  await expect(page.locator('#queue li')).toHaveCount(1);
  await action(page, 'Play').click();
  const seekbar = page.getByRole('slider', { name: 'Playback position' });
  await expect(seekbar).toBeEnabled();
  await seekbar.evaluate((input: HTMLInputElement) => {
    input.value = '269';
    input.dispatchEvent(new Event('input', { bubbles: true }));
    input.dispatchEvent(new Event('change', { bubbles: true }));
  });
  await endScheduled;
  await expect(page.locator('#pending')).toBeVisible();
  await expect(page.locator('#elapsed')).not.toHaveText('4:33');
  await expect(page.locator('#elapsed')).toHaveText('4:33');
  await expect(page.locator('#player-status')).toHaveText('Paused');
});

test('queue occurrence edits and Previous converge across simulated clients', async ({ context, page }) => {
  const invite = await create(page);
  const guest = await context.newPage();
  await join(guest, invite, 'Guest');
  await expect(guest.getByRole('status')).toHaveText('Connected');

  const hostRows = page.locator('#queue li');
  const guestRows = guest.locator('#queue li');
  const rowIds = (rows: typeof hostRows) => rows.evaluateAll((items) => items.map((item) => item.getAttribute('data-entry-id')));
  const expectOrder = async (order: (string | null)[]) => {
    await expect.poll(() => rowIds(hostRows)).toEqual(order);
    await expect.poll(() => rowIds(guestRows)).toEqual(order);
  };
  const edit = (row: ReturnType<typeof hostRows.nth>, name: string) => row.getByRole('button', { name, exact: true });

  await action(guest, 'Add to queue').click();
  await expect(hostRows).toHaveCount(1);
  await action(guest, 'Add to queue').click(); // same YouTube ID, different occurrence
  await expect(hostRows).toHaveCount(2);
  await page.locator('#fixture').selectOption('1');
  await action(page, 'Add to queue').click();
  await expect(hostRows).toHaveCount(3);
  const [first, duplicate, third] = await rowIds(hostRows);
  expect(first).not.toBe(duplicate);
  await expect(edit(guestRows.nth(1), 'Play next')).toBeDisabled();
  await expect(edit(guestRows.nth(1), 'Remove from queue')).toBeDisabled();

  await page.getByLabel('Let guests control playback').check();
  await edit(guestRows.nth(2), 'Move up').click();
  await expectOrder([first, third, duplicate]);
  await edit(hostRows.nth(2), 'Play next').click();
  await expectOrder([duplicate, first, third]);
  await action(page, 'Next').click();
  await expectOrder([first, third]);
  await expect(guest.locator('#track')).toContainText('Invincible');
  await edit(guestRows.nth(1), 'Play queued song').click();
  await expectOrder([first]);
  await expect(page.locator('#track')).toContainText('Take On Me');

  await guest.locator('summary').click();
  await action(guest, 'Drop connection').click();
  await expect(edit(guestRows.first(), 'Remove from queue')).toBeDisabled();
  await action(page, 'Previous').click();
  await expect.poll(() => rowIds(hostRows)).toEqual([third, first]);
  await action(guest, 'Reconnect').click();
  await expectOrder([third, first]);
  await expect(guest.locator('#track')).toContainText('Invincible');
  await edit(guestRows.nth(1), 'Remove from queue').click();
  await expectOrder([third]);
  await page.getByLabel('Let guests control playback').uncheck();
  await expect(edit(guestRows.first(), 'Play queued song')).toBeDisabled();
  await expect(action(guest, 'Clear Up Next')).toBeHidden();
  await action(page, 'Clear Up Next').click();
  await expectOrder([]);
  await expect(action(page, 'Clear Up Next')).toBeDisabled();
  await expect(page.locator('#track')).toContainText('Invincible');
  await expect(guest.locator('#track')).toContainText('Invincible');
});

test('room chat works on a phone-width guest and replays after a real socket drop', async ({ browser, page }, testInfo) => {
  const guestContext = await browser.newContext({ viewport: { width: 390, height: 780 }, isMobile: true, hasTouch: true });
  try {
    const guest = await guestContext.newPage();
    const invite = await create(page);
    await action(page, 'Chat').click();
    await expect(page.locator('#chat-status')).toHaveText('No messages yet');
    await expect(page.locator('#chat-track')).toHaveText('Nothing playing');
    const send = async (sender: Page, message: string) => {
      await sender.getByRole('textbox', { name: 'Message the room' }).fill(message);
      await action(sender, 'Send').click();
      await expect(sender.locator('#chat-messages .own').last()).toContainText(message);
      await expect(sender.locator('#chat-pending')).toBeHidden();
    };
    await send(page, 'Welcome to the room');
    await expect(page.locator('#chat-unread')).toBeHidden();

    await join(guest, invite, 'Host');
    await expect(page.locator('.chat-activity span:last-child')).toHaveText('Host joined the Jam');
    await expect(page.locator('#chat-unread')).toBeHidden();
    await action(guest, 'Chat, unread messages').click();
    await expect(guest.locator('#chat-messages')).toContainText('Welcome to the room');
    await expect(guest.locator('#chat-unread')).toBeHidden();
    await expect(guest.locator('#chat-participants')).toHaveText('2 participants');
    await expect(guest.getByLabel('Let guests control playback')).toBeHidden();
    await send(guest, '<b>Hello</b> 🎵');
    await expect(page.locator('#chat-messages .chat-message:not(.own)').last()).toContainText('<b>Hello</b> 🎵');
    await expect(page.locator('#chat-messages b')).toHaveCount(0);

    const draft = guest.getByRole('textbox', { name: 'Message the room' });
    await draft.fill('still drafting');
    await guest.locator('summary').click();
    await action(guest, 'Drop connection').click();
    await expect(guest.locator('#chat-status')).toHaveText('Reconnecting…');
    await expect(action(guest, 'Send')).toBeDisabled();
    await guest.getByRole('button', { name: 'Close chat' }).click();
    await page.getByLabel('Let guests control playback').check();
    await send(page, 'Missed while offline');
    await expect(guest.locator('#chat-messages')).not.toContainText('Missed while offline');
    await action(guest, 'Reconnect').click();
    await expect(action(guest, 'Chat, unread messages')).toBeVisible();
    await action(guest, 'Chat, unread messages').click();
    await expect(guest.locator('#chat-messages .chat-bubble')).toHaveText([
      'Welcome to the room', '<b>Hello</b> 🎵', 'Missed while offline',
    ]);
    await expect(guest.locator('.chat-activity span:last-child')).toHaveText([
      'Host joined the Jam', 'Host enabled guest playback controls',
    ]);
    await expect(guest.locator('.chat-activity button')).toHaveCount(0);
    await expect(draft).toHaveValue('still drafting');
    await expect(guest.locator('#chat-unread')).toBeHidden();
    await expect(guest.locator('#diagnostics')).toContainText('"lastAppliedSequence": 3');
    await expect(guest.locator('#diagnostics')).toContainText('"replayCount": 1');
    await expect(guest.locator('#diagnostics')).not.toContainText('Missed while offline');
    await expect(guest.locator('#diagnostics')).not.toContainText('credential');
    await guest.locator('summary').click();

    const capture = testInfo.outputPath('room-chat-phone.png');
    await guest.locator('#room-chat').screenshot({ path: capture });
    await testInfo.attach('room-chat-phone', { path: capture, contentType: 'image/png' });
    await guest.locator('#mode').selectOption('youtube');
    await send(guest, 'Chat works with the YouTube player selected');
    await expect(page.locator('#chat-messages')).toContainText('Chat works with the YouTube player selected');
    await send(page, Array(15).fill('A line of room conversation').join('\n'));
    const history = guest.locator('#chat-history');
    await expect.poll(() => history.evaluate((log) => log.scrollTop)).toBeGreaterThan(100);
    await history.evaluate((log) => { log.scrollTop = 0; });
    await send(page, 'Arrived while reading');
    await expect(action(guest, 'New messages')).toBeVisible();
    expect(await history.evaluate((log) => log.scrollTop)).toBe(0);
    await action(guest, 'New messages').click();
    await expect(guest.locator('#chat-unread')).toBeHidden();
  } finally {
    await guestContext.close();
  }
});

test('room chat shows one live typing bubble for multiple people and clears it on send, close, and idle', async ({ browser, page }) => {
  const guestContext = await browser.newContext({ viewport: { width: 390, height: 780 }, isMobile: true, hasTouch: true });
  const thirdContext = await browser.newContext();
  try {
    const guest = await guestContext.newPage();
    const third = await thirdContext.newPage();
    await join(guest, await create(page), 'Maya');
    await expect(guest.getByRole('status')).toHaveText('Connected');
    const invite = page.waitForResponse((response) => response.url().endsWith('/rotate-invite'));
    await action(page, 'New invite').click();
    await join(third, ((await (await invite).json()) as { inviteUrl: string }).inviteUrl, 'Arjun');
    await expect(third.getByRole('status')).toHaveText('Connected');
    for (const client of [page, guest, third]) {
      await action(client, 'Chat').click();
      await expect(client.locator('#chat-status')).toBeEmpty();
    }

    const bubble = page.locator('#chat-typing');
    const label = page.locator('#chat-typing-status');
    const draft = (client: Page) => client.getByRole('textbox', { name: 'Message the room' });
    await draft(guest).fill('   ');
    await expect(bubble).toBeHidden();
    await draft(guest).fill('Maya’s draft');
    await expect(label).toHaveText('Maya is typing');
    await expect(guest.locator('#chat-typing')).toBeHidden();
    await expect(bubble.locator('i').first()).toHaveCSS('animation-name', 'chat-typing-wave');
    await page.emulateMedia({ reducedMotion: 'reduce' });
    await expect(bubble.locator('i').first()).toHaveCSS('animation-name', 'none');
    await draft(third).fill('Arjun’s draft');
    await expect(label).toHaveText('Maya and Arjun are typing');
    await expect(bubble.locator('.member-avatar')).toHaveCount(2);
    await expect(bubble.locator('i')).toHaveCount(3);
    await expect(page.locator('#chat-messages .chat-message')).toHaveCount(0);
    await expect(page.locator('#chat-unread')).toBeHidden();
    await action(guest, 'Send').click();
    await expect(label).toHaveText('Arjun is typing');
    await expect(page.locator('#chat-messages .chat-message')).toHaveText(/Maya’s draft/);
    await action(third, 'Close chat').click();
    await expect(bubble).toBeHidden();
    await action(third, 'Chat').click();
    await expect(draft(third)).toHaveValue('Arjun’s draft');
    await expect(bubble).toBeHidden();

    await draft(guest).fill('Paused draft');
    await expect(label).toHaveText('Maya is typing');
    await expect(bubble).toBeHidden({ timeout: 6500 });
    await expect(draft(guest)).toHaveValue('Paused draft');
  } finally {
    await Promise.all([guestContext.close(), thirdContext.close()]);
  }
});

test('room chat can quote with a touch swipe and an accessible Reply button', async ({ browser, page }) => {
  const phone = await browser.newContext({ viewport: { width: 390, height: 780 }, isMobile: true, hasTouch: true });
  try {
    const guest = await phone.newPage();
    const invite = await create(page);
    await action(page, 'Chat').click();
    await page.getByRole('textbox', { name: 'Message the room' }).fill('<b>Play this next?</b>');
    await action(page, 'Send').click();
    await join(guest, invite, 'Guest');
    await action(guest, 'Chat, unread messages').click();

    const original = guest.locator('.chat-bubble').getByText('<b>Play this next?</b>');
    await original.scrollIntoViewIfNeeded();
    const box = (await original.boundingBox())!;
    const touch = await phone.newCDPSession(guest);
    const y = box.y + box.height / 2;
    const x = box.x + 10;
    await touch.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
    for (const distance of [30, 60, 90]) {
      await touch.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: x + distance, y }] });
    }
    await touch.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });

    const preview = guest.locator('#chat-reply');
    await expect(preview).toContainText('Replying to Host');
    await expect(preview).toContainText('<b>Play this next?</b>');
    const draft = guest.getByRole('textbox', { name: 'Message the room' });
    await expect(draft).toBeFocused();
    await draft.fill('Yes, please');
    await action(guest, 'Cancel quote').click();
    await expect(preview).toBeHidden();
    await expect(draft).toHaveValue('Yes, please');
    await action(guest, 'Reply to Host').press('Enter');
    await expect(preview).toBeVisible();
    await action(guest, 'Send').click();
    await expect(preview).toBeHidden();
    const reply = page.locator('.chat-message').filter({ hasText: 'Yes, please' });
    await expect(reply.locator('blockquote strong')).toHaveText('Host');
    await expect(reply.locator('blockquote span')).toHaveText('<b>Play this next?</b>');
    await expect(reply.locator('b')).toHaveCount(0);
  } finally {
    await phone.close();
  }
});

test('Song Turn crosses independent room clients and preserves queue credits', async ({ browser, page }, testInfo) => {
  const guestContext = await browser.newContext();
  const thirdContext = await browser.newContext();
  try {
    const invite = await create(page);
    const guest = await guestContext.newPage();
    const third = await thirdContext.newPage();
    await join(guest, invite, 'Guest');
    await expect(guest.locator('#status')).toHaveText('Connected');
    const newInvite = guest.waitForResponse((response) => response.url().endsWith('/rotate-invite'));
    await action(guest, 'New invite').click();
    const thirdInvite = ((await (await newInvite).json()) as { inviteUrl: string }).inviteUrl;
    await expect(action(guest, 'Song Turn')).toBeHidden();

    const dialog = (client: Page) => client.locator('#turn-dialog');
    const choose = (client: Page, name: string) => dialog(client).getByRole('button', { name, exact: true });
    const capture = async (client: Page, name: string) => {
      const path = testInfo.outputPath(name + '.png');
      await client.screenshot({ path });
      await testInfo.attach(name, { path, contentType: 'image/png' });
    };
    await page.bringToFront();
    await action(page, 'Song Turn').click();
    await expect(dialog(page)).toContainText('Turn on guest playback control?');
    await choose(page, 'Cancel').click();
    await expect(page.getByLabel('Let guests control playback')).not.toBeChecked();
    await action(page, 'Song Turn').click();
    await choose(page, 'Turn on').click();
    await expect(page.getByLabel('Let guests control playback')).toBeChecked();
    await expect(dialog(page)).toContainText('Who should pick the next song?');
    await expect(choose(page, 'Host · Host')).toHaveCount(0);
    await capture(page, 'give-a-turn');
    await choose(page, 'Guest').click();
    await expect(page.locator('#turn-reminder')).toContainText('Guest’s turn to pick');

    await guest.bringToFront();
    await expect(dialog(guest).getByRole('heading', { name: 'You’re up!' })).toBeVisible();
    await expect(dialog(page)).toBeHidden();
    await expect(page.locator('#turn-reminder')).toContainText('Guest’s turn to pick');
    await expect(page.locator('.turn-badge')).toHaveCount(1);
    await capture(guest, 'recipient-prompt');
    await choose(guest, 'Not now').click();
    await expect(guest.locator('#turn-reminder')).toContainText('Your turn to pick');
    await capture(guest, 'deferred-reminder');
    await guest.locator('summary').click();
    await action(guest, 'Drop connection').click();
    await expect(guest.locator('#status')).toContainText('Reconnecting');
    await action(guest, 'Reconnect').click();
    await expect(guest.locator('#status')).toContainText('Connected');
    await expect(dialog(guest)).toBeHidden();
    await action(guest, 'Pass my turn').click();
    await expect(dialog(guest).locator('#turn-actions button')).toHaveCount(1);
    await expect(dialog(guest).locator('#turn-actions button').first()).toHaveAccessibleName('Host · Host');
    await guest.keyboard.press('Escape');
    await expect(guest.locator('#turn-reminder')).toContainText('Your turn to pick');
    await action(guest, 'Pass my turn').click();
    await choose(guest, 'Host · Host').click();
    await expect(guest.locator('#turn-reminder')).toContainText('Host’s turn to pick');

    await page.bringToFront();
    await expect(dialog(page)).toContainText('You’re up!');
    await join(third, thirdInvite, 'Third');
    await expect(third.locator('#status')).toHaveText('Connected');
    await expect(page.locator('#members')).toContainText('Third');
    await choose(page, 'Pass my turn').click();
    await choose(page, 'Third').click();
    await expect(page.locator('#turn-reminder')).toContainText('Third’s turn to pick');

    await third.bringToFront();
    await expect(dialog(third)).toContainText('You’re up!');
    await choose(third, 'Not now').click();
    await guest.locator('#fixture').selectOption('1');
    await action(guest, 'Add to queue').click();
    await expect(third.locator('#queue li').first()).toContainText('Added by Guest');
    await action(page, 'Add to queue').click();
    await expect(third.locator('#queue li').nth(1)).toContainText('Added by Host');
    await action(page, 'Play').click();
    await expect(third.locator('#player-status')).toHaveText('Playing');
    await expect(third.locator('#track')).toContainText('Take On Me');
    await expect(third.locator('#queue li')).toHaveCount(1);
    await action(guest, 'Add to queue').click();
    await expect(third.locator('#queue li')).toHaveCount(2);
    await action(third, 'Choose a song').click();
    await expect(dialog(third)).toContainText('Recently played');
    await dialog(third).getByRole('searchbox').fill('invincible');
    await expect(choose(third, 'Take On Me · a-ha')).toHaveCount(0);
    await capture(third, 'search-picker');
    await choose(third, 'Invincible · DEAF KEV').click();
    await expect(third.locator('#turn-confirmation')).toHaveText('Invincible will play next');
    await capture(third, 'pick-confirmation');
    for (const client of [third, page, guest]) {
      await expect(client.locator('#turn-reminder')).toBeHidden();
      await expect(client.locator('.turn-badge')).toHaveCount(0);
      await expect(client.locator('#track')).toContainText('Take On Me');
      await expect(client.locator('#queue li').first()).toContainText('Added by Host');
      await expect(client.locator('#queue li').first()).toContainText('Picked by Third');
    }

    await page.bringToFront();
    await action(page, 'Song Turn').click();
    await choose(page, 'Third').click();
    await third.bringToFront();
    await choose(third, 'Choose a song').click();
    await page.getByLabel('Let guests control playback').uncheck();
    await expect(dialog(third)).toBeHidden();
    await expect(third.locator('#turn-reminder')).toBeHidden();
    await page.getByLabel('Let guests control playback').check();
    await expect(third.locator('#turn-reminder')).toBeHidden();
    await page.bringToFront();
    await action(page, 'Song Turn').click();
    await choose(page, 'Guest').click();
    await expect(guest.locator('#turn-reminder')).toContainText('Your turn to pick');
    await action(page, 'Song Turn').click();
    await choose(page, 'Give to someone else').click();
    await choose(page, 'Third').click();
    await expect(dialog(page)).toContainText('Replace the current turn?');
    await choose(page, 'Give a turn').click();
    await expect(guest.locator('#turn-reminder')).toContainText('Third’s turn to pick');
    await action(page, 'Song Turn').click();
    await choose(page, 'End turn').click();
    await expect(dialog(page)).toContainText('End turn?');
    await choose(page, 'Cancel').click();
    await expect(guest.locator('#turn-reminder')).toContainText('Third’s turn to pick');
    await action(page, 'Song Turn').click();
    await choose(page, 'End turn').click();
    await choose(page, 'End turn').click();
    await expect(guest.locator('#turn-reminder')).toBeHidden();
  } finally {
    await guestContext.close();
    await thirdContext.close();
  }
});

test('independent Jam sessions share song reactions through reconnect and track changes', async ({ browser, page }) => {
  const invite = await create(page);
  const guestContext = await browser.newContext({ reducedMotion: 'reduce', viewport: { width: 360, height: 720 } });
  try {
    const guest = await guestContext.newPage();
    await join(guest, invite, 'Mira');
    await expect(guest.getByRole('status')).toHaveText('Connected');
    const reaction = (client: Page, name: RegExp) =>
      client.getByRole('group', { name: 'Song reactions' }).getByRole('button', { name });
    await expect(reaction(guest, /^Love/)).toBeDisabled();
    await expect(reaction(guest, /^Chill/)).toHaveText('😴');
    await action(page, 'Play now').click();
    await expect(reaction(guest, /^Love/)).toBeEnabled();
    await expect(action(guest, 'Pause')).toBeDisabled();

    await Promise.all([
      reaction(page, /^Love/).click(),
      reaction(guest, /^Love/).click(),
    ]);
    for (const client of [page, guest]) {
      await expect(reaction(client, /^Love, 2 reactions$/)).toHaveAttribute('aria-pressed', 'true');
      await expect(client.locator('#members .reaction-badge')).toHaveCount(2);
      await expect(client.locator('#chat-unread')).toBeHidden();
      await expect(client.locator('#player-status')).toHaveText('Playing');
    }
    await expect(page.locator('#reaction-feedback')).toContainText(/(Host|Mira) reacted ❤️/);
    await reaction(guest, /^Banger/).click();
    await expect(reaction(page, /^Love, 1 reaction$/)).toHaveAttribute('aria-pressed', 'true');
    await expect(reaction(page, /^Banger, 1 reaction$/)).toHaveAttribute('aria-pressed', 'false');
    await expect(page.locator('#reaction-feedback')).toHaveText('Mira reacted 🔥');
    await expect(page.locator('#members li').filter({ hasText: 'Mira' }).locator('.reaction-badge')).toHaveText('🔥');
    const queueTop = await page.locator('#queue').evaluate((queue) => queue.getBoundingClientRect().top);
    await expect(page.locator('#members .reaction-badge')).toHaveCount(0, { timeout: 4500 });
    await expect(page.locator('#reaction-feedback')).toHaveCSS('opacity', '0');
    expect(await page.locator('#queue').evaluate((queue) => queue.getBoundingClientRect().top)).toBe(queueTop);
    await guest.locator('summary').click();
    await action(guest, 'Drop connection').click();
    await expect(reaction(guest, /^Banger, 1 reaction$/)).toBeDisabled();
    await expect(reaction(page, /^Banger, 1 reaction$/)).toBeVisible();
    await action(guest, 'Reconnect').click();
    await expect(reaction(guest, /^Banger, 1 reaction$/)).toBeEnabled();
    await expect(reaction(guest, /^Banger, 1 reaction$/)).toHaveAttribute('aria-pressed', 'true');
    await expect(guest.locator('#members .reaction-badge')).toHaveCount(0);
    await reaction(guest, /^Banger/).click();
    await expect(reaction(page, /^Banger, no reactions$/)).toBeVisible();

    await action(page, 'Pause').click();
    await expect(guest.locator('#player-status')).toHaveText('Paused');
    await expect(reaction(guest, /^Love, 1 reaction$/)).toBeVisible();
    await action(page, 'Add to queue').click();
    await expect(reaction(guest, /^Love, 1 reaction$/)).toBeVisible();
    await action(page, 'Next').click();
    await expect(reaction(guest, /^Love, no reactions$/)).toBeEnabled();
    await reaction(guest, /^Emotional/).click();
    await expect(reaction(page, /^Emotional, 1 reaction$/)).toBeVisible();
    await action(page, 'Previous').click();
    await expect(reaction(guest, /^Emotional, no reactions$/)).toBeEnabled();
    await expect(reaction(guest, /^Love, no reactions$/)).toBeEnabled();
    await expect(guest.locator('#members .reaction-badge')).toHaveCount(0);
  } finally {
    await guestContext.close();
  }
});

test('the reaction bar stays hidden when a Worker omits reaction support', async ({ page }) => {
  await page.routeWebSocket(/\/api\/v1\/rooms\/[^/]+\/ws$/, (route) => {
    const server = route.connectToServer();
    server.onMessage((raw) => {
      const frame = JSON.parse(String(raw)) as ServerMessage;
      if (frame.type === 'room_snapshot') {
        delete frame.songReactions;
        delete frame.songReactionState;
      }
      route.send(JSON.stringify(frame));
    });
  });
  await create(page);
  await action(page, 'Play now').click();
  await expect(page.locator('#player-status')).toHaveText('Playing');
  await expect(page.getByRole('group', { name: 'Song reactions' })).toBeHidden();
});

const smallPhoto = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAIAAAASFvFNAAAAFUlEQVR42mPcX+DIwMDAwMDAxAADABqaAXSKNUQhAAAAAElFTkSuQmCC', 'base64');
const photoFile = { name: 'photo.png', mimeType: 'image/png', buffer: smallPhoto };
const chatButton = (page: Page) => page.locator('#chat-toggle');
const attachPhoto = async (page: Page, file = photoFile) => {
  await action(page, 'Add attachment').click();
  await expect(action(page, 'Photo Library')).toBeVisible();
  const chooser = page.waitForEvent('filechooser');
  await action(page, 'Photo Library').click();
  await (await chooser).setFiles(file);
  await expect(action(page, 'Send photo')).toBeEnabled();
};

test('temporary photos cross independent browser sessions without interrupting playback', async ({ context, page, browser }) => {
  const invite = await create(page);
  const guestContext = await browser.newContext({ baseURL: new URL(invite).origin, colorScheme: 'dark', viewport: { width: 410, height: 850 }, isMobile: true, hasTouch: true });
  try {
    const guest = await guestContext.newPage();
    const errors: Error[] = [];
    page.on('pageerror', (error) => errors.push(error));
    guest.on('pageerror', (error) => errors.push(error));
    const admission = guest.waitForResponse((response) => response.url().endsWith('/join') && response.request().method() === 'POST');
    await join(guest, invite, 'Guest');
    const seat = await (await admission).json() as Session;
    await expect(guest.locator('#status')).toHaveText('Connected');
    await action(page, 'Play now').click();
    await expect(guest.locator('#player-status')).toHaveText('Playing');
    await chatButton(page).click();
    await chatButton(guest).click();
    await guest.locator('#chat-draft').fill('Unsent text');
    await action(guest, 'Add attachment').click();
    await expect(action(guest, 'Photo Library')).toBeVisible();
    await guest.keyboard.press('Escape');
    await expect(action(guest, 'Photo Library')).toBeHidden();
    await expect(guest.locator('#room-chat')).toBeVisible();

    const screenshotDirectory = process.env.MUSII_PHOTO_SCREENSHOTS;
    const file = screenshotDirectory ? {
      ...photoFile,
      buffer: Buffer.from(await guest.evaluate(() => {
        const canvas = document.createElement('canvas');
        canvas.width = 640;
        canvas.height = 480;
        const paint = canvas.getContext('2d')!;
        const sunset = paint.createLinearGradient(0, 0, 0, 480);
        sunset.addColorStop(0, '#24375d');
        sunset.addColorStop(.75, '#dd806e');
        sunset.addColorStop(1, '#813f63');
        paint.fillStyle = sunset;
        paint.fillRect(0, 0, 640, 480);
        paint.fillStyle = '#ffd89a';
        paint.beginPath();
        paint.arc(470, 225, 50, 0, 2 * Math.PI);
        paint.fill();
        for (const [color, height, offset] of [['#4b425d', 300, 20], ['#2d3046', 345, -35], ['#202b3e', 375, 35]] as const) {
          paint.fillStyle = color;
          paint.beginPath();
          paint.moveTo(0, 480);
          for (let x = 0; x <= 640; x += 40) paint.lineTo(x, height + Math.sin((x + offset) / 75) * 46 + Math.sin(x / 22) * 12);
          paint.lineTo(640, 480);
          paint.fill();
        }
        return canvas.toDataURL('image/png').split(',')[1];
      }), 'base64'),
    } : photoFile;
    await attachPhoto(guest, file);
    await guest.getByRole('textbox', { name: 'Add a caption' }).fill('Found this one');
    await guest.bringToFront();
    if (screenshotDirectory) await guest.screenshot({ path: screenshotDirectory + '/jam-photo-preview.png' });
    const response = guest.waitForResponse((reply) => /\/media\/[^/]+\/finalize$/.test(new URL(reply.url()).pathname));
    await action(guest, 'Send photo').click();
    expect((await response).status()).toBe(200);
    await expect(guest.locator('#chat-draft')).toHaveValue('Unsent text');
    await expect(page.locator('#chat-messages')).toContainText('Found this one');
    await expect(action(page, 'Open photo')).toHaveCount(1);
    await expect(action(guest, 'Open photo')).toHaveCount(1);
    await guest.bringToFront();
    if (screenshotDirectory) await guest.screenshot({ path: screenshotDirectory + '/jam-photo-chat.png' });
    await action(guest, 'Open photo').click();
    const viewer = guest.getByRole('dialog', { name: 'Room photo' });
    await expect(viewer).toBeVisible();
    await expect(viewer).toContainText('Guest');
    await expect(viewer).toContainText(/min left/);
    await guest.bringToFront();
    if (screenshotDirectory) await guest.screenshot({ path: screenshotDirectory + '/jam-photo-viewer.png' });
    await action(guest, 'Zoom in').click();
    await expect(guest.locator('#chat-photo-full')).toHaveCSS('transform', /matrix\(1.5/);
    await guest.keyboard.press('Escape');
    await expect(viewer).toBeHidden();
    await expect(guest.locator('#room-chat')).toBeVisible();

    const api = `/api/v1/rooms/${seat.roomId}/media`;
    const headers = { Authorization: `Bearer ${seat.credential}`, 'X-Jam-Instance': seat.snapshot.clockEpoch };
    const reservation = await guestContext.request.post(api, { headers, data: { clientId: 'native-compatible-photo', bytes: smallPhoto.length } });
    const { id } = await reservation.json();
    expect((await guestContext.request.put(api + '/' + id, { headers: { ...headers, 'Content-Type': 'image/png' }, data: smallPhoto })).ok()).toBeTruthy();
    expect((await guestContext.request.post(api + '/' + id + '/finalize', { headers, data: { caption: 'From the native protocol' } })).ok()).toBeTruthy();
    expect((await context.request.get(api + '/' + id, { headers: { 'X-Jam-Instance': seat.snapshot.clockEpoch } })).status()).toBe(401);
    expect((await context.request.get(api + '/' + id, { headers: { ...headers, 'X-Jam-Instance': 'other-room' } })).status()).toBe(404);
    await expect(page.locator('#chat-messages')).toContainText('From the native protocol');
    await guest.locator('summary').click();
    await action(guest, 'Drop connection').click();
    await action(guest, 'Reconnect').click();
    await expect(guest.locator('#status')).toContainText('Connected');
    await expect(guest.getByText('From the native protocol')).toHaveCount(1);
    await expect(guest.locator('#player-status')).toHaveText('Playing');
    expect(errors).toEqual([]);
  } finally {
    await guestContext.close();
  }
});

test('temporary photos retry uploads, close on expiry and leave legacy chat usable', async ({ context, page }) => {
  const invite = await create(page);
  const guest = await context.newPage();
  await guest.routeWebSocket(/\/api\/v1\/rooms\/[^/]+\/ws$/, (route) => {
    const upstream = route.connectToServer();
    upstream.onMessage((text) => {
      const event = JSON.parse(String(text)) as ServerMessage;
      if (event.type === 'chat_message' && event.message.media && event.message.body === 'Short-lived') {
        event.message.media.expiresAt = Date.now() + 3500;
      }
      route.send(JSON.stringify(event));
    });
  });
  const legacy = await context.newPage();
  await legacy.route('**/socket-ticket', (route) => {
    const { chatImages, ...capabilities } = route.request().postDataJSON();
    return route.continue({ postData: JSON.stringify(capabilities) });
  });
  await join(guest, invite, 'Guest');
  const nextInvite = page.waitForResponse((reply) => reply.url().endsWith('/rotate-invite'));
  await action(page, 'New invite').click();
  await join(legacy, (await (await nextInvite).json()).inviteUrl, 'Legacy');
  await chatButton(page).click();
  await chatButton(guest).click();
  await chatButton(legacy).click();
  await expect(action(legacy, 'Attach photo')).toBeHidden();
  let fail = true;
  await page.route(/\/media\/[\w-]{22}$/, (route) => {
    if (route.request().method() === 'PUT' && fail) {
      fail = false;
      return route.abort();
    }
    return route.continue();
  });
  await attachPhoto(page);
  await page.getByRole('textbox', { name: 'Add a caption' }).fill('Short-lived');
  await action(page, 'Send photo').click();
  await expect(action(page, 'Retry upload')).toBeEnabled();
  await action(page, 'Retry upload').click();
  await expect(legacy.getByText('📷 Photo — update Musii to view')).toHaveCount(1);
  await action(guest, 'Open photo').click();
  await expect(guest.getByRole('dialog', { name: 'Room photo' })).toBeVisible();
  await expect(guest.getByRole('dialog', { name: 'Room photo' })).toBeHidden({ timeout: 6000 });
  await expect(guest.getByText('Short-lived')).toHaveCount(0);
  await legacy.locator('#chat-draft').fill('Text after photo');
  await action(legacy, 'Send').click();
  await expect(guest.locator('#chat-messages')).toContainText('Text after photo');
});

test('song moments preserve chat drafts, replay rich and legacy cards, and use the room clock', async ({ context, page }) => {
  const invite = await create(page);
  const guest = await context.newPage();
  let android: WebSocketRoute | undefined;
  let state: Extract<ServerMessage, {type: 'room_snapshot'}> | undefined;
  await guest.routeWebSocket(/\/api\/v1\/rooms\/[^/]+\/ws$/, (route) => {
    android = route.connectToServer();
    android.onMessage((text) => {
      const event = JSON.parse(String(text)) as ServerMessage;
      if (event.type === 'room_snapshot') state = event;
      if (event.type === 'chat_message' && event.message.clientId === 'android-expiry') {
        event.message.acceptedAt = Date.now() - 15 * 60_000 + 3500;
      }
      route.send(JSON.stringify(event));
    });
  });
  await join(guest, invite, 'Guest');
  const legacy = await context.newPage();
  await legacy.route('**/socket-ticket', (route) => {
    const {chatSongMoments, momentPlaybackOffsets, ...capabilities} = route.request().postDataJSON();
    return route.continue({postData: JSON.stringify(capabilities)});
  });
  const rotated = page.waitForResponse((reply) => reply.url().endsWith('/rotate-invite'));
  await action(page, 'New invite').click();
  await join(legacy, (await (await rotated).json()).inviteUrl, 'Legacy');
  await action(page, 'Play now').click();
  await expect(guest.locator('#track')).toContainText('Invincible');
  await action(page, 'Pause').click();
  await expect(page.locator('#player-status')).toContainText('Paused');
  await chatButton(page).click();
  await chatButton(guest).click();
  await chatButton(legacy).click();
  const composer = page.getByLabel('Message the room');
  await composer.fill('Unsent room draft');
  await action(page, 'Add attachment').click();
  await action(page, 'Share Moment').click();
  const dialog = page.getByRole('dialog', {name: 'Share a Moment'});
  await dialog.getByLabel('Selection mode').selectOption('segment');
  await dialog.getByLabel('Segment start').focus();
  await page.keyboard.press('Home');
  await dialog.getByLabel('Segment end').evaluate((element: HTMLInputElement) => {
    element.value = '12000';
    element.dispatchEvent(new Event('input'));
  });
  await dialog.getByLabel('Add a message (optional)').fill('The opening');
  await action(page, 'Share to Jam').click();
  await expect(composer).toHaveValue('Unsent room draft');
  await expect(guest.locator('.chat-moment')).toContainText('0:00–0:12');
  await expect(legacy.locator('#chat-messages')).toContainText('0:00–0:12');
  await expect(legacy.locator('.chat-moment')).toHaveCount(0);
  await expect(page.locator('#player-status')).toContainText('Paused');

  await action(guest, 'Open Moment').click();
  const guestActions = guest.getByRole('dialog', {name: 'Shared Moment'});
  await expect(guestActions.getByText('Add to Queue')).toBeVisible();
  await expect(guestActions.getByText('Jump to Moment')).toHaveCount(0);
  await guestActions.getByText('Add to Queue').click();
  await expect(guestActions).toBeHidden();
  await expect(page.locator('#queue li')).toHaveCount(1);

  const current = state?.currentTrack;
  expect(current).toBeTruthy();
  const {videoId, title, artist, durationMs} = current!;
  const moment = {
    schemaVersion: 1, track: {videoId, title, artist, durationMs}, startMs: 32500,
    lyrics: {source: 'lrclib', timing: 'synchronized', lines: ['A quiet picture <b>tilts</b> into the light']},
  };
  android!.send(JSON.stringify({type: 'chat_send', clientId: 'android-moment', body: 'A lyric moment', moment}));
  await expect(page.locator('.chat-moment').last()).toContainText('<b>tilts</b>');
  expect(await page.locator('.chat-moment b').count()).toBe(0);
  await expect(legacy.locator('#chat-messages')).not.toContainText('tilts');
  await action(page, 'Open Moment').last().click();
  page.once('dialog', (prompt) => prompt.accept());
  await action(page, 'Jump to Moment').click();
  await expect(page.getByRole('dialog', {name: 'Shared Moment'})).toBeHidden();
  await expect.poll(() => state?.active?.positionMs).toBe(32500);

  android!.send(JSON.stringify({type: 'chat_send', clientId: 'android-expiry', body: 'This card expires', moment}));
  await expect(guest.locator('#chat-messages')).toContainText('This card expires');
  await action(guest, 'Open Moment').last().click();
  await expect(guestActions).toBeVisible();
  await expect(guestActions).toBeHidden({timeout: 7000});
  await expect(guest.locator('#chat-messages')).not.toContainText('This card expires');
  await expect(page.locator('#queue li')).toHaveCount(1);

  android!.send(JSON.stringify({
    type: 'chat_send', clientId: 'different-song-moment', body: 'Try the bridge',
    moment: {schemaVersion: 1, track: fixtures[1], startMs: 44000},
  }));
  const differentCard = page.locator('.chat-message').filter({hasText: 'Try the bridge'});
  await differentCard.getByRole('button', {name: 'Open Moment'}).click();
  await action(page, 'Play Next').click();
  await expect(page.locator('#queue li').first()).toContainText(fixtures[1].title);
  await expect.poll(() => state?.queue[0]?.initialPositionMs).toBe(44000);
  await differentCard.getByRole('button', {name: 'Open Moment'}).click();
  page.once('dialog', (prompt) => prompt.accept());
  await action(page, 'Play Now').click();
  await expect(guest.locator('#track')).toContainText(fixtures[1].title);
  await expect.poll(() => state?.active?.positionMs).toBe(44000);
});
