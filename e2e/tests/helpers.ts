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

export type TestComponent = { template: string; props: Prop[] };

/**
 * Creates (or replaces) a page in the "website" workspace via the Nodes REST endpoint:
 *   /<name>  (template workshop:pages/home)
 *     main   (area)
 *       0    (component <componentTemplate> with the given properties)
 * The endpoint creates one node per request (no nested "nodes"), so this takes several calls.
 */
export async function createTestPage(
  api: APIRequestContext,
  name: string,
  title: string,
  componentTemplate: string,
  componentProps: Prop[],
) {
  await createTestPageWithComponents(api, name, title, [{ template: componentTemplate, props: componentProps }]);
}

/** Same as createTestPage, with several components in "main" (named 0, 1, 2, ... in this order). */
export async function createTestPageWithComponents(
  api: APIRequestContext,
  name: string,
  title: string,
  components: TestComponent[],
) {
  await deleteTestPage(api, name);
  await putNode(api, '', {
    name, type: 'mgnl:page', properties: props([
      { name: 'mgnl:template', value: 'workshop:pages/home' },
      { name: 'title', value: title },
    ])
  });
  await putNode(api, `/${name}`, { name: 'main', type: 'mgnl:area', properties: [] });
  for (const [i, c] of components.entries()) {
    await putNode(api, `/${name}/main`, {
      name: String(i), type: 'mgnl:component', properties: props([
        { name: 'mgnl:template', value: c.template },
        ...c.props,
      ])
    });
  }
}

/** PUT /.rest/nodes/v1/website<parentPath> creates one child node. */
async function putNode(
  api: APIRequestContext,
  parentPath: string,
  node: { name: string; type: string; properties: ReturnType<typeof props> },
) {
  const path = `${parentPath}/${node.name}`;
  const res = await api.put(`/.rest/nodes/v1/website${parentPath}`, { data: { ...node, path } });
  expect(res.status(), `create ${path} via REST: ${await res.text()}`).toBeLessThan(300);
}

export async function deleteTestPage(api: APIRequestContext, name: string) {
  // DELETE has no response body: with the client-wide "Accept: application/json" the endpoint answers
  // 406 and nothing is deleted, so Accept is overridden here. 404 (page missing) is fine.
  const res = await api.delete(`/.rest/nodes/v1/website/${name}`, { headers: { Accept: '*/*' } });
  expect([200, 204, 404], `delete ${name} via REST: ${res.status()} ${await res.text()}`).toContain(res.status());
}

/** Fails if Magnolia rendered a FreeMarker or rendering error into the page. */
export async function expectNoRenderingError(page: Page) {
  await expect(page.locator('body')).not.toContainText('FreeMarker template error');
  await expect(page.locator('body')).not.toContainText('RenderException');
}
