import { APIRequestContext, Locator, Page, expect, test } from '@playwright/test';
import { authorApi, createTestPageWithComponents, deleteTestPage, expectNoRenderingError, login } from './helpers';

/**
 * "Zitat" component - port of the AEM component (HTL + Sling Model ZitatModel v3).
 * All cases live on one test page; each is found by its unique zitat text.
 * Shield class names contain colons, so class checks use regexes / [class~="s:..."].
 *
 * Not covered: the author image (needs a DAM asset).
 */
const PAGE = 'e2e-zitat';
const TEMPLATE = 'workshop:components/zitat';
const BG_GELB = '{backgroundColor:"s:bg-accent", polygonColor:"var(--color-background-accent)"}';
const BG_NACHTBLAU = '{backgroundColor:"s:bg-dark", polygonColor:"var(--color-background-dark)"}';

const CASES = {
  sprechblaseGelb: [
    { name: 'variant', value: 'SPRECHBLASE' },
    { name: 'zitat', value: 'Sprechblase Gelb <em>kursiv</em>' },
    { name: 'authorName', value: 'Max Muster' },
    { name: 'authorPosition', value: 'Berater' },
    { name: 'background', value: BG_GELB },
  ],
  sprechblaseDefault: [
    // no background -> AEM @Default (neutral-subdued)
    { name: 'variant', value: 'SPRECHBLASE' },
    { name: 'zitat', value: 'Sprechblase Default' },
    { name: 'authorName', value: 'Erika Muster' },
    { name: 'authorPosition', value: 'Expertin' },
  ],
  expertExtern: [
    { name: 'variant', value: 'EXPERTEN_TIPP' },
    { name: 'headline', value: 'Expertentipp Extern' },
    { name: 'zitat', value: 'Tipp extern' },
    { name: 'authorName', value: 'Dr. Tipp' },
    { name: 'authorPosition', value: 'Fachbereich' },
    { name: 'background', value: BG_NACHTBLAU },
    { name: 'linkUrl', value: 'https://www.huk.de' },
    { name: 'linkText', value: 'Mehr erfahren' },
    { name: 'linkNewWindow', value: 'true' },
    { name: 'linkWhiteOnDark', value: 'true' },
  ],
  expertIntern: [
    { name: 'variant', value: 'EXPERTEN_TIPP' },
    { name: 'zitat', value: 'Tipp intern' },
    { name: 'authorName', value: 'Intern' },
    { name: 'authorPosition', value: 'Team' },
    { name: 'linkPage', value: `/${PAGE}` },
    { name: 'linkText', value: 'Zur Seite' },
  ],
  expertInvalidLink: [
    { name: 'variant', value: 'EXPERTEN_TIPP' },
    { name: 'zitat', value: 'Tipp kaputter Link' },
    { name: 'authorName', value: 'Kaputt' },
    { name: 'authorPosition', value: 'Link' },
    { name: 'linkPage', value: '/does-not-exist-e2e' },
    { name: 'linkText', value: 'Nirgendwo' },
  ],
  noVariant: [
    // neither SPRECHBLASE nor EXPERTEN_TIPP -> only the wrapper (like the HTL)
    { name: 'zitat', value: 'Ohne Variante' },
    { name: 'authorName', value: 'Niemand' },
  ],
  empty: [
    // isEmpty(): no zitat -> nothing rendered
    { name: 'variant', value: 'SPRECHBLASE' },
    { name: 'authorName', value: 'Nur Autor ohne Zitat' },
  ],
};

const cls = (c: string) => new RegExp(`(^|\\s)${c.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(\\s|$)`);

function container(page: Page, zitatText: string): Locator {
  return page.locator('.c_zitat_v3 > .zitat-container').filter({ hasText: zitatText });
}

test.describe('Zitat component (Java model ZitatModel)', () => {
  let api: APIRequestContext;

  test.beforeAll(async () => {
    api = await authorApi();
    await createTestPageWithComponents(
      api,
      PAGE,
      'E2E Zitat',
      Object.values(CASES).map((props) => ({ template: TEMPLATE, props })),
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

  test('isEmpty() and variants: which parts are rendered', async ({ page }) => {
    // every component with a zitat renders the wrapper, the empty one renders nothing
    await expect(page.locator('.c_zitat_v3')).toHaveCount(6);
    await expect(page.getByText('Nur Autor ohne Zitat')).toHaveCount(0);
    // no variant -> wrapper only, the zitat itself is not shown
    await expect(page.getByText('Ohne Variante')).toHaveCount(0);
    // 2 Sprechblasen, 3 Expertentipps
    await expect(page.locator('.zitat-container svg.sprechblase-polygon')).toHaveCount(2);
    await expect(page.locator('.zitat-container > .zitat-container__text')).toHaveCount(3);
  });

  test('component stylesheet (clientlib hukde.zitat.v3 replacement) is loaded', async ({ page }) => {
    const link = page.locator('link[rel="stylesheet"][href*="/webresources/css/zitat.css"]').first();
    const href = await link.getAttribute('href');
    expect(href).toBeTruthy();
    expect((await page.request.get(href!)).status()).toBe(200);
  });

  test('Sprechblase: background JSON, polygon colour, author without image', async ({ page }) => {
    const box = container(page, 'Sprechblase Gelb');
    await expect(box).toHaveCount(1);
    for (const c of ['s:bg-accent', 's:border-radius-xl', 's:p-6', 's:relative', 's:mb-8', 's:d-flex', 's:flex-col', 's:gap-6']) {
      await expect(box).toHaveClass(cls(c));
    }
    // zitat with context='html'
    const quote = box.locator('div[class~="s:text-h6"][class~="s:text-style-italic"]');
    await expect(quote.locator('em')).toHaveText('kursiv');
    // no image -> person row centred, name column centred
    const person = box.locator('.zitat-container__person');
    await expect(person).toHaveClass(cls('s:justify-center'));
    await expect(person.locator('img')).toHaveCount(0);
    await expect(person.locator(':scope > div')).toHaveClass(cls('s:items-center'));
    await expect(person.locator('div[class~="s:text-subtitle"]')).toHaveText('Max Muster');
    await expect(person.locator('div[class~="s:text-body-2"]')).toHaveText('Berater');
    // polygon fill from polygonColor
    await expect(box.locator('svg.sprechblase-polygon path')).toHaveAttribute('fill', 'var(--color-background-accent)');
  });

  test('Sprechblase: default background from the AEM @Default', async ({ page }) => {
    const box = container(page, 'Sprechblase Default');
    await expect(box).toHaveClass(cls('s:bg-neutral-subdued'));
    await expect(box.locator('svg.sprechblase-polygon path')).toHaveAttribute(
      'fill',
      'var(--color-background-neutral-subdued)',
    );
  });

  test('Expertentipp: headline, external link in new window, white on dark', async ({ page }) => {
    const box = container(page, 'Tipp extern');
    for (const c of ['s:bg-dark', 's:gap-x-8', 's:md:p-8', 's:px-4', 's:py-6', 's:place-items-center', 's:md:place-items-start', 's:border-radius-xl']) {
      await expect(box).toHaveClass(cls(c));
    }
    await expect(box.locator('.zitat-container__text h4')).toHaveText('Expertentipp Extern');
    // ported 1:1 from AEM: model.imageFileReference does not exist there -> never s:justify-center
    await expect(box.locator('.zitat-container__text')).not.toHaveClass(cls('s:justify-center'));

    const link = box.locator('a.zitat-container__link');
    await expect(link).toHaveAttribute('href', 'https://www.huk.de');
    await expect(link).toHaveAttribute('target', '_blank');
    await expect(link).toHaveAttribute('aria-label', 'Mehr erfahren');
    await expect(link).toHaveAttribute('underline', 'always');
    await expect(link).toHaveClass(cls('s:text-white'));
    await expect(link).toHaveClass(cls('s:text-bold'));
    await expect(link).toHaveText('Mehr erfahren');
  });

  test('Expertentipp: internal page link, no headline', async ({ page }) => {
    const box = container(page, 'Tipp intern');
    await expect(box.locator('h4')).toHaveCount(0);
    const link = box.locator('a.zitat-container__link');
    await expect(link).toHaveAttribute('href', new RegExp(`/${PAGE}\\.html$`));
    await expect(link).toHaveAttribute('target', '_self');
    await expect(link).not.toHaveClass(cls('s:text-white'));
    await expect(link).toHaveText('Zur Seite');
  });

  test('Expertentipp: unresolvable page link renders no link (and no hint outside edit mode)', async ({ page }) => {
    const box = container(page, 'Tipp kaputter Link');
    await expect(box).toHaveCount(1);
    await expect(box.locator('a')).toHaveCount(0);
    await expect(box.locator('.ws-edit-placeholder')).toHaveCount(0);
  });
});
