#!/bin/bash
set -Eeuo pipefail

read_hex_secret() {
    local secret_file="$1"
    local value
    if [[ ! -r "$secret_file" || ! -s "$secret_file" ]]; then
        echo "Required database secret is missing or empty: $secret_file" >&2
        exit 1
    fi
    value="$(tr -d '\r\n' < "$secret_file")"
    if [[ ! "$value" =~ ^[[:xdigit:]]{64,}$ ]]; then
        echo "Database passwords must be 64 or more hexadecimal characters: $secret_file" >&2
        exit 1
    fi
    printf '%s' "$value"
}

ICP_DB_PASSWORD="$(read_hex_secret /run/secrets/icp-db-password)"
BUSINESS_DB_PASSWORD="$(read_hex_secret /run/secrets/business-db-password)"
MI_COORDINATION_DB_PASSWORD="$(read_hex_secret /run/secrets/mi-coordination-db-password)"

psql --set ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<SQL
CREATE ROLE icp_user LOGIN PASSWORD '${ICP_DB_PASSWORD}';
CREATE DATABASE icp_database OWNER icp_user;
CREATE DATABASE credentials_db OWNER icp_user;
CREATE ROLE mi_business_user LOGIN PASSWORD '${BUSINESS_DB_PASSWORD}';
CREATE DATABASE business_database OWNER mi_business_user;
CREATE ROLE mi_coordination_user LOGIN PASSWORD '${MI_COORDINATION_DB_PASSWORD}';
CREATE DATABASE mi_coordination OWNER mi_coordination_user;
CREATE TABLE compose_schema_history (
    name text PRIMARY KEY,
    applied_at timestamptz NOT NULL DEFAULT now()
);
SQL
