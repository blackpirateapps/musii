import { expect, test } from '@playwright/test';
import { randomBytes } from 'node:crypto';
import type { PublicProfile, Session } from '../src/protocol';

test('browser provisions on admission, restores an HttpOnly account and asks returning users to sign in', async ({ page }) => {
  await page.goto('/');
  await page.getByLabel('Display name').fill('Browser newcomer');
  await page.getByRole('button', { name: 'Create room' }).click();
  await expect(page.locator('#status')).toContainText('Connected');
  const profile = page.getByRole('button', { name: /Musii Profile · @browsernewcomer/ });
  await expect(profile).toBeVisible();
  const cookies = await page.context().cookies();
  expect(cookies.find((cookie) => cookie.name === 'musii_session')?.httpOnly).toBe(true);
  expect(await page.evaluate(() => document.cookie)).not.toContain('musii_session');

  await page.reload();
  await expect(page.locator('#status')).toContainText('Connected');
  await expect(profile).toBeVisible();
  await profile.click();
  await expect(page.getByRole('dialog')).toContainText('Browser newcomer');
  page.once('dialog', (dialog) => {
    expect(dialog.message()).toContain("You haven't set a password");
    void dialog.accept();
  });
  await page.getByRole('button', { name: 'Sign Out', exact: true }).click();
  await expect(page.locator('#profile-summary')).toContainText('Sign in with your Musii username');
  await page.getByRole('button', { name: 'Close Musii Profile' }).click();
  await expect(page.getByRole('button', { name: 'Use a New Profile' })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Create room' })).toBeDisabled();
  expect((await page.context().cookies()).some((cookie) => cookie.name === 'musii_session')).toBe(false);
});

test('browser signs in to a native profile and renders synced avatar and name during Jam', async ({ page, request }) => {
  const created = await request.post('/api/v1/rooms', { data: { displayName: 'Native owner' } });
  expect(created.status()).toBe(201);
  const native = await created.json() as Session;
  const provisional = await request.post('/api/v1/profiles/provision', {
    data: { roomId: native.roomId, credential: native.credential, intent: randomBytes(32).toString('base64url') },
  });
  expect(provisional.status()).toBe(201);
  const { token, profile } = await provisional.json() as { token: string; profile: PublicProfile };
  const credentials = { Authorization: 'Bearer ' + token };
  const password = 'A long fixture passphrase 🎧';
  expect((await request.post('/api/v1/profiles/password', { data: { password }, headers: credentials })).status()).toBe(200);
  await page.goto('/');
  await page.getByRole('button', { name: 'Musii Profile', exact: true }).click();
  const dialog = page.getByRole('dialog');
  await dialog.getByLabel('Username').fill(profile.username);
  await dialog.getByLabel('Password', { exact: true }).fill(password);
  await dialog.getByRole('button', { name: 'Sign In', exact: true }).click();
  await expect(page.locator('#lobby-profile')).toHaveText('Using your Musii profile · Native owner');
  await expect(page.getByLabel('Display name')).toBeHidden();
  await page.getByRole('button', { name: 'Create room' }).click();
  await expect(page.locator('#members')).toContainText('Native owner');

  const png = await page.evaluate(async () => {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 256;
    const context = canvas.getContext('2d')!;
    context.fillStyle = '#293a75';
    context.fillRect(0, 0, 256, 256);
    return canvas.toDataURL('image/png').split(',')[1];
  });
  const uploaded = await request.post('/api/v1/profiles/avatar', {
    data: Buffer.from(png, 'base64'), headers: { ...credentials, 'Content-Type': 'image/png' },
  });
  expect(uploaded.status(), await uploaded.text()).toBe(200);
  await expect(page.locator('#members .member-avatar img')).toBeVisible();
  const updated = await request.post('/api/v1/profiles/display-name', {
    data: { displayName: 'नया नाम' }, headers: credentials,
  });
  expect(updated.status()).toBe(200);
  await expect(page.locator('#members')).toContainText('नया नाम');
  await expect(page.locator('#status')).toContainText('Connected');
});
