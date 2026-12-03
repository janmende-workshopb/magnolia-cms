import { APIRequestContext, Page, expect, request } from '@playwright/test';
import { AUTHOR_URL, MGNL_PASSWORD, MGNL_USER } from './env';

/** Logs in through Magnolia's login form; the session cookie then covers pages and AdminCentral. */
export async function login(page: Page, user = MGNL_USER, password = MGNL_PASSWORD) {
  await page.goto('/.magnolia/admincentral');
  await page.locator('input[name="mgnlUserId"]').fill(user);
  await page.locator('input[name="mgnlUserPSWD"]').fill(password);
  await page.locator('input[name="mgnlUserPSWD"]').press('Enter');
}

/** REST client for the author (HTTP basic auth). */
export async function authorApi(): Promise<APIRequestContext> {
  return request.newContext({
    baseURL: AUTHOR_URL,
    httpCredentials: { username: MGNL_USER, password: MGNL_PASSWORD, send: 'always' },
    extraHTTPHeaders: { Accept: 'application/json' },
  });
}

type Prop = { name: string; value: string };

function props(list: Prop[]) {
  return list.map((p) => ({ name: p.name, type: 'String', multiple: false, values: [p.value] }));
}

/**
 * Creates (or replaces) a page in the "website" workspace via the Nodes REST endpoint:
 *   /<name>  (template workshop:pages/home)
 *     main   (area)
 *       0    (component <componentTemplate> with the given properties)
 */
export async function createTestPage(
  api: APIRequestContext,
  name: string,
  title: string,
  componentTemplate: string,
  componentProps: Prop[],
) {
  await deleteTestPage(api, name);
  const body = {
    name,
    type: 'mgnl:page',
    path: `/${name}`,
    properties: props([
      { name: 'mgnl:template', value: 'workshop:pages/home' },
      { name: 'title', value: title },
    ]),
    nodes: [
      {
        name: 'main',
        type: 'mgnl:area',
        path: `/${name}/main`,
        properties: [],
        nodes: [
          {
            name: '0',
            type: 'mgnl:component',
            path: `/${name}/main/0`,
            properties: props([{ name: 'mgnl:template', value: componentTemplate }, ...componentProps]),
            nodes: [],
          },
        ],
      },
    ],
  };
  const res = await api.put('/.rest/nodes/v1/website/', { data: body });
  expect(res.status(), `create page via REST: ${await res.text()}`).toBeLessThan(300);
}

export async function deleteTestPage(api: APIRequestContext, name: string) {
  await api.delete(`/.rest/nodes/v1/website/${name}`); // 404 when it does not exist - fine
}

/** Fails if Magnolia rendered a FreeMarker or rendering error into the page. */
export async function expectNoRenderingError(page: Page) {
  await expect(page.locator('body')).not.toContainText('FreeMarker template error');
  await expect(page.locator('body')).not.toContainText('RenderException');
}
