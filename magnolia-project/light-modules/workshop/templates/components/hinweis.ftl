[#-- Component "Hinweis" (workshop:components/hinweis) - port of the AEM HTL template.
     HTL data-sly-test   -> [#if]
     @ context='html'    -> output without escaping (title may contain markup)
     @ context='unsafe'  -> output without escaping (rich text with Shield classes "s:...")
     Values come from de.huk.magnolia.workshop.models.HinweisModel. --]
[#if !model.isEmpty()]
<div class="s:d-flex ${model.hasTitle()?then('s:items-start', 's:items-center')} s:justify-start s:gap-6 ${model.backgroundColor} ${model.hasBackgroundColor()?then('s:p-6 s:border-radius-lg', '')}">
    <div class="s:p-2 s:d-flex s:justify-center s:items-center s:border-radius-full s:text ${model.iconBackgroundColor}">
        <s-icon name="${model.iconName}"
                size="lg"
                variant="${model.iconVariant}"><span class="ws-icon-fallback ws-icon-fallback--${model.iconVariant}" aria-hidden="true">${model.iconName}</span></s-icon>
    </div>
    <div class="s:d-flex s:flex-col s:gap-3">
        [#if model.hasTitle()]<h5>${model.title}</h5>[/#if]
        <div class="s:prose s:line-height-lg">
            ${model.text}
        </div>
    </div>
</div>
[#elseif cmsfn.isEditMode()]
<div class="ws-edit-placeholder">Hinweis: bitte einen Text eingeben (ohne Text wird die Komponente nicht angezeigt).</div>
[/#if]
