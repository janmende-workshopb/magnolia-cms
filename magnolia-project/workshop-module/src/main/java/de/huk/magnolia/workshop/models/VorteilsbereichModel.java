package de.huk.magnolia.workshop.models;

import info.magnolia.dam.api.Asset;
import info.magnolia.dam.api.AssetRendition;
import info.magnolia.dam.templating.functions.DamTemplatingFunctions;
import info.magnolia.jcr.util.PropertyUtil;
import info.magnolia.objectfactory.Components;
import info.magnolia.rendering.model.RenderingModel;
import info.magnolia.rendering.model.RenderingModelImpl;
import info.magnolia.rendering.template.RenderableDefinition;

import java.util.Set;

import javax.jcr.Node;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Model of the "Vorteilsbereich" component (workshop:components/vorteilsbereich).
 *
 * <p>Port of the AEM Sling Model {@code de.huk.cq.internet.hukde.components.content.models.v3.VorteilsbereichModel}:
 * <ul>
 *   <li>headline1..3 / text1..3 ({@code @HukdeValueMapValueText}) -> read and trimmed in {@link #execute()}</li>
 *   <li>{@code Image} from the child resource {@code ./image} -> DAM asset from the {@code image} property,
 *       alt text / decorative flag from {@code imageAlt} / {@code imageDecorative}</li>
 *   <li>{@code ImageUtils.getScaledFileReference(image, "vorteilsbereichSticker" + variant [+ "2x"])}
 *       -> Magnolia rendition of the same name, falling back to the original image</li>
 *   <li>{@code variant} with {@code @Default("S")}</li>
 *   <li>{@code isEmpty()}: headline1 or headline2 missing (same rule as in AEM)</li>
 *   <li>{@code anchorModel.mboxId} (personalisation) -> {@link #getMboxId()}</li>
 * </ul>
 */
public class VorteilsbereichModel extends RenderingModelImpl<RenderableDefinition> {

    private static final Logger LOG = LoggerFactory.getLogger(VorteilsbereichModel.class);

    static final String DEFAULT_VARIANT = "S";
    static final Set<String> VARIANTS = Set.of("S", "M", "L");
    static final String RENDITION_PREFIX = "vorteilsbereichSticker";

    private final DamTemplatingFunctions damFunctions;

    private String headline1 = "";
    private String text1 = "";
    private String headline2 = "";
    private String text2 = "";
    private String headline3 = "";
    private String text3 = "";
    private String variant = DEFAULT_VARIANT;
    private String mboxId = "";

    private boolean imageValid;
    private String imageRole = "img";
    private String imageAltText = "";
    private String imageFileReference = "";
    private String imageFileReference2x = "";

    public VorteilsbereichModel(Node content, RenderableDefinition definition, RenderingModel<?> parent) {
        super(content, definition, parent);
        this.damFunctions = Components.getComponent(DamTemplatingFunctions.class);
    }

    @Override
    public String execute() {
        Node node = getNode();

        headline1 = text(node, "headline1");
        text1 = text(node, "text1");
        headline2 = text(node, "headline2");
        text2 = text(node, "text2");
        headline3 = text(node, "headline3");
        text3 = text(node, "text3");
        mboxId = text(node, "mboxId");

        String v = text(node, "variant").toUpperCase();
        variant = VARIANTS.contains(v) ? v : DEFAULT_VARIANT;

        initImage(node);
        return super.execute();
    }

    /** Counterpart of {@code new Image(imageResource)} + {@code ImageUtils.getScaledFileReference(...)}. */
    private void initImage(Node node) {
        String imageKey = text(node, "image");
        if (imageKey.isEmpty()) {
            return;
        }
        try {
            Asset asset = damFunctions.getAsset(imageKey);
            if (asset == null) {
                LOG.warn("Vorteilsbereich {}: asset '{}' not found", node, imageKey);
                return;
            }
            String original = asset.getLink();
            imageFileReference = renditionLink(asset, RENDITION_PREFIX + variant, original);
            imageFileReference2x = renditionLink(asset, RENDITION_PREFIX + variant + "2x", imageFileReference);
            imageValid = !imageFileReference.isEmpty();

            boolean decorative = Boolean.parseBoolean(text(node, "imageDecorative"));
            imageRole = decorative ? "presentation" : "img";
            imageAltText = decorative ? "" : firstNonBlank(text(node, "imageAlt"), asset.getCaption(), asset.getTitle());
        } catch (RuntimeException e) {
            LOG.warn("Vorteilsbereich {}: cannot load asset '{}': {}", node, imageKey, e.getMessage());
            imageValid = false;
        }
    }

    /** Link of a named rendition (image variation of the site's theme); fallback when it is not defined. */
    private String renditionLink(Asset asset, String renditionName, String fallback) {
        try {
            AssetRendition rendition = damFunctions.getRendition(asset, renditionName);
            if (rendition != null && rendition.getLink() != null && !rendition.getLink().isBlank()) {
                return rendition.getLink();
            }
        } catch (RuntimeException e) {
            LOG.debug("Rendition '{}' not available: {}", renditionName, e.getMessage());
        }
        return fallback == null ? "" : fallback;
    }

    // ---------- getters used by vorteilsbereich.ftl (names as in the AEM model / HTL) ----------

    public String getHeadline1() { return headline1; }
    public String getText1() { return text1; }
    public String getHeadline2() { return headline2; }
    public String getText2() { return text2; }
    public String getHeadline3() { return headline3; }
    public String getText3() { return text3; }

    public String getVariant() { return variant; }

    /** Adobe Target mbox id from the personalisation tab ({@code anchorModel.mboxId} in AEM). */
    public String getMboxId() { return mboxId; }
    public boolean hasMboxId() { return !mboxId.isEmpty(); }

    /** {@code model.image.valid} */
    public boolean isImageValid() { return imageValid; }
    /** {@code model.image.role}: "img", or "presentation" for decorative images */
    public String getImageRole() { return imageRole; }
    /** {@code model.image.altText} */
    public String getImageAltText() { return imageAltText; }
    public String getImageFileReference() { return imageFileReference; }
    public String getImageFileReference2x() { return imageFileReference2x; }

    public boolean isEmpty() {
        return headline1.isEmpty() || headline2.isEmpty();
    }

    // ---------- helpers ----------

    private static String text(Node node, String name) {
        String v = PropertyUtil.getString(node, name, "");
        return v == null ? "" : v.trim();
    }

    private static String firstNonBlank(String... values) {
        for (String v : values) {
            if (v != null && !v.isBlank()) {
                return v.trim();
            }
        }
        return "";
    }
}
