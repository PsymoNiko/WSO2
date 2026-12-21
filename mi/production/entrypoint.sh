#!/bin/bash
set -euo pipefail

MI_HOME="${WSO2_SERVER_HOME:?WSO2_SERVER_HOME must be set by the WSO2 base image}"
umask 077

read_secret() {
    local secret_file="$1"
    if [[ ! -r "$secret_file" || ! -s "$secret_file" ]]; then
        echo "Required secret file is missing or empty: $secret_file" >&2
        exit 1
    fi
    tr -d '\r\n' < "$secret_file"
}

export ICP_RUNTIME_SECRET
ICP_RUNTIME_SECRET="$(read_secret "${ICP_RUNTIME_SECRET_FILE:?}")"
export MI_KEYSTORE_PASSWORD
MI_KEYSTORE_PASSWORD="$(read_secret "${MI_KEYSTORE_PASSWORD_FILE:?}")"
export MI_COORDINATION_DB_PASSWORD
MI_COORDINATION_DB_PASSWORD="$(read_secret "${MI_COORDINATION_DB_PASSWORD_FILE:?}")"

if [[ ! -r "${ICP_CA_CERT_FILE:?}" || ! -s "$ICP_CA_CERT_FILE" ]]; then
    echo "ICP CA certificate is missing or empty: $ICP_CA_CERT_FILE" >&2
    exit 1
fi

if ! compgen -G "$MI_HOME/lib/postgresql-*.jar" >/dev/null; then
    echo "PostgreSQL JDBC driver is missing from $MI_HOME/lib" >&2
    exit 1
fi

TRUSTSTORE="$MI_HOME/repository/resources/security/client-truststore.jks"
if "$JAVA_HOME/bin/keytool" -list -keystore "$TRUSTSTORE" -storepass wso2carbon -alias icp-runtime-ca >/dev/null 2>&1; then
    "$JAVA_HOME/bin/keytool" -delete -keystore "$TRUSTSTORE" -storepass wso2carbon -alias icp-runtime-ca
fi
"$JAVA_HOME/bin/keytool" -importcert -noprompt -trustcacerts \
    -alias icp-runtime-ca \
    -file "$ICP_CA_CERT_FILE" \
    -keystore "$TRUSTSTORE" \
    -storepass wso2carbon

envsubst '${MI_NODE_NAME} ${MI_RUNTIME_NAME} ${MI_ICP_ENVIRONMENT} ${MI_ICP_PROJECT} ${MI_ICP_INTEGRATION} ${ICP_RUNTIME_URL} ${ICP_RUNTIME_SECRET} ${MI_KEYSTORE_FILE} ${MI_KEYSTORE_PASSWORD} ${MI_KEYSTORE_ALIAS} ${MI_COORDINATION_DB_PASSWORD}' \
    < /opt/wso2/deployment.toml.template \
    > "$MI_HOME/conf/deployment.toml"

exec /home/wso2carbon/docker-entrypoint.sh "$@"
