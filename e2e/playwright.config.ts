import { defineConfig, devices } from '@playwright/test';

/**
 * E2E tests against a running Magnolia (docker compose at the repository root).
 *   AUTHOR_URL   default http://localhost:8080
 *   PUBLIC_URL   default http://localhost:8081
 *   MGNL_USER / MGNL_PASSWORD   default superuser / superuser
 */
import { AUTHOR_URL } from './tests/env';

const isCI = !!process.env.CI;

export default defineConfig({
  testDir: './tests',
  // Magnolia renders the first request of a template slowly (FreeMarker + JCR warm-up)
  timeout: 90_000,
  expect: { timeout: 15_000 },
  fullyParallel: false,          // tests share one Magnolia instance and its content
  workers: 1,
  retries: isCI ? 1 : 0,
  forbidOnly: isCI,
  reporter: isCI
    ? [['list'], ['html', { open: 'never' }], ['github']]
    : [['list'], ['html', { open: 'on-failure' }]],
  use: {
    baseURL: AUTHOR_URL,
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
  },
  projects: [
    { name: 'chromium', use: { ...devices['Desktop Chrome'] } },
  ],
});
