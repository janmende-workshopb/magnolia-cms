#!/bin/sh
# Tomcat setenv.sh: turns container environment into Magnolia/JVM settings.
#
# Required env:  MGNL_ROLE (author|public), DB_URL, DB_USER, DB_PASSWORD
# Optional env:  HEAP (default 4g), MGNL_KEY_LOCATION (publishing key pair file),
#                MGNL_SUPERUSER_PASSWORD (Magnolia 6.4 has no default superuser password; without it the
#                instance shows the interactive setup form and answers 503 until someone fills it in),
#                RECEIVERS (author only), e.g.
#                RECEIVERS="public1=http://172.26.1.10:8080,public2=http://172.26.2.20:8080"

: "${MGNL_ROLE:?MGNL_ROLE must be author or public}"
: "${DB_URL:?DB_URL is required}"
: "${DB_USER:?DB_USER is required}"
: "${DB_PASSWORD:?DB_PASSWORD is required}"
HEAP="${HEAP:-4g}"

MGNL_HOME=/magnolia
PROPS="$CATALINA_HOME/webapps/ROOT/WEB-INF/config/default/magnolia.properties"

mkdir -p "$MGNL_HOME/repositories" "$MGNL_HOME/logs" "$MGNL_HOME/light-modules"

# --- role-specific Magnolia properties (rewritten on every start) ---
if [ "$MGNL_ROLE" = "author" ]; then IS_AUTHOR=true; else IS_AUTHOR=false; fi
sed -i '/^# >>> lightsail (runtime)/,/^# <<< lightsail (runtime)/d' "$PROPS"
cat >> "$PROPS" <<EOF
# >>> lightsail (runtime)
magnolia.bootstrap.authorInstance=$IS_AUTHOR
${MGNL_KEY_LOCATION:+magnolia.author.key.location=$MGNL_KEY_LOCATION}
# <<< lightsail (runtime)
EOF

# --- public: no AdminCentral for visitors ---
# Requests via the Lightsail load balancer carry X-Forwarded-For; publishing calls
# from the author (private IP, direct) do not, so they still reach /.magnolia/*.
REWRITE="$CATALINA_HOME/webapps/ROOT/WEB-INF/rewrite.config"
if [ "$MGNL_ROLE" = "public" ]; then
  cat > "$REWRITE" <<'EOF'
RewriteCond %{HTTP:X-Forwarded-For} ^.+$
RewriteRule ^/\.magnolia(/.*)?$ - [F]
EOF
else
  : > "$REWRITE"
fi

# --- author: publishing receivers (Magnolia 6.3+: MicroProfile Config, not JCR) ---
# RECEIVERS="public1=http://host:8080,public2=http://host2:8080" becomes
#   -Dmagnolia.publishing.receivers[0].name=public1 -Dmagnolia.publishing.receivers[0].url=http://host:8080 ...
# (system properties are a MicroProfile Config source)
RECEIVER_OPTS=""
if [ "$MGNL_ROLE" = "author" ] && [ -n "${RECEIVERS:-}" ]; then
  i=0
  for r in $(echo "$RECEIVERS" | tr ',' ' '); do
    name="${r%%=*}"; url="${r#*=}"
    [ -n "$name" ] && [ -n "$url" ] || continue
    RECEIVER_OPTS="$RECEIVER_OPTS -Dmagnolia.publishing.receivers[$i].name=$name -Dmagnolia.publishing.receivers[$i].url=$url"
    i=$((i + 1))
  done
fi
# remove the light-module decoration written by older versions of this script (ignored by 6.3+)
rm -rf "$MGNL_HOME/light-modules/lightsail-config" 2>/dev/null || true

# --- superuser bootstrap: password from the environment (no interactive setup form needed) ---
SUPERUSER_OPTS=""
if [ -n "${MGNL_SUPERUSER_PASSWORD:-}" ]; then
  SUPERUSER_OPTS="-Dmagnolia.superuser.bootstrap.password=$MGNL_SUPERUSER_PASSWORD"
fi

CATALINA_OPTS="$CATALINA_OPTS \
 -Xms$HEAP -Xmx$HEAP -XX:+UseG1GC -XX:+ExitOnOutOfMemoryError \
 -Djava.awt.headless=true -Dfile.encoding=UTF-8 \
 -Dmagnolia.bootstrap.authorInstance=$IS_AUTHOR \
 -Ddb.url=$DB_URL -Ddb.user=$DB_USER -Ddb.password=$DB_PASSWORD \
 $RECEIVER_OPTS $SUPERUSER_OPTS"
export CATALINA_OPTS
