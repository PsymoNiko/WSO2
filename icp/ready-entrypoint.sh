#!/bin/bash
set -Eeuo pipefail

ICP_HOME="${WSO2_SERVER_HOME:?WSO2_SERVER_HOME is missing}"
CONFIG="$ICP_HOME/conf/deployment.toml"
PUBLIC_BASE_URL="${ICP_PUBLIC_BASE_URL:-https://localhost:8443}"

if [[ ! "$PUBLIC_BASE_URL" =~ ^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?$ ]]; then
    echo "ICP_PUBLIC_BASE_URL must be an HTTPS URL with a hostname or IPv4 address and optional port." >&2
    exit 1
fi

if grep -qE '^[[:space:]]*#?[[:space:]]*publicBaseUrl[[:space:]]*=' "$CONFIG"; then
    sed -i -E "s|^[[:space:]]*#?[[:space:]]*publicBaseUrl[[:space:]]*=.*$|publicBaseUrl = \"${PUBLIC_BASE_URL}\"|" "$CONFIG"
else
    printf '\npublicBaseUrl = "%s"\n' "$PUBLIC_BASE_URL" >> "$CONFIG"
fi

exec /home/wso2carbon/docker-entrypoint.sh "$@"
