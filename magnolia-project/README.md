# Magnolia workshop project (Maven)

Magnolia 6.4 Community Edition project for page templates and components.

```
magnolia-project/
├── pom.xml                        reactor + Magnolia BOM (magnolia-bundle-parent 6.4.12)
├── workshop-module/               Magnolia module "workshop" (jar)
│   ├── pom.xml
│   └── src/main/
│       ├── java/                  Java code (models, services) – add when needed
│       └── resources/META-INF/magnolia/workshop.xml   module descriptor
├── light-modules/workshop/        templates, components, dialogs, CSS  ← you work here
│   ├── templates/pages/home.yaml + .ftl
│   ├── templates/components/text-image.yaml + .ftl
│   ├── templates/components/teaser.yaml + .ftl
│   ├── dialogs/pages/home.yaml
│   ├── dialogs/components/*.yaml
│   ├── webresources/css/workshop.css
│   └── i18n/
├── workshop-webapp/               the WAR: stock CE webapp + workshop-module -> target/ROOT.war
├── docker-compose.yml             local author + public + PostgreSQL
└── dev/init-db.sql
```

`light-modules/workshop` is the single source for templates:
- **locally** it is mounted into the containers, so changes show up after a page reload (no build);
- **for AWS** Maven packages it into `workshop-module.jar` (classpath `/workshop/...`), so the image
  needs no extra files.

## Local development

Requirements: Docker Desktop (4–6 GB RAM for Docker), optionally Maven 3.9 + JDK 17 for builds outside Docker.

```bash
cd magnolia-project
docker compose up --build        # first start 5-15 min
```

- Author: http://localhost:8080/.magnolia/admincentral – `superuser` / `superuser`
- Public: http://localhost:8081/

First steps in the author:
1. **Pages** app → *Add page* → template **Workshop page** → add *Text and image* / *Teaser* in "Main content".
2. **Publish** the page → it appears on the public (`http://localhost:8081/<page-name>.html`).

Edit `.ftl`, `.yaml` or `.css` in `light-modules/workshop` and reload the browser.
New templates or dialogs are picked up automatically as well.

### Deploy Java/module changes without rebuilding the image

```bash
./deploy.sh            # build workshop-module.jar into deploy/lib/, restart author + public
./deploy.sh author     # only the author
```
`deploy/lib` is a folder on your Mac, mounted into both containers and loaded before the image's
`WEB-INF/lib`, so the deployed jar stays after restarts, `docker compose down/up` and image rebuilds.
Delete `deploy/lib/*.jar` to fall back to the jar inside the image.
Uses local Maven if installed, otherwise a throwaway Maven container.

Stop with `docker compose down`; `docker compose down -v` also deletes the local content.

## Build

```bash
cd magnolia-project
mvn clean package                # -> workshop-webapp/target/ROOT.war
```

The Docker image (repository root `Dockerfile`) builds this project; the AWS scripts use that image.

## Adding things

| What | Where |
|---|---|
| Page template | `templates/pages/<name>.yaml` + `.ftl`, dialog in `dialogs/pages/` |
| Component | `templates/components/<name>.yaml` + `.ftl`, dialog in `dialogs/components/`; allow it in a page area (`availableComponents`) |
| CSS / JS / images | `webresources/` → `${ctx.contextPath}/.resources/workshop/webresources/...` |
| Java model (like an AEM Sling Model) | class extending `RenderingModelImpl` in `workshop-module/src/main/java/de/huk/magnolia/workshop/models/`, referenced with `modelClass:` in the component YAML, read in FTL as `${model.xyz}` – example: `TextImageModel` + `text-image.ftl`; deploy with `./deploy.sh` |
| Another Magnolia module (e.g. from the CE bundle) | dependency in `workshop-webapp/pom.xml` (version comes from the BOM) |

Template ids use the form `workshop:pages/home`, `workshop:components/teaser`.
