import { APIRequestContext, expect, test } from '@playwright/test';
import { authorApi, createTestPage, deleteTestPage, expectNoRenderingError, login } from './helpers';

/**
 * "Text and image" component rendered through the Java model TextImageModel.
 * Test content is created via the Nodes REST API and removed afterwards.
 */
const PAGE = 'e2e-text-image';

test.describe('Text and image component (Java model)', () => {
  let api: APIRequestContext;

  test.beforeAll(async () => {
    api = await authorApi();
    await createTestPage(api, PAGE, 'E2E text and image', 'workshop:components/text-image', [
      { name: 'headline', value: '  E2E headline  ' },
      { name: 'text', value: '<p>E2E rich text</p>' },
      { name: 'imagePosition', value: 'LEFT' },
    ]);
  });

  test.afterAll(async () => {
    await deleteTestPage(api, PAGE);
    await api.dispose();
  });

  test('renders headline, text and position from the model', async ({ page }) => {
    await login(page);
    await page.goto(`/${PAGE}.html`);
    await expectNoRenderingError(page);

    const section = page.locator('section.ws-text-image');
    await expect(section).toHaveCount(1);
    // model.cssClass: "LEFT" is normalised to "left"
    await expect(section).toHaveClass(/ws-text-image--left/);
    // model.headline: trimmed
    await expect(section.locator('h2')).toHaveText('E2E headline');
    // model.text: rich text output as HTML
    await expect(section.locator('.ws-text-image__text p')).toHaveText('E2E rich text');
    // no image set -> model.hasImage() is false
    await expect(section.locator('img')).toHaveCount(0);
  });

  test('page template: title, HUK header, Shield and workshop styles, main area', async ({ page }) => {
    await login(page);
    await page.goto(`/${PAGE}.html`);
    await expect(page).toHaveTitle('E2E text and image');
    // HUK smart header web component
    await expect(page.locator('smc-header-hukde')).toHaveCount(1);
    // Shield design system (CSS framework + theme) and the workshop stylesheet
    await expect(page.locator('link[rel="stylesheet"][href*="/shield/css-framework/"]')).toHaveCount(1);
    await expect(page.locator('link[rel="stylesheet"][href*="/shield/themes/"]')).toHaveCount(1);
    await expect(page.locator('link[rel="stylesheet"][href*="/.resources/workshop/"]')).toHaveCount(1);
    // main area with the component
    await expect(page.locator('main section.ws-text-image')).toHaveCount(1);
  });
});
