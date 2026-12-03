import { APIRequestContext, Locator, Page, expect, test } from '@playwright/test';
import { authorApi, createTestPageWithComponents, deleteTestPage, expectNoRenderingError, login } from './helpers';

/**
 * "Hinweis" component - port of the AEM component (HTL + Sling Model HinweisModel v3).
 * Every branch of the AEM logic is covered by one component instance on a single test page.
 *
 * Shield class names contain a colon (s:d-flex), so selectors use [class~="s:..."]
 * (whole-word match on the class attribute) instead of CSS class selectors.
 */
const PAGE = 'e2e-hinweis';
const TEMPLATE = 'workshop:components/hinweis';

/** Each case is one component; data-case is not rendered, so cases are found by their unique text. */
const CASES = {
  full: {
    props: [
      { name: 'icon', value: '{"iconName":"lightbulb","iconVariant":"filled"}' },
      { name: 'title', value: 'Titel <em>mit Markup</em>' },
      { name: 'text', value: '<p>Volltext <strong>fett</strong></p><ul><li>Punkt 1</li><li>Punkt 2</li></ul>' },
      { name: 'backgroundColor', value: 's:bg-info-subtle' },
      { name: 'iconBackgroundColor', value: 's:bg-warning-subtle' },
    ],
    marker: 'Volltext',
  },
  minimal: {
    // only text: default icon, no title, no colours
    props: [{ name: 'text', value: '<p>Nur Text</p>' }],
    marker: 'Nur Text',
  },
  aemDefaultJson: {
    // lenient JSON as in the AEM @Default (unquoted keys)
    props: [
      { name: 'icon', value: '{iconName:"info", iconVariant:"outlined"}' },
      { name: 'text', value: '<p>AEM JSON</p>' },
    ],
    marker: 'AEM JSON',
  },
  invalidJson: {
    // broken JSON: model logs an error and falls back to report/outlined
    props: [
      { name: 'icon', value: 'kein json' },
      { name: 'text', value: '<p>Kaputtes Icon</p>' },
    ],
    marker: 'Kaputtes Icon',
  },
  empty: {
    // no text: isEmpty() -> nothing rendered (outside the page editor)
    props: [{ name: 'title', value: 'Titel ohne Text' }],
    marker: 'Titel ohne Text',
  },
};

const HINWEIS = 'div[class~="s:d-flex"][class~="s:justify-start"]';

function hinweis(page: Page, marker: string): Locator {
  return page.locator(HINWEIS).filter({ hasText: marker });
}

test.describe('Hinweis component (Java model HinweisModel)', () => {
  let api: APIRequestContext;

  test.beforeAll(async () => {
    api = await authorApi();
    await createTestPageWithComponents(
      api,
      PAGE,
      'E2E Hinweis',
      Object.values(CASES).map((c) => ({ template: TEMPLATE, props: c.props })),
    );
  });

  test.afterAll(async () => {
    await deleteTestPage(api, PAGE);
    await api.dispose();
  });

  test.beforeEach(async ({ page }) => {
    await login(page);
    await page.goto(`/${PAGE}.html`);
    await expectNoRenderingError(page);
  });

  test('renders all non-empty cases, but not the empty one', async ({ page }) => {
    await expect(page.locator(HINWEIS)).toHaveCount(4);
    await expect(page.getByText(CASES.empty.marker)).toHaveCount(0);
  });

  test('full: icon, title, rich text and colours', async ({ page }) => {
    const box = hinweis(page, CASES.full.marker);
    await expect(box).toHaveCount(1);

    // ${model.title ? 's:items-start' : 's:items-center'}
    await expect(box).toHaveClass(/(^|\s)s:items-start(\s|$)/);
    await expect(box).not.toHaveClass(/(^|\s)s:items-center(\s|$)/);
    // ${model.backgroundColor} + ${model.backgroundColor ? 's:p-6 s:border-radius-lg' : ''}
    await expect(box).toHaveClass(/(^|\s)s:bg-info-subtle(\s|$)/);
    await expect(box).toHaveClass(/(^|\s)s:p-6(\s|$)/);
    await expect(box).toHaveClass(/(^|\s)s:border-radius-lg(\s|$)/);

    // icon circle with ${model.iconBackgroundColor}
    const iconCircle = box.locator('div[class~="s:border-radius-full"]');
    await expect(iconCircle).toHaveClass(/(^|\s)s:bg-warning-subtle(\s|$)/);

    // <s-icon name=... size="lg" variant=...> from the parsed icon JSON
    const icon = box.locator('s-icon');
    await expect(icon).toHaveAttribute('name', 'lightbulb');
    await expect(icon).toHaveAttribute('variant', 'filled');
    await expect(icon).toHaveAttribute('size', 'lg');

    // title with context='html': markup is rendered, not escaped
    const title = box.locator('h5');
    await expect(title).toHaveText('Titel mit Markup');
    await expect(title.locator('em')).toHaveText('mit Markup');

    // rich text with context='unsafe': HTML structure preserved
    const prose = box.locator('div[class~="s:prose"]');
    await expect(prose.locator('strong')).toHaveText('fett');
    await expect(prose.locator('li')).toHaveText(['Punkt 1', 'Punkt 2']);
  });

  test('minimal: default icon, no title, no background', async ({ page }) => {
    const box = hinweis(page, CASES.minimal.marker);
    await expect(box).toHaveCount(1);

    await expect(box).toHaveClass(/(^|\s)s:items-center(\s|$)/);
    await expect(box).not.toHaveClass(/(^|\s)s:items-start(\s|$)/);
    await expect(box).not.toHaveClass(/(^|\s)s:p-6(\s|$)/);
    await expect(box).not.toHaveClass(/(^|\s)s:border-radius-lg(\s|$)/);
    await expect(box.locator('h5')).toHaveCount(0);

    // AEM @Default: {iconName:"report", iconVariant:"outlined"}
    await expect(box.locator('s-icon')).toHaveAttribute('name', 'report');
    await expect(box.locator('s-icon')).toHaveAttribute('variant', 'outlined');
  });

  test('icon JSON in the lenient AEM format is parsed', async ({ page }) => {
    const icon = hinweis(page, CASES.aemDefaultJson.marker).locator('s-icon');
    await expect(icon).toHaveAttribute('name', 'info');
    await expect(icon).toHaveAttribute('variant', 'outlined');
  });

  test('invalid icon JSON falls back to the default icon', async ({ page }) => {
    const icon = hinweis(page, CASES.invalidJson.marker).locator('s-icon');
    await expect(icon).toHaveAttribute('name', 'report');
    await expect(icon).toHaveAttribute('variant', 'outlined');
  });

  test('markup structure matches the AEM HTL template', async ({ page }) => {
    const box = hinweis(page, CASES.full.marker);
    // outer box -> [icon circle, content column]
    await expect(box.locator(':scope > div')).toHaveCount(2);
    const [iconCol, contentCol] = [box.locator(':scope > div').nth(0), box.locator(':scope > div').nth(1)];
    for (const cls of ['s:p-2', 's:d-flex', 's:justify-center', 's:items-center', 's:border-radius-full', 's:text']) {
      await expect(iconCol).toHaveAttribute('class', new RegExp(`(^|\\s)${cls}(\\s|$)`));
    }
    for (const cls of ['s:d-flex', 's:flex-col', 's:gap-3']) {
      await expect(contentCol).toHaveAttribute('class', new RegExp(`(^|\\s)${cls}(\\s|$)`));
    }
    await expect(contentCol.locator('div[class~="s:prose"][class~="s:line-height-lg"]')).toHaveCount(1);
  });
});
