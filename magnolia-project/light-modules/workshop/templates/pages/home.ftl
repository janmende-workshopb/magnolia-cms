[#-- Page template "Workshop page" (workshop:pages/home) --]
<!DOCTYPE html>
<html lang="${cmsfn.language()}">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${content.title!content.@name}</title>
  [#if content.description?has_content]<meta name="description" content="${content.description}">[/#if]
  <link rel="stylesheet" href="${ctx.contextPath}/.resources/workshop/webresources/css/workshop.css">
  [@cms.page /]
</head>
<body>
  <header class="ws-header">
    <div class="ws-container">
      <h1>${content.title!content.@name}</h1>
    </div>
  </header>

  <main class="ws-container">
    [@cms.area name="main" /]
  </main>

  <footer class="ws-footer">
    <div class="ws-container">Magnolia workshop</div>
  </footer>
</body>
</html>
