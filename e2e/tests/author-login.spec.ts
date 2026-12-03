import { expect, test } from '@playwright/test';
import { login } from './helpers';

test.describe('author login', () => {
  test('shows the login form', async ({ page }) => {
    await page.goto('/.magnolia/admincentral');
    await expect(page.locator('input[name="mgnlUserId"]')).toBeVisible();
    await expect(page.locator('input[name="mgnlUserPSWD"]')).toBeVisible();
  });

  test('superuser can log in and AdminCentral opens', async ({ page }) => {
    await login(page);
    // AdminCentral is a Vaadin app: once logged in the login form is gone and the app root is rendered
    await expect(page.locator('input[name="mgnlUserPSWD"]')).toHaveCount(0, { timeout: 30_000 });
    await expect(page.locator('.v-app').first()).toBeVisible({ timeout: 60_000 });
  });

  test('wrong password is rejected', async ({ page }) => {
    await login(page, 'superuser', 'definitely-wrong');
    await expect(page.locator('input[name="mgnlUserPSWD"]')).toBeVisible();
    await expect(page.locator('.v-app')).toHaveCount(0);
  });
});
