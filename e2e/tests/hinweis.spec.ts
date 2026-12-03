import { APIRequestContext, expect, test } from '@playwright/test';
import { authorApi, createTestPage, deleteTestPage, expectNoRenderingError, login } from './helpers';

/**
 * "Hinweis" component (port of the AEM component) rendered through the Java model HinweisModel.
 * Selectors use [class~="s:..."] because the Shield class names contain a colon.
 */
const FULL = 'e2e-hinweis';
const EMPTY = 'e2e-hinweis-empty';
const box = 'div[class~="s:d-flex"][class~="s:justify-start"]';

test.describe('Hinweis component (Java model)', () => {
  let api: APIRequestContext;

  test.beforeAll(async () => {
    api = await authorApi();
    await createTestPage(api, FULL, 'E2E Hinweis', 'workshop:components/hinweis', [
      { name: 'icon', value: '{"iconName":"lightbulb","iconVariant":"filled"}' },
      { name: 'title', value: 'E2E Titel' },
      { name: 'text', value: '<p>E2E Hinweistext</p>' },
      { name: 'backgroundColor', value: 's:bg-info-subtle' },
      { name: 'iconBackgroundColor', value: 's:bg-warning-subtle' },
    ]);
    // no text -> isEmpty() -> nothing rendered (outside edit mode)
    await createTestPage(api, EMPTY, 'E2E Hinweis leer', 'workshop:components/hinweis', [
      { name: 'title', value: 'Nur Titel' },
    ]);
  });

  test.afterAll(async () => {
    await deleteTestPage(api, FULL);
    await deleteTestPage(api, EMPTY);
    await api.dispose();
  });

  test('renders icon, title, text and colours from the model', async ({ page }) => {
    await login(page);
    await page.goto(`/${FULL}.html`);
    await expectNoRenderingError(page);

    const hinweis = page.locator(box);
    await expect(hinweis).toHaveCount(1);
    // title set -> items-start; background set -> padding + radius
    await expect(hinweis).toHaveClass(/s:items-start/);
    await expect(hinweis).toHaveClass(/s:bg-info-subtle/);
    await expect(hinweis).toHaveClass(/s:p-6/);
    await expect(hinweis).toHaveClass(/s:border-radius-lg/);
    // icon JSON parsed into name + variant
    const icon = hinweis.locator('s-icon');
    await expect(icon).toHaveAttribute('name', 'lightbulb');
    await expect(icon).toHaveAttribute('variant', 'filled');
    await expect(icon).toHaveAttribute('size', 'lg');
    await expect(hinweis.locator('div[class~="s:border-radius-full"]')).toHaveClass(/s:bg-warning-subtle/);
    // title and rich text
    await expect(hinweis.locator('h5')).toHaveText('E2E Titel');
    await expect(hinweis.locator('div[class~="s:prose"] p')).toHaveText('E2E Hinweistext');
  });

  test('renders nothing when the text is empty', async ({ page }) => {
    await login(page);
    await page.goto(`/${EMPTY}.html`);
    await expectNoRenderingError(page);
    await expect(page.locator('header.ws-header h1')).toHaveText('E2E Hinweis leer');
    await expect(page.locator(box)).toHaveCount(0);
  });
});
