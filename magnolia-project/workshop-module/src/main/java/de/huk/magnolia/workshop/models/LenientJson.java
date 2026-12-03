package de.huk.magnolia.workshop.models;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Reads string values from the small, flat JSON objects that HUK components store in a single property
 * (e.g. {@code icon} of Hinweis, {@code background} of Zitat).
 *
 * <p>Accepts strict JSON ({@code {"key":"value"}}) and the lenient form used in AEM defaults and
 * dialog option values ({@code {key:"value"}}), like Gson in lenient mode did in the AEM models.
 */
public final class LenientJson {

    private LenientJson() {
    }

    /** Value of {@code key}, or {@code null} if the key is missing or the input is not such an object. */
    public static String value(String json, String key) {
        if (json == null || key == null) {
            return null;
        }
        Matcher m = Pattern.compile("[{,]\\s*\"?" + Pattern.quote(key) + "\"?\\s*:\\s*\"([^\"]*)\"").matcher(json);
        return m.find() ? m.group(1).trim() : null;
    }
}
