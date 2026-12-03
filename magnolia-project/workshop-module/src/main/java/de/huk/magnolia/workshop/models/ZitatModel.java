package de.huk.magnolia.workshop.models;

import info.magnolia.context.MgnlContext;
import info.magnolia.dam.api.Asset;
import info.magnolia.dam.api.AssetRendition;
import info.magnolia.dam.templating.functions.DamTemplatingFunctions;
import info.magnolia.jcr.util.PropertyUtil;
import info.magnolia.link.LinkUtil;
import info.magnolia.objectfactory.Components;
import info.magnolia.rendering.model.RenderingModel;
import info.magnolia.rendering.model.RenderingModelImpl;
import info.magnolia.rendering.template.RenderableDefinition;

import javax.jcr.Node;
import javax.jcr.Session;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Model of the "Zitat" component (workshop:components/zitat).
 *
 * <p>Port of the AEM Sling Model {@code de.huk.cq.internet.hukde.components.content.models.v3.ZitatModel}:
 * <ul>
 *   <li>headline, zitat, authorName, authorPosition, variant ({@code @HukdeValueMapValueText}) -> trimmed strings</li>
 *   <li>{@code background} JSON {@code {backgroundColor:"...", polygonColor:"..."}} with the same {@code @Default},
 *       parsed into {@link #getBackgroundColor()} / {@link #getPolygonColor()}</li>
 *   <li>{@code Link} from the link include -> {@link Link} built from the dialog fields
 *       linkPage / linkUrl / linkText / linkNewWindow / linkWhiteOnDark</li>
 *   <li>{@code Image} from {@code ./image} + renditions zitatV3S, zitatV3S2x, zitatV3M, zitatV3M2x
 *       -> DAM asset + Magnolia renditions of the same names (fallback: original image)</li>
 *   <li>{@code isEmpty()}: no zitat</li>
 * </ul>
 */
public class ZitatModel extends RenderingModelImpl<RenderableDefinition> {

    private static final Logger LOG = LoggerFactory.getLogger(ZitatModel.class);

    public static final String VARIANT_SPRECHBLASE = "SPRECHBLASE";
    public static final String VARIANT_EXPERTEN_TIPP = "EXPERTEN_TIPP";

    /** Same default as the AEM model's {@code @Default} on {@code background}. */
    static final String DEFAULT_BACKGROUND =
            "{backgroundColor:\"s:bg-neutral-subdued\", polygonColor:\"var(--color-background-neutral-subdued)\"}";

    /** CSS class for "white link on dark background" - adjust to the class the HUK Link class returns. */
    static final String WHITE_LINK_ON_DARK_CLASS = "s:text-white";

    private final DamTemplatingFunctions damFunctions;

    private String headline = "";
    private String zitat = "";
    private String authorName = "";
    private String authorPosition = "";
    private String background = DEFAULT_BACKGROUND;
    private String backgroundColor = "";
    private String polygonColor = "";
    private String variant = "";
    private Link link = Link.INVALID;
    private Image image = Image.INVALID;

    public ZitatModel(Node content, RenderableDefinition definition, RenderingModel<?> parent) {
        super(content, definition, parent);
        this.damFunctions = Components.getComponent(DamTemplatingFunctions.class);
    }

    @Override
    public String execute() {
        Node node = getNode();

        headline = text(node, "headline");
        zitat = text(node, "zitat");
        authorName = text(node, "authorName");
        authorPosition = text(node, "authorPosition");
        variant = text(node, "variant");

        // like the AEM init(): parse the background JSON
        String bg = text(node, "background");
        background = bg.isEmpty() ? DEFAULT_BACKGROUND : bg;
        backgroundColor = nullToEmpty(LenientJson.value(background, "backgroundColor"));
        polygonColor = nullToEmpty(LenientJson.value(background, "polygonColor"));
        if (backgroundColor.isEmpty() && polygonColor.isEmpty()) {
            LOG.error("Could not parse background json '{}' of {}", background, node);
        }

        link = buildLink(node);
        image = buildImage(node);
        return super.execute();
    }

    // ---------- link (counterpart of the HUK Link class) ----------

    private Link buildLink(Node node) {
        String page = text(node, "linkPage");
        String url = text(node, "linkUrl");
        String linkText = text(node, "linkText");
        boolean newWindow = Boolean.parseBoolean(text(node, "linkNewWindow"));
        boolean whiteOnDark = Boolean.parseBoolean(text(node, "linkWhiteOnDark"));
        boolean configured = !page.isEmpty() || !url.isEmpty();

        String href = "";
        if (!page.isEmpty()) {
            href = pageHref(page);
        } else if (!url.isEmpty()) {
            href = url;
        }
        if (href.isEmpty()) {
            return configured ? Link.invalid(true) : Link.INVALID;
        }
        String text = linkText.isEmpty() ? href : linkText;
        return new Link(true, true, href, text, text,
                newWindow ? "_blank" : "_self",
                whiteOnDark ? WHITE_LINK_ON_DARK_CLASS : "");
    }

    /** Page link field stores an identifier (or a path); resolve it to a public URL. */
    private String pageHref(String value) {
        try {
            Session session = MgnlContext.getJCRSession("website");
            Node target = value.startsWith("/") ? session.getNode(value) : session.getNodeByIdentifier(value);
            return LinkUtil.createLink(target);
        } catch (Exception e) {
            LOG.warn("Zitat {}: cannot resolve link target '{}': {}", getNode(), value, e.getMessage());
            return "";
        }
    }

    // ---------- image (counterpart of the HUK Image class + ImageUtils) ----------

    private Image buildImage(Node node) {
        String imageKey = text(node, "image");
        if (imageKey.isEmpty()) {
            return Image.INVALID;
        }
        try {
            Asset asset = damFunctions.getAsset(imageKey);
            if (asset == null) {
                LOG.warn("Zitat {}: asset '{}' not found", node, imageKey);
                return Image.INVALID;
            }
            String original = asset.getLink();
            String alt = firstNonBlank(text(node, "imageAlt"), asset.getCaption(), asset.getTitle(), authorName);
            String s = renditionLink(asset, "zitatV3S", original);
            String m = renditionLink(asset, "zitatV3M", original);
            return new Image(!original.isBlank(), alt,
                    s, renditionLink(asset, "zitatV3S2x", s),
                    m, renditionLink(asset, "zitatV3M2x", m));
        } catch (RuntimeException e) {
            LOG.warn("Zitat {}: cannot load asset '{}': {}", node, imageKey, e.getMessage());
            return Image.INVALID;
        }
    }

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

    // ---------- getters used by zitat.ftl (names as in the AEM model / HTL) ----------

    public String getHeadline() { return headline; }
    public boolean hasHeadline() { return !headline.isEmpty(); }
    public String getZitat() { return zitat; }
    public String getAuthorName() { return authorName; }
    public String getAuthorPosition() { return authorPosition; }
    public String getBackground() { return background; }
    public String getBackgroundColor() { return backgroundColor; }
    public String getPolygonColor() { return polygonColor; }
    public String getVariant() { return variant; }
    public Link getLink() { return link; }
    public Image getImage() { return image; }

    public String getImageFileReferenceS() { return image.getFileReferenceS(); }
    public String getImageFileReferenceS2x() { return image.getFileReferenceS2x(); }
    public String getImageFileReferenceM() { return image.getFileReferenceM(); }
    public String getImageFileReferenceM2x() { return image.getFileReferenceM2x(); }

    public boolean isEmpty() {
        return zitat.isEmpty();
    }

    // ---------- value objects (like de.huk.aem.internet.common.link.Link / media.Image) ----------

    /** Link as used in the HTL: valid, href, text, ariaLabel, target, whiteLinkOnDark. */
    public static final class Link {
        static final Link INVALID = new Link(false, false, "", "", "", "", "");

        private final boolean configured;
        private final boolean valid;
        private final String href;
        private final String text;
        private final String ariaLabel;
        private final String target;
        private final String whiteLinkOnDark;

        Link(boolean configured, boolean valid, String href, String text, String ariaLabel, String target,
             String whiteLinkOnDark) {
            this.configured = configured;
            this.valid = valid;
            this.href = href;
            this.text = text;
            this.ariaLabel = ariaLabel;
            this.target = target;
            this.whiteLinkOnDark = whiteLinkOnDark;
        }

        static Link invalid(boolean configured) {
            return new Link(configured, false, "", "", "", "", "");
        }

        /** An editor entered a link target, but it cannot be resolved (for the edit-mode hint). */
        public boolean isConfigured() { return configured; }
        public boolean isValid() { return valid; }
        public String getHref() { return href; }
        public String getText() { return text; }
        public String getAriaLabel() { return ariaLabel; }
        public String getTarget() { return target; }
        public String getWhiteLinkOnDark() { return whiteLinkOnDark; }
    }

    /** Image as used in the HTL: isValid, altText and the scaled file references. */
    public static final class Image {
        static final Image INVALID = new Image(false, "", "", "", "", "");

        private final boolean valid;
        private final String altText;
        private final String fileReferenceS;
        private final String fileReferenceS2x;
        private final String fileReferenceM;
        private final String fileReferenceM2x;

        Image(boolean valid, String altText, String s, String s2x, String m, String m2x) {
            this.valid = valid;
            this.altText = altText;
            this.fileReferenceS = s;
            this.fileReferenceS2x = s2x;
            this.fileReferenceM = m;
            this.fileReferenceM2x = m2x;
        }

        public boolean isValid() { return valid; }
        public String getAltText() { return altText; }
        public String getFileReferenceS() { return fileReferenceS; }
        public String getFileReferenceS2x() { return fileReferenceS2x; }
        public String getFileReferenceM() { return fileReferenceM; }
        public String getFileReferenceM2x() { return fileReferenceM2x; }
    }

    // ---------- helpers ----------

    private static String text(Node node, String name) {
        String v = PropertyUtil.getString(node, name, "");
        return v == null ? "" : v.trim();
    }

    private static String nullToEmpty(String s) {
        return s == null ? "" : s;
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
