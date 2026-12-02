[#-- Component "Text and image" (workshop:components/text-image)
     All values come from the Java model de.huk.magnolia.workshop.models.TextImageModel --]
<section class="ws-text-image ${model.cssClass}">
  [#if model.hasImage()]
    <figure class="ws-text-image__image">
      <img src="${model.imageUrl}" alt="${model.imageAlt?html}">
    </figure>
  [/#if]
  <div class="ws-text-image__text">
    [#if model.hasHeadline()]<h2>${model.headline?html}</h2>[/#if]
    [#if model.hasText()]${model.text}[/#if]
  </div>
</section>
