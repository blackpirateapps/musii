import { expect, test } from '@playwright/test';

test.use({ viewport: { width: 360, height: 800 }, isMobile: true, hasTouch: true });

test('mobile invite displays the poster and preserves the original link for joining', async ({ context, page, baseURL }) => {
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

  await expect(page.getByRole('main').getByRole('img')).toHaveCount(1);
  await expect(page.getByRole('main').getByRole('heading')).toHaveCount(1);
  await expect(page.getByRole('contentinfo')).toHaveCount(0);

  await page.getByRole('button', { name: 'Other versions' }).click();
  const builds = page.getByRole('dialog', { name: 'Choose your APK' });
  await expect(builds.getByRole('link', { name: /ARM 32-bit/ })).toHaveAttribute('href', /app-armeabi-v7a-release\.apk$/);
  await builds.getByRole('button', { name: 'Close', exact: true }).click();

  await context.grantPermissions(['clipboard-read', 'clipboard-write']);
  await page.getByRole('button', { name: 'Join the Jam', exact: true }).click();
  const join = page.getByRole('dialog', { name: 'Ready to Jam?' });
  await join.getByRole('button', { name: 'Copy invitation link' }).click();
  await expect(join.getByRole('status')).toHaveText('Invitation copied.');
  expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(invite);
  await expect(join.getByRole('link', { name: 'Continue in browser' })).toHaveCount(0);
  expect(roomRequests).toEqual([]);
  expect(page.url()).toBe(invite);

  await page.goto(new URL('/join?web=1' + fragment, baseURL).href);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('good music. better together.');
});
