import { expect, test } from '@playwright/test';
import { AUTHOR_URL, MGNL_PASSWORD, MGNL_USER, PUBLIC_URL } from './env';

// Both instances are up and serve the workshop light module (proves Magnolia + module are loaded).
for (const [label, url] of [['author', AUTHOR_URL], ['public', PUBLIC_URL]] as const) {
  test(`${label}: serves the workshop CSS`, async ({ playwright }) => {
    // the author requires a login for everything, so send credentials (harmless on the public)
    const api = await playwright.request.newContext({
      httpCredentials: { username: MGNL_USER, password: MGNL_PASSWORD, send: 'always' },
    });
    const res = await api.get(`${url}/.resources/workshop/webresources/css/workshop.css`);
    expect(res.status(), 'HTTP status (503 = Magnolia still starting)').toBe(200);
    expect(await res.text()).toContain('.ws-text-image');
    await api.dispose();
  });
}

test('public: AdminCentral is blocked for traffic coming through a proxy/load balancer', async ({ request }) => {
  // Locally there is no proxy; the X-Forwarded-For header simulates one (see docker/setenv.sh rewrite rule).
  const res = await request.get(`${PUBLIC_URL}/.magnolia/admincentral`, {
    headers: { 'X-Forwarded-For': '203.0.113.10' },
    maxRedirects: 0,
  });
  expect(res.status()).toBe(403);
});
