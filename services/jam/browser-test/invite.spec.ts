import { expect, test } from '@playwright/test';

test.use({ viewport: { width: 360, height: 800 }, isMobile: true, hasTouch: true });

test('mobile invite previews Jam features and preserves the original link for joining', async ({ context, page, baseURL }) => {
  const fragment = '#room=' + 'r'.repeat(22) + '&invite=' + 'i'.repeat(43);
  const invite = new URL('/join' + fragment, baseURL).href;
  const roomRequests: string[] = [];
  page.on('request', (request) => {
    if (new URL(request.url()).pathname.startsWith('/api/')) roomRequests.push(request.url());
  });

  const response = await page.goto(invite);
  expect(response?.status()).toBe(200);
  expect(response?.headers()['referrer-policy']).toBe('no-referrer');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('good music. better together.');
  const portrait = page.getByRole('img', { name: /woman listening through over-ear headphones/ });
  await expect.poll(() => portrait.evaluate((image: HTMLImageElement) => image.naturalWidth)).toBe(768);
  await expect(page.getByRole('link', { name: 'Download for Android' })).toHaveAttribute(
    'href', 'https://github.com/blackpirateapps/musii/releases/latest/download/app-arm64-v8a-release.apk',
  );
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBe(360);

  await page.getByRole('button', { name: 'Pause poster preview' }).click();
  await page.getByRole('button', { name: 'Next demo track' }).click();
  await expect(page.getByRole('tabpanel')).toContainText('Paper Sun');
  await expect(page.getByRole('slider', { name: 'Demo playback position' })).toHaveValue('0');
  await page.getByRole('button', { name: 'Previous demo track' }).click();
  await expect(page.getByRole('tabpanel')).toContainText('After the Glow');
  await page.getByRole('button', { name: 'Play poster preview' }).click();

  await page.getByRole('button', { name: 'Other versions' }).click();
  const builds = page.getByRole('dialog', { name: 'Choose your APK' });
  await expect(builds.getByRole('link', { name: /ARM 32-bit/ })).toHaveAttribute('href', /app-armeabi-v7a-release\.apk$/);
  await builds.getByRole('button', { name: 'Close', exact: true }).click();

  await page.getByRole('button', { name: 'View Musii Jam queue screenshot' }).click();
  const photo = page.getByRole('dialog', { name: 'Musii screenshot preview' });
  await expect.poll(() => photo.getByRole('img').evaluate((image: HTMLImageElement) => image.naturalWidth)).toBe(738);
  await photo.getByRole('button', { name: 'Close screenshot' }).click();

  await page.getByRole('button', { name: 'Pause simulated playback' }).click();
  await expect(page.getByRole('status')).toHaveText('Paused together');
  await page.getByRole('button', { name: 'Add a demo track' }).click();
  await expect(page.getByText('City Lights')).toBeVisible();
  await expect(page.locator('#sticky-download').getByRole('link', { name: 'Download' })).toBeVisible();

  await page.getByRole('tab', { name: 'Listen' }).press('ArrowRight');
  await expect(page.getByRole('tab', { name: 'Chat' })).toBeFocused();
  await page.getByRole('textbox', { name: 'Try a chat message' }).fill('What are we playing next?');
  await page.getByRole('button', { name: 'Send', exact: true }).click();
  await expect(page.getByRole('log')).toContainText('What are we playing next?');

  await page.getByRole('tab', { name: 'Moments' }).click();
  await page.getByText('Demo moment · 0:46–1:04').click();
  await expect(page.getByText('your friend shared.')).toBeVisible();
  await page.getByRole('button', { name: 'Send fire reaction' }).click();
  await expect(page.getByRole('status')).toContainText('1 demo reaction sent');

  await context.grantPermissions(['clipboard-read', 'clipboard-write']);
  await page.getByRole('button', { name: 'Join the Jam', exact: true }).click();
  const join = page.getByRole('dialog', { name: 'Ready to Jam?' });
  await join.getByRole('button', { name: 'Copy invitation link' }).click();
  await expect(join.getByRole('status')).toHaveText('Invitation copied.');
  expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(invite);
  await expect(join.getByRole('link', { name: 'Continue in browser' })).toHaveAttribute(
    'href', new URL('/join?web=1' + fragment, baseURL).href,
  );
  expect(roomRequests).toEqual([]);
  expect(page.url()).toBe(invite);
});
