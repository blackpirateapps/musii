import { expect, type Page, test } from '@playwright/test';
import type { Session } from '../src/protocol';

async function create(page: Page): Promise<string> {
  await page.goto('/');
  await page.getByLabel('Display name').fill('Host');
  const response = page.waitForResponse((reply) => new URL(reply.url()).pathname === '/api/v1/rooms' && reply.status() === 201);
  await page.getByRole('button', { name: 'Create room' }).click();
  const session = await (await response).json() as Session;
  await expect(page.getByRole('status')).toContainText('waiting for a guest');
  return session.inviteUrl!;
}

async function join(page: Page, invite: string, name: string) {
  await page.goto(invite);
  await expect.poll(() => new URL(page.url()).hash === '', { message: 'Invite fragment was cleared' }).toBe(true);
  await page.getByLabel('Display name').fill(name);
  await page.getByRole('button', { name: 'Join room' }).click();
}

const action = (page: Page, name: string) => page.getByRole('button', { name, exact: true });

test('separate simulated tabs join, reconnect, share queue, and follow scheduled transport', async ({ context, page, baseURL }) => {
  const invite = await create(page);
  const preview = await context.request.get(invite.split('#')[0]);
  expect(preview.status()).toBe(200);
  const guest = await context.newPage();
  await join(guest, invite, 'Guest');
  await expect(guest.getByRole('status')).toHaveText('Connected');
  await expect(page.locator('#members')).toContainText('Guest · Guest');
  await expect(action(guest, 'Play')).toBeDisabled();
  await expect(action(guest, 'Seek')).toBeDisabled();

  const third = await context.newPage();
  await join(third, invite, 'Expired invite');
  await expect(third.getByRole('status')).toContainText('invite expired');
  const fromGuest = guest.waitForResponse((reply) => reply.url().endsWith('/invite'));
  await action(guest, 'New invite').click();
  await join(third, ((await (await fromGuest).json()) as { inviteUrl: string }).inviteUrl, 'Third');
  await expect(third.getByRole('status')).toHaveText('Connected');
  await expect(page.getByRole('heading', { name: 'Participants (3/5)' })).toBeVisible();
  await expect(guest.getByRole('button', { name: 'Remove Third' })).toHaveCount(0);
  page.once('dialog', (dialog) => dialog.accept());
  await action(page, 'Remove Third').click();
  await expect(third.getByRole('status')).toContainText('removed you');
  await page.getByLabel('Let guests control playback').check();
  await expect(action(guest, 'Play')).toBeEnabled();
  await expect(action(guest, 'Seek')).toBeEnabled();

  await action(guest, 'Add to queue').click();
  await expect(page.locator('#queue li')).toHaveCount(1);
  await action(page, 'Add to queue').click();
  await expect(guest.locator('#queue li')).toHaveCount(2);
  await action(guest, 'Play').click();
  await expect(guest.locator('#track')).toContainText('Invincible');
  await expect(guest.locator('#player-status')).toHaveText('Playing');
  await action(guest, 'Add simulated buffer delay').click();
  await expect(guest.locator('#player-status')).toHaveText('Buffering');
  await expect(page.locator('#player-status')).toHaveText('Playing');
  await expect(guest.locator('#player-status')).toHaveText('Playing');
  await action(guest, 'Pause').click();
  await expect(guest.locator('#player-status')).toHaveText('Paused');

  await guest.locator('summary').click();
  const firstEntry = JSON.parse((await guest.locator('#diagnostics').textContent())!).entryId;
  await page.getByLabel('Position (seconds)').fill('20');
  await action(page, 'Seek').click();
  await expect(guest.locator('#diagnostics')).toContainText('"projectedMs": 20000');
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
  const response = page.waitForResponse((reply) => reply.url().endsWith('/invite'));
  await action(page, 'New invite').click();
  const rotated = await (await response).json() as { inviteUrl: string };
  expect(new URL(rotated.inviteUrl).origin).toBe(baseURL);
  await join(third, rotated.inviteUrl, 'Replacement');
  await expect(third.getByRole('status')).toHaveText('Connected');
  page.once('dialog', (dialog) => dialog.accept());
  await action(page, 'Leave').click();
  await expect(third.getByRole('status')).toHaveText('The host ended the room.');
});

test('fake YouTube adapter reports autoplay blocking, catches up and reports embed errors', async ({ page }) => {
  await page.route('https://www.youtube.com/iframe_api', (route) => route.fulfill({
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
  await page.getByLabel('Local player').selectOption('youtube');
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
