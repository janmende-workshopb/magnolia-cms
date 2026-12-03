# E2E tests (Playwright)

Browser and API tests against the running Magnolia author + public from the root `docker-compose.yml`.

| Spec | Checks |
|---|---|
| `instances.spec.ts` | author and public are up and serve the workshop CSS; AdminCentral on the public returns 403 behind a proxy |
| `author-login.spec.ts` | login form, successful login into AdminCentral, wrong password rejected |
| `text-image.spec.ts` | creates a page with a *Text and image* component via REST, checks the output of the Java model `TextImageModel` (trimmed headline, rich text, `left` CSS class, no image), deletes the page |

## Run locally

```bash
# 1. Magnolia running (repository root)
docker compose up -d

# 2. once: install Playwright + Chromium
cd e2e
npm install
npx playwright install chromium

# 3. wait until both instances are up, then test
npm run wait
npm test                 # headless
npm run test:headed      # watch the browser
npm run test:ui          # Playwright UI mode
npm run report           # open the last HTML report
```

Other URLs or credentials: `AUTHOR_URL`, `PUBLIC_URL`, `MGNL_USER`, `MGNL_PASSWORD`.

## Build server (GitHub Actions)

`.github/workflows/e2e.yml` runs on every push to master/main, on pull requests and manually
(*Actions → E2E tests → Run workflow*):

1. builds the Magnolia image (Docker layer cache in GitHub Actions),
2. starts author + public + PostgreSQL with `docker compose`,
3. installs Playwright + Chromium, waits for Magnolia, runs the tests,
4. uploads the HTML report (and container logs on failure) as build artifacts.

The first run takes about 20–30 minutes (Maven download + first Magnolia start); later runs are faster thanks to the cache.
