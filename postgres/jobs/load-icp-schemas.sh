#!/bin/bash
set -Eeuo pipefail

MAIN_SCHEMA=/icp-dbscripts/postgresql_init.sql
CREDENTIALS_SCHEMA=/icp-dbscripts/credentials_postgresql_init.sql
for schema in "$MAIN_SCHEMA" "$CREDENTIALS_SCHEMA"; do
    if [[ ! -r "$schema" || ! -s "$schema" ]]; then
        echo "Required ICP schema script is missing: $schema (see icp/dbscripts/README.md)" >&2
        exit 1
    fi
done

ICP_DB_PASSWORD="$(tr -d '\r\n' < /run/secrets/icp-db-password)"
POSTGRES_PASSWORD="$(tr -d '\r\n' < /run/secrets/postgres-superuser-password)"
export PGPASSWORD="$POSTGRES_PASSWORD"

apply_schema() {
    local name="$1"
    local database="$2"
    local file="$3"
    local applied

    applied="$(psql --no-align --tuples-only --set ON_ERROR_STOP=1 \
        --host=postgres --username=postgres --dbname=postgres \
        --command="SELECT EXISTS (SELECT 1 FROM compose_schema_history WHERE name = '${name}')")"
    if [[ "$applied" == "t" ]]; then
        echo "ICP schema already applied: $name"
        return
    fi

    PGPASSWORD="$ICP_DB_PASSWORD" psql --set ON_ERROR_STOP=1 --host=postgres \
        --username=icp_user --dbname="$database" --file="$file"
    PGPASSWORD="$POSTGRES_PASSWORD" psql --set ON_ERROR_STOP=1 --host=postgres \
        --username=postgres --dbname=postgres \
        --command="INSERT INTO compose_schema_history (name) VALUES ('${name}') ON CONFLICT (name) DO NOTHING"
}

apply_schema icp_main icp_database "$MAIN_SCHEMA"
apply_schema icp_credentials credentials_db "$CREDENTIALS_SCHEMA"
