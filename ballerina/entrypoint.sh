#!/bin/bash
set -euo pipefail

test -n "${DB_PASSWORD:-}" || { echo "DB_PASSWORD is required" >&2; exit 1; }

cat > Config.toml <<EOF
dbHost = "${DB_HOST:-mssql}"
dbPort = ${DB_PORT:-1433}
dbName = "${DB_NAME:-CompanyDB}"
dbUsername = "${DB_USERNAME:-customer_api_reader}"
dbPassword = "${DB_PASSWORD}"
apiKey = "${API_KEY:-replace-with-a-random-api-key}"
httpPort = ${HTTP_PORT:-8091}
EOF

exec java -jar customer_api.jar
