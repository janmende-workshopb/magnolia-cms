[#-- Component "Text and image" (workshop:components/text-image) --]
<section class="ws-text-image ws-text-image--${content.imagePosition!'right'}">
  [#if content.image?has_content]
    [#assign asset = damfn.getAsset(content.image)!]
    [#if asset?has_content]
      <figure class="ws-text-image__image">
        <img src="${asset.link}" alt="${content.imageAlt!asset.caption!''}">
      </figure>
    [/#if]
  [/#if]
  <div class="ws-text-image__text">
    [#if content.headline?has_content]<h2>${content.headline}</h2>[/#if]
    [#if content.text?has_content]${cmsfn.decode(content).text}[/#if]
  </div>
</section>
