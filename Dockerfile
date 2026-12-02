# Magnolia 6.4 CE on Tomcat 10.1 / Java 21 for Amazon Lightsail.
# One image for author and public; the role is set at runtime (MGNL_ROLE).
# Build on Apple Silicon with:  docker build --platform linux/amd64 -t magnolia-lightsail:<tag> .

# ---------- 1. Build the WAR ----------
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /src
# poms first, so the dependency download is cached between builds
COPY magnolia-project/pom.xml ./pom.xml
COPY magnolia-project/workshop-module/pom.xml ./workshop-module/pom.xml
COPY magnolia-project/workshop-webapp/pom.xml ./workshop-webapp/pom.xml
RUN mvn -B -q -pl workshop-webapp -am dependency:go-offline || true
COPY magnolia-project/ ./
RUN mvn -B package -DskipTests

# ---------- 2. Runtime ----------
FROM tomcat:10.1-jre21
ARG PG_JDBC_VERSION=42.7.4

RUN apt-get update \
 && apt-get install -y --no-install-recommends unzip perl curl \
 && rm -rf /var/lib/apt/lists/* \
 && rm -rf /usr/local/tomcat/webapps/* \
 && curl -fsSL -o /usr/local/tomcat/lib/postgresql.jar \
      "https://repo1.maven.org/maven2/org/postgresql/postgresql/${PG_JDBC_VERSION}/postgresql-${PG_JDBC_VERSION}.jar"

# Exploded webapp, so it can be patched at build time and at startup
COPY --from=build /src/workshop-webapp/target/ROOT.war /tmp/ROOT.war
RUN mkdir -p /usr/local/tomcat/webapps/ROOT \
 && cd /usr/local/tomcat/webapps/ROOT \
 && unzip -q /tmp/ROOT.war \
 && rm /tmp/ROOT.war

# PostgreSQL via JNDI + DbDataStore, Magnolia paths under /magnolia
COPY docker/patch-webapp.sh /tmp/patch-webapp.sh
RUN sh /tmp/patch-webapp.sh /usr/local/tomcat/webapps/ROOT && rm /tmp/patch-webapp.sh

COPY docker/ROOT.xml /usr/local/tomcat/conf/Catalina/localhost/ROOT.xml
COPY docker/setenv.sh /usr/local/tomcat/bin/setenv.sh
# Plain Tomcat page for load balancer health checks (bypasses Magnolia)
COPY docker/health/ /usr/local/tomcat/webapps/health/

RUN chmod +x /usr/local/tomcat/bin/setenv.sh && mkdir -p /magnolia /opt/magnolia-lib
VOLUME /magnolia
EXPOSE 8080
CMD ["catalina.sh", "run"]
