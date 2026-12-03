package de.huk.magnolia.workshop.models;

import info.magnolia.jcr.util.PropertyUtil;
import info.magnolia.link.LinkException;
import info.magnolia.link.LinkUtil;
import info.magnolia.rendering.model.RenderingModel;
import info.magnolia.rendering.model.RenderingModelImpl;
import info.magnolia.rendering.template.RenderableDefinition;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

import javax.jcr.Node;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Model of the "Hinweis" component (workshop:components/hinweis).
 *
 * <p>Port of the AEM Sling Model {@code de.huk.cq.internet.hukde.components.content.models.v3.HinweisModel}:
 * <ul>
 *   <li>{@code @ValueMapValue} fields    -> read from the component node in {@link #execute()}</li>
 *   <li>{@code @PostConstruct init()}    -> {@link #execute()} (called by Magnolia before rendering)</li>
 *   <li>{@code icon} stays a JSON string {@code {"iconName":"report","iconVariant":"outlined"}},
 *       parsed into {@link #getIconName()} / {@link #getIconVariant()}</li>
 *   <li>{@code isEmpty()}               -> no text = component renders nothing</li>
 * </ul>
 */
public class HinweisModel extends RenderingModelImpl<RenderableDefinition> {

    private static final Logger LOG = LoggerFactory.getLogger(HinweisModel.class);

    /** Same default as the AEM model's {@code @Default}. */
    static final String DEFAULT_ICON = "{iconName:\"report\", iconVariant:\"outlined\"}";
    static final String DEFAULT_ICON_NAME = "report";
    static final String DEFAULT_ICON_VARIANT = "outlined";

    private String icon = DEFAULT_ICON;
    private String iconName;
    private String iconVariant;
    private String title = "";
    private String text = "";
    private String iconBackgroundColor = "";
    private String backgroundColor = "";

    public HinweisModel(Node content, RenderableDefinition definition, RenderingModel<?> parent) {
        super(content, definition, parent);
    }

    @Override
    public String execute() {
        Node node = getNode();

        icon = firstNonBlank(PropertyUtil.getString(node, "icon", ""), DEFAULT_ICON);
        title = trim(PropertyUtil.getString(node, "title", ""));
        text = resolveLinks(PropertyUtil.getString(node, "text", ""));
        iconBackgroundColor = trim(PropertyUtil.getString(node, "iconBackgroundColor", ""));
        backgroundColor = trim(PropertyUtil.getString(node, "backgroundColor", ""));

        // like the AEM init(): parse the icon JSON
        iconName = jsonValue(icon, "iconName");
        iconVariant = jsonValue(icon, "iconVariant");
        if (iconName == null) {
            LOG.error("Could not parse icon json '{}' of {}", icon, node);
            iconName = DEFAULT_ICON_NAME;
        }
        if (iconVariant == null) {
            iconVariant = DEFAULT_ICON_VARIANT;
        }
        return super.execute();
    }

    // ---------- getters used by hinweis.ftl (same names as in the AEM model) ----------

    public String getIconName() {
        return iconName;
    }

    public String getIconVariant() {
        return iconVariant;
    }

    public String getTitle() {
        return title;
    }

    public boolean hasTitle() {
        return !title.isEmpty();
    }

    /** Rich text with Magnolia's internal links resolved (counterpart of @HukdeValueMapValueRichtext). */
    public String getText() {
        return text;
    }

    public String getIconBackgroundColor() {
        return iconBackgroundColor;
    }

    public String getBackgroundColor() {
        return backgroundColor;
    }

    public boolean hasBackgroundColor() {
        return !backgroundColor.isEmpty();
    }

    public boolean isEmpty() {
        return text.isBlank();
    }

    // ---------- helpers ----------

    /**
     * Reads a string value from a flat JSON object. Accepts strict JSON ({"iconName":"report"})
     * and the lenient form of the AEM default ({iconName:"report"}), like Gson did.
     */
    static String jsonValue(String json, String key) {
        if (json == null) {
            return null;
        }
        Matcher m = Pattern.compile("[{,]\\s*\"?" + Pattern.quote(key) + "\"?\\s*:\\s*\"([^\"]*)\"").matcher(json);
        return m.find() ? m.group(1).trim() : null;
    }

    private static String resolveLinks(String richText) {
        if (richText == null || richText.isBlank()) {
            return "";
        }
        try {
            return LinkUtil.convertLinksFromUUIDPattern(richText);
        } catch (LinkException e) {
            LOG.warn("Cannot resolve links in rich text: {}", e.getMessage());
            return richText;
        }
    }

    private static String firstNonBlank(String... values) {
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
