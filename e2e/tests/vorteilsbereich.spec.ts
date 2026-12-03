import { APIRequestContext, Locator, Page, expect, test } from '@playwright/test';
import { authorApi, createTestPageWithComponents, deleteTestPage, expectNoRenderingError, login } from './helpers';

/**
 * "Vorteilsbereich" component - port of the AEM component (HTL + Sling Model VorteilsbereichModel v3).
 * All cases live on one test page; each is found by its unique first headline.
 * Shield class names contain colons, so selectors use [class~="s:..."].
 *
 * Not covered here: the sticker image (needs a DAM asset; see README for a manual check).
 */
const PAGE = 'e2e-vorteilsbereich';
const TEMPLATE = 'workshop:components/vorteilsbereich';

const CASES = {
  three: {
    props: [
      { name: 'headline1', value: 'Vorteil Eins' },
      { name: 'text1', value: 'Text <strong>eins</strong>' },
      { name: 'headline2', value: 'Vorteil Zwei' },
      { name: 'text2', value: 'Text zwei' },
      { name: 'headline3', value: '  Vorteil Drei  ' },
      { name: 'text3', value: 'Text drei' },
      { name: 'variant', value: 'M' },
      { name: 'mboxId', value: 'e2e-mbox-42' },
    ],
    marker: 'Vorteil Eins',
  },
  two: {
    // bullet 3 empty -> only two <li>
    props: [
      { name: 'headline1', value: 'Nur Zwei A' },
      { name: 'text1', value: 'A' },
      { name: 'headline2', value: 'Nur Zwei B' },
      { name: 'text2', value: 'B' },
    ],
    marker: 'Nur Zwei A',
  },
  onlyFirst: {
    // isEmpty(): headline1 OR headline2 missing -> nothing rendered
    props: [
      { name: 'headline1', value: 'Allein Eins' },
      { name: 'headline3', value: 'Allein Drei' },
    ],
    marker: 'Allein Eins',
  },
  onlySecond: {
    props: [{ name: 'headline2', value: 'Allein Zwei' }],
    marker: 'Allein Zwei',
  },
};

const ROOT = 'div[class~="s:bg-accent"]';

function area(page: Page, marker: string): Locator {
  return page.locator(ROOT).filter({ hasText: marker });
}

test.describe('Vorteilsbereich component (Java model VorteilsbereichModel)', () => {
  let api: APIRequestContext;

  test.beforeAll(async () => {
    api = await authorApi();
    await createTestPageWithComponents(
      api,
      PAGE,
      'E2E Vorteilsbereich',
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

  test('isEmpty(): rendered only when headline1 AND headline2 are set', async ({ page }) => {
    await expect(page.locator(ROOT)).toHaveCount(2);
    await expect(page.getByText(CASES.onlyFirst.marker)).toHaveCount(0);
    await expect(page.getByText(CASES.onlySecond.marker)).toHaveCount(0);
  });

  test('three bullets with headline, HTML text and shield icon', async ({ page }) => {
    const root = area(page, CASES.three.marker);
    const items = root.locator('ul > li');
    await expect(items).toHaveCount(3);

    // headlines (trimmed by the model) and texts in order
    await expect(root.locator('div[class~="s:text-h5"]')).toHaveText(['Vorteil Eins', 'Vorteil Zwei', 'Vorteil Drei']);
    // text with context='html': markup rendered
    await expect(items.nth(0).locator('strong')).toHaveText('eins');

    // every bullet: decorative shield icon
    for (let i = 0; i < 3; i++) {
      const icon = items.nth(i).locator('img');
      await expect(icon).toHaveAttribute('src', /\/Schild_Bullet\.svg$/);
      await expect(icon).toHaveAttribute('role', 'presentation');
      await expect(icon).toHaveAttribute('alt', 'HUK-Schild mit Haken');
    }
    // the shield icon is served
    const src = await items.nth(0).locator('img').getAttribute('src');
    const res = await page.request.get(src!);
    expect(res.status()).toBe(200);
  });

  test('bullet 3 is skipped when its headline is empty', async ({ page }) => {
    const root = area(page, CASES.two.marker);
    await expect(root.locator('ul > li')).toHaveCount(2);
    await expect(root.locator('div[class~="s:text-h5"]')).toHaveText(['Nur Zwei A', 'Nur Zwei B']);
  });

  test('personalisation: mbox id as data attribute, label hidden outside edit mode', async ({ page }) => {
    const root = area(page, CASES.three.marker);
    await expect(root).toHaveAttribute('data-mbox-id', 'e2e-mbox-42');
    await expect(root.locator('.anchor-invisible--mboxId')).toHaveCount(0);
    // like HTL: no mbox id -> no attribute at all
    await expect(area(page, CASES.two.marker)).not.toHaveAttribute('data-mbox-id', /.*/);
  });

  test('without image: centred layout, no image column', async ({ page }) => {
    const root = area(page, CASES.three.marker);
    const layout = root.locator(':scope > div[class~="s:container"]');
    await expect(layout).toHaveClass(/(^|\s)s:md:justify-center(\s|$)/);
    await expect(layout).not.toHaveClass(/(^|\s)s:md:justify-between(\s|$)/);
    await expect(root.locator('figure')).toHaveCount(0);
    await expect(root.locator('div[class~="s:flex-none"]')).toHaveCount(0);
  });

  test('markup structure matches the AEM HTL template', async ({ page }) => {
    const root = area(page, CASES.three.marker);
    const layout = root.locator(':scope > div[class~="s:container"]');
    for (const cls of ['s:container-narrow', 's:d-flex', 's:flex-col', 's:md:flex-row', 's:gap-10', 's:md:gap-6', 's:py-10', 's:md:py-14']) {
      await expect(layout).toHaveAttribute('class', new RegExp(`(^|\\s)${cls}(\\s|$)`));
    }
    const list = layout.locator(':scope > ul');
    for (const cls of ['s:flex-1', 's:d-flex', 's:flex-col', 's:gap-6', 's:p-0', 's:self-center']) {
      await expect(list).toHaveAttribute('class', new RegExp(`(^|\\s)${cls}(\\s|$)`));
    }
    const firstItem = list.locator(':scope > li').first();
    await expect(firstItem).toHaveAttribute('class', /(^|\s)s:items-start(\s|$)/);
    await expect(firstItem.locator('div[class~="s:flex-col"][class~="s:gap-2"][class~="s:flex-1"]')).toHaveCount(1);
  });
});
