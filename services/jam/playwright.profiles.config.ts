import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './browser-test',
  testMatch: '**/profile.spec.ts',
  workers: 1,
  use: { baseURL: 'http://127.0.0.1:8789', browserName: 'chromium' },
  webServer: {
    command: 'wrangler d1 migrations apply ACCOUNT_DB --local --config wrangler.local.jsonc --persist-to .wrangler/profile-browser-tests && npm run dev -- --config wrangler.local.jsonc --persist-to .wrangler/profile-browser-tests --ip 127.0.0.1 --port 8789',
    url: 'http://127.0.0.1:8789/api/v1/profiles/capabilities',
    env: { WRANGLER_SEND_METRICS: 'false' },
  },
});
