ARG ICP_VERSION=5.1.0
FROM eclipse-temurin:25-jre-jammy

ARG ICP_VERSION
ARG ICP_HOME=/opt/wso2-integration-control-plane-${ICP_VERSION}

USER root
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends curl gettext-base unzip \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 icp \
    && useradd --system --uid 10001 --gid icp --home-dir /opt/icp --no-create-home icp

COPY dist/wso2-integration-control-plane-${ICP_VERSION}.zip /tmp/icp.zip
RUN unzip -q /tmp/icp.zip -d /opt \
    && rm /tmp/icp.zip \
    && test -x "${ICP_HOME}/bin/icp.sh"

COPY conf/deployment.toml.template ${ICP_HOME}/conf/deployment.toml.template
COPY entrypoint.sh /opt/icp-entrypoint.sh
RUN chown -R icp:icp "${ICP_HOME}" /opt/icp-entrypoint.sh

USER 10001
WORKDIR ${ICP_HOME}
EXPOSE 9445 9446
ENTRYPOINT ["/bin/bash", "/opt/icp-entrypoint.sh"]
