import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './browser-test',
  testIgnore: '**/profile.spec.ts',
  workers: 1,
  use: { baseURL: 'http://127.0.0.1:8788', browserName: 'chromium' },
  webServer: {
    command: 'npm run dev -- --local --config wrangler.local.jsonc --var MUSII_PROFILES:disabled --ip 127.0.0.1 --port 8788',
    url: 'http://127.0.0.1:8788',
    env: { WRANGLER_SEND_METRICS: 'false' },
  },
});
