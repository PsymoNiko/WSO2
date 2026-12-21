#!/bin/bash
set -Eeuo pipefail

MI_HOME="${WSO2_SERVER_HOME:?WSO2_SERVER_HOME is missing}"
CONFIG="$MI_HOME/conf/deployment.toml"
BASE_CONFIG=/tmp/wso2-deployment.toml.base

if [[ ! -f "$BASE_CONFIG" ]]; then
    cp "$CONFIG" "$BASE_CONFIG"
fi
cp "$BASE_CONFIG" "$CONFIG"

if [[ -n "${ICP_RUNTIME_SECRET:-}" ]]; then
    if [[ ! "$ICP_RUNTIME_SECRET" =~ ^[A-Za-z0-9._~+/=-]+$ ]]; then
        echo "ICP_RUNTIME_SECRET contains characters unsupported by this local configuration." >&2
        exit 1
    fi

    for setting in ICP_ENVIRONMENT ICP_PROJECT ICP_INTEGRATION ICP_RUNTIME; do
        if [[ ! "${!setting}" =~ ^[A-Za-z0-9._-]+$ ]]; then
            echo "$setting contains characters unsupported by this local configuration." >&2
            exit 1
        fi
    done

    cat >> "$CONFIG" <<EOF

[icp_config]
enabled = true
environment = "${ICP_ENVIRONMENT}"
project = "${ICP_PROJECT}"
integration = "${ICP_INTEGRATION}"
runtime = "${ICP_RUNTIME}"
secret = "${ICP_RUNTIME_SECRET}"
icp_url = "https://icp:9445"
heartbeat_interval = 10
ssl_verify = false
require_signed_commands = true
EOF
else
    echo "ICP_RUNTIME_SECRET is empty; MI will start without registering with ICP."
fi

exec /home/wso2carbon/docker-entrypoint.sh "$@"
