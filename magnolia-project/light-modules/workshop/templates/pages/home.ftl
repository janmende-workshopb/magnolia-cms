[#-- Page template "Workshop page" (workshop:pages/home) --]
<!DOCTYPE html>
<html lang="${cmsfn.language()}">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${content.title!content.@name}</title>
  [#if content.description?has_content]<meta name="description" content="${content.description}">[/#if]
  <script type="module" src="https://static.c.huk.de/shield/components/lib/lib.esm@1.18.js"></script>
<link rel="stylesheet" href="https://static.c.huk.de/shield/components/1.18/stencil-cls.css" />
<link rel="stylesheet" href="https://static.c.huk.de/shield/css-framework/1.18/css/all.css" />
<link rel="stylesheet" href="https://static.c.huk.de/shield/themes/1.18/hukde/theme.css" />
  <link rel="stylesheet" href="${ctx.contextPath}/.resources/workshop/webresources/css/workshop.css">
    <script src="https://static.c.huk.de/core/smartcomponents/header/5/smart-components.esm.js" type="module"></script>
  [#-- Workshop only: icon font for the <s-icon> fallback. With the HUK Shield design system loaded,
       <s-icon> renders the icon itself and this font is not needed. --]
  <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@24,400,0..1,0&display=block">
  [@cms.page /]
</head>
<body>

<smc-header-hukde
        hide-vm-search="true"
        hide-phone-number="true"
        navigation-data-url="https://www.huk.de/hukinfo/navi.header.json"
        use-navigation-data="true"
        display-settings='{"showSearch": false, "showMetaNavigation": false,  "logoSettings": {"url": "/"}}'>


</smc-header-hukde>


  <main class="ws-container">
    [@cms.area name="main" /]
  </main>

  <footer class="ws-footer">
    <div class="ws-container">Magnolia workshop</div>
  </footer>
</body>
</html>
