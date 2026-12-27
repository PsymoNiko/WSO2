#!/bin/bash
set -euo pipefail

: "${DB_PASSWORD:?DB_PASSWORD is required}"
: "${ICP_SECRET:?ICP_SECRET is required}"

cat > Config.toml <<EOF
dbHost = "${DB_HOST:-mssql}"
dbPort = ${DB_PORT:-1433}
dbName = "${DB_NAME:-CompanyDB}"
dbUsername = "${DB_USERNAME:-customer_api_reader}"
dbPassword = "${DB_PASSWORD}"
apiKey = "${API_KEY:-replace-with-a-random-api-key}"
httpPort = ${HTTP_PORT:-8091}

[wso2.icp.runtime.bridge]
serverUrl = "${ICP_RUNTIME_URL:-https://wso2-icp-1:9445}"
secret = "${ICP_SECRET}"
enableSSL = ${ICP_ENABLE_SSL:-true}
runtime = "${ICP_RUNTIME:-ballerina-dev-01}"
environment = "${ICP_ENVIRONMENT:-dev}"
project = "${ICP_PROJECT:-sqlserver-integration}"
integration = "${ICP_INTEGRATION:-customers-api-ballerina}"
EOF

exec java -jar customer_api.jar
