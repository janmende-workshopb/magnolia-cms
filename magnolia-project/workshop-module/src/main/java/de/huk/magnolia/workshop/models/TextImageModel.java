package de.huk.magnolia.workshop.models;

import info.magnolia.dam.api.Asset;
import info.magnolia.dam.templating.functions.DamTemplatingFunctions;
import info.magnolia.jcr.util.PropertyUtil;
import info.magnolia.link.LinkException;
import info.magnolia.link.LinkUtil;
import info.magnolia.objectfactory.Components;
import info.magnolia.rendering.model.RenderingModel;
import info.magnolia.rendering.model.RenderingModelImpl;
import info.magnolia.rendering.template.RenderableDefinition;

import javax.jcr.Node;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Model of the "Text and image" component (workshop:components/text-image).
 *
 * <p>Comparable to an AEM Sling Model: the component definition references this class via
 * {@code modelClass}, Magnolia creates one instance per rendering, calls {@link #execute()}
 * (like {@code @PostConstruct}) and exposes it to the FreeMarker script as {@code model}.
 * The script only reads prepared values: {@code ${model.headline}}, {@code [#if model.hasImage()]}.
 */
public class TextImageModel extends RenderingModelImpl<RenderableDefinition> {

    private static final Logger log = LoggerFactory.getLogger(TextImageModel.class);

    static final String POSITION_LEFT = "left";
    static final String POSITION_RIGHT = "right";

    private final DamTemplatingFunctions damFunctions;

    private String headline = "";
    private String text = "";
    private String imageUrl;
    private String imageAlt = "";
    private String imagePosition = POSITION_RIGHT;

    public TextImageModel(Node content, RenderableDefinition definition, RenderingModel<?> parent) {
        super(content, definition, parent);
        // Looked up instead of constructor-injected, so no javax/jakarta @Inject dependency is needed.
        this.damFunctions = Components.getComponent(DamTemplatingFunctions.class);
    }

    @Override
    public String execute() {
        Node node = getNode();

        headline = trim(PropertyUtil.getString(node, "headline", ""));
        text = resolveLinks(PropertyUtil.getString(node, "text", ""));
        imagePosition = normalizePosition(PropertyUtil.getString(node, "imagePosition", POSITION_RIGHT));

        String imageKey = PropertyUtil.getString(node, "image", "");
        String caption = "";
        if (!imageKey.isBlank()) {
            try {
                Asset asset = damFunctions.getAsset(imageKey);
                if (asset != null) {
                    imageUrl = asset.getLink();
                    caption = trim(asset.getCaption());
                } else {
                    log.warn("Text and image {}: asset '{}' not found", node, imageKey);
                }
            } catch (RuntimeException e) {
                log.warn("Text and image {}: cannot load asset '{}': {}", node, imageKey, e.getMessage());
            }
        }
        imageAlt = firstNonBlank(PropertyUtil.getString(node, "imageAlt", ""), caption, headline);

        return super.execute();
    }

    // ---------- getters used by text-image.ftl ----------

    public String getHeadline() {
        return headline;
    }

    public boolean hasHeadline() {
        return !headline.isEmpty();
    }

    /** Rich text with Magnolia's internal links already turned into real URLs. */
    public String getText() {
        return text;
    }

    public boolean hasText() {
        return !text.isBlank();
    }

    public String getImageUrl() {
        return imageUrl;
    }

    public boolean hasImage() {
        return imageUrl != null && !imageUrl.isBlank();
    }

    public String getImageAlt() {
        return imageAlt;
    }

    /** "left" or "right". */
    public String getImagePosition() {
        return imagePosition;
    }

    /** CSS modifier class, e.g. "ws-text-image--left". */
    public String getCssClass() {
        return "ws-text-image--" + imagePosition;
    }

    // ---------- helpers ----------

    /** Same as cmsfn.decode(content).text: resolves ${link:{...}} patterns in rich text. */
    private static String resolveLinks(String richText) {
        if (richText == null || richText.isBlank()) {
            return "";
        }
        try {
            return LinkUtil.convertLinksFromUUIDPattern(richText);
        } catch (LinkException e) {
            log.warn("Cannot resolve links in rich text: {}", e.getMessage());
            return richText;
        }
    }

    static String normalizePosition(String value) {
        return POSITION_LEFT.equalsIgnoreCase(trim(value)) ? POSITION_LEFT : POSITION_RIGHT;
    }

    static String firstNonBlank(String... values) {
        for (String v : values) {
            if (v != null && !v.isBlank()) {
                return v.trim();
            }
        }
        return "";
    }

    private static String trim(String s) {
        return s == null ? "" : s.trim();
    }
}
