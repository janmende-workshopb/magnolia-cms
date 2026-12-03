[#-- Component "Vorteilsbereich" (workshop:components/vorteilsbereich) - port of the AEM HTL template.
     HTL data-sly-test        -> [#if]
     data-sly-unwrap="${...}" -> <figure> only when the image role is "img"
     @ context='html'         -> output without escaping
     wcmmode.edit             -> cmsfn.isEditMode()
     cqPage.host + DAM icon   -> icon from this light module (replace with the HUK asset)
     Values come from de.huk.magnolia.workshop.models.VorteilsbereichModel. --]
[#assign bulletIcon = ctx.contextPath + "/.resources/workshop/webresources/images/Schild_Bullet.svg"]
[#macro bullet headline text]
            <li class="s:d-flex s:gap-4 s:items-start">
                <img src="${bulletIcon}"
                     role="presentation"
                     alt="HUK-Schild mit Haken">
                <div class="s:d-flex s:flex-col s:gap-2 s:flex-1">
                    <div class="s:text-h5">${headline}</div>
                    <div>${text}</div>
                </div>
            </li>
[/#macro]
[#if !model.isEmpty()]
[#-- like HTL: an empty attribute value removes the attribute --]
<div class="s:bg-accent"[#if model.hasMboxId()] data-mbox-id="${model.mboxId?html}"[/#if]>
    [#if model.hasMboxId() && cmsfn.isEditMode()]
    <div class="anchor-invisible anchor-invisible--mboxId s:text-body-2 s:px-2">${model.mboxId}</div>
    [/#if]

    <div class="${model.imageValid?then('s:md:justify-between', 's:md:justify-center')} s:container-narrow s:d-flex s:flex-col s:md:flex-row s:gap-10 s:md:gap-6 s:container s:py-10 s:md:py-14">
        <ul class="s:flex-1 s:d-flex s:flex-col s:gap-6 s:p-0 s:self-center">
            [#if model.headline1?has_content][@bullet headline=model.headline1 text=model.text1 /][/#if]
            [#if model.headline2?has_content][@bullet headline=model.headline2 text=model.text2 /][/#if]
            [#if model.headline3?has_content][@bullet headline=model.headline3 text=model.text3 /][/#if]
        </ul>
        [#if model.imageValid]
        <div class="s:flex-none s:d-flex s:items-center s:justify-center">
            [#if model.imageRole == 'img']<figure>[/#if]
                <img src="${model.imageFileReference}"
                     srcset="${model.imageFileReference} 1x, ${model.imageFileReference2x} 2x"
                     role="${model.imageRole}"
                     alt="${model.imageAltText?html}">
            [#if model.imageRole == 'img']</figure>[/#if]
        </div>
        [/#if]
    </div>
</div>
[#elseif cmsfn.isEditMode()]
<div class="ws-edit-placeholder">Vorteilsbereich: bitte mindestens Bullet 1 und Bullet 2 mit Headline füllen (sonst wird die Komponente nicht angezeigt).</div>
[/#if]
