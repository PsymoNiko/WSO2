ARG MI_VERSION=4.7.0
FROM wso2/wso2mi:${MI_VERSION}

ARG MI_VERSION
ARG MI_HOME=/home/wso2carbon/wso2mi-${MI_VERSION}

COPY --chown=10802:10802 artifacts/ ${MI_HOME}/repository/deployment/server/
COPY --chown=10802:10802 lib/ ${MI_HOME}/lib/
