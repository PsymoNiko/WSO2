#!/bin/bash
set -euo pipefail

read_secret() {
    local secret_file="$1"
    if [[ ! -r "$secret_file" || ! -s "$secret_file" ]]; then
        echo "Required secret file is missing or empty: $secret_file" >&2
        exit 1
    fi
    tr -d '\r\n' < "$secret_file"
}

export ICP_DB_PASSWORD
ICP_DB_PASSWORD="$(read_secret "${ICP_DB_PASSWORD_FILE:?}")"
export ICP_JWT_HMAC_SECRET
ICP_JWT_HMAC_SECRET="$(read_secret "${ICP_JWT_HMAC_SECRET_FILE:?}")"
export ICP_KEYSTORE_PASSWORD
ICP_KEYSTORE_PASSWORD="$(read_secret "${ICP_KEYSTORE_PASSWORD_FILE:?}")"
export ICP_TRUSTSTORE_PASSWORD
ICP_TRUSTSTORE_PASSWORD="$(read_secret "${ICP_TRUSTSTORE_PASSWORD_FILE:?}")"

if [[ ${#ICP_JWT_HMAC_SECRET} -lt 32 ]]; then
    echo "ICP JWT HMAC secret must contain at least 32 characters" >&2
    exit 1
fi

ICP_HOME="${PWD:?ICP_HOME must be the current working directory}"
umask 077
envsubst '${ICP_DB_PASSWORD} ${ICP_JWT_HMAC_SECRET} ${ICP_KEYSTORE_PASSWORD} ${ICP_TRUSTSTORE_PASSWORD} ${ICP_FQDN}' \
    < "$ICP_HOME/conf/deployment.toml.template" \
    > "$ICP_HOME/conf/deployment.toml"

exec "$ICP_HOME/bin/icp.sh"
