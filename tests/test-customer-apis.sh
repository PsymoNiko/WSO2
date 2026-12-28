#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

API_KEY="$(awk -F= '/^CUSTOMER_API_KEY=/{print substr($0,index($0,"=")+1)}' .env)"
BALLERINA_BASE="${BALLERINA_BASE_URL:-http://127.0.0.1:8585/api/ballerina}"
MI_BASE="${MI_BASE_URL:-http://127.0.0.1:8585/api/mi}"

echo "Testing Ballerina list..."
curl --fail --silent --show-error -H "X-API-Key: $API_KEY" \
  "$BALLERINA_BASE/customers?page=1&page_size=20" >/tmp/ballerina-list.json

echo "Testing Ballerina ID..."
curl --fail --silent --show-error -H "X-API-Key: $API_KEY" \
  "$BALLERINA_BASE/customers/1" >/tmp/ballerina-id.json

echo "Testing Ballerina missing ID..."
status="$(curl --silent --output /tmp/ballerina-missing.json --write-out '%{http_code}' \
  -H "X-API-Key: $API_KEY" "$BALLERINA_BASE/customers/999999")"
test "$status" = "404"

echo "Testing MI list..."
curl --fail --silent --show-error -H 'Accept: application/json' \
  -H "X-API-Key: $API_KEY" \
  "$MI_BASE/customers?offset=0&pageSize=20" >/tmp/mi-list.json

echo "Testing MI ID..."
curl --fail --silent --show-error -H 'Accept: application/json' \
  -H "X-API-Key: $API_KEY" \
  "$MI_BASE/customers/1" >/tmp/mi-id.json

echo "Testing MI rejects missing API key..."
status="$(curl --silent --output /tmp/mi-unauthorized.json --write-out '%{http_code}' \
  "$MI_BASE/customers/1")"
test "$status" = "401"

python3 - <<'PY'
import json
for path in ('/tmp/ballerina-list.json', '/tmp/ballerina-id.json',
             '/tmp/ballerina-missing.json', '/tmp/mi-list.json', '/tmp/mi-id.json',
             '/tmp/mi-unauthorized.json'):
    with open(path) as f:
        json.load(f)
print('All customer API smoke tests returned valid JSON.')
PY
