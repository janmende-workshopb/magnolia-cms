[#-- Component "Zitat" (workshop:components/zitat) - port of the AEM HTL template (Zitat v3).
     data-sly-test           -> [#if]
     @ context='html'        -> output without escaping
     clientLib hukde.zitat.v3 -> /.resources/workshop/webresources/css/zitat.css (approximation)
     lib.invalidLinkChecker  -> edit-mode hint below
     Values come from de.huk.magnolia.workshop.models.ZitatModel. --]
[#if !model.isEmpty()]
    [#-- custom css --]
    <link rel="stylesheet" href="${ctx.contextPath}/.resources/workshop/webresources/css/zitat.css">

    <div class="c_zitat_v3">
        [#if model.variant == 'SPRECHBLASE']
        <div class="zitat-container ${model.backgroundColor} s:border-radius-xl s:p-6 s:relative s:mb-8 s:d-flex s:flex-col s:gap-6">
            <div class="s:text-h6 s:text-bold s:text-style-italic s:text-center s:md:text-left">${model.zitat}</div>
            <div class="zitat-container__person ${model.image.valid?then('', 's:justify-center')} s:d-flex s:gap-4 s:items-center">
                [#if model.image.valid]
                <img src="${model.imageFileReferenceS}"
                     srcset="${model.imageFileReferenceS} 1x, ${model.imageFileReferenceS2x} 2x"
                     alt="${model.image.altText?html}"
                     loading="lazy"
                     role="presentation"
                     width="100"
                     height="100"
                     class="s:border-radius-full"
                >
                [/#if]
                <div class="s:d-flex s:flex-col s:gap-1 ${model.image.valid?then('s:items-start', 's:items-center')}">
                    <div class="s:text-subtitle s:text-bold">
                        ${model.authorName}
                    </div>
                    <div class="s:text-body-2">${model.authorPosition}</div>
                </div>
            </div>
            [#-- Sprechblasen Polygon (unten rechts): --]
            <svg width="56" height="38" viewBox="0 0 56 38" fill="none" xmlns="http://www.w3.org/2000/svg" class="sprechblase-polygon s:absolute">
                <path d="M8.55502 35.6855C6.43637 37.0016 5.37705 37.6597 4.52067 37.7721C2.77416 38.0014 1.08323 37.0612 0.356396 35.4567C4.36809e-06 34.6699 4.47712e-06 33.4228 4.69516e-06 30.9286L-7.19932e-07 5.60001C-5.89757e-07 4.11098 -5.2467e-07 3.36647 0.195777 2.76394C0.591446 1.54619 1.54618 0.591452 2.76393 0.19578C3.36646 5.96849e-06 4.11098 6.03358e-06 5.6 6.16376e-06L46.3729 5.91354e-06C50.8167 6.30203e-06 53.0386 6.49628e-06 53.9583 0.52307C55.8523 1.60034 56.5356 3.99539 55.4952 5.90992C54.9901 6.8395 53.1027 8.01196 49.328 10.3569L8.55502 35.6855Z"
                      fill="${model.polygonColor}"/>
            </svg>
        </div>
        [/#if]

        [#if model.variant == 'EXPERTEN_TIPP']
        <div class="zitat-container ${model.backgroundColor} s:gap-x-8 s:md:p-8 s:px-4 s:py-6 s:place-items-center s:md:place-items-start s:border-radius-xl">
            <div class="zitat-container__person s:d-flex s:flex-col s:gap-4 s:items-center s:justify-center s:h-full">
                [#if model.image.valid]
                <img src="${model.imageFileReferenceM}"
                     srcset="${model.imageFileReferenceM} 1x, ${model.imageFileReferenceM2x} 2x"
                     alt="${model.image.altText?html}"
                     loading="lazy"
                     role="presentation"
                     width="160"
                     height="160"
                     class="s:border-radius-full"
                >
                [/#if]
                <div class="s:d-flex s:flex-col s:gap-1 s:items-center">
                    <div class="s:text-subtitle s:text-bold">
                        ${model.authorName}
                    </div>
                    <div class="s:text-body-2">${model.authorPosition}</div>
                </div>
            </div>
            [#-- AEM: ${model.imageFileReference != null ? 's:justify-center' : ''} - ZitatModel has no
                 getImageFileReference(), so in AEM this is always null and the class is never set.
                 Ported 1:1 (no class). --]
            <div class="zitat-container__text s:mb-4 s:md:mb-0 s:d-flex s:flex-col s:gap-3">
                [#if model.hasHeadline()]<h4>${model.headline}</h4>[/#if]
                <div>${model.zitat}</div>
            </div>

            [#if model.link.configured && !model.link.valid && cmsfn.isEditMode()]
            <div class="ws-edit-placeholder">Link ungültig: Ziel nicht gefunden.</div>
            [/#if]
            [#if model.link.valid]
            <a href="${model.link.href}"
               aria-label="${model.link.ariaLabel?html}"
               underline="always"
               class="zitat-container__link ${model.link.whiteLinkOnDark} s:text-body-1 s:text s:text-bold "
               target="${model.link.target}">
                ${model.link.text}
            </a>
            [/#if]
        </div>
        [/#if]
    </div>
[#elseif cmsfn.isEditMode()]
<div class="ws-edit-placeholder">Zitat: bitte ein Zitat eingeben (ohne Zitat wird die Komponente nicht angezeigt).</div>
[/#if]
