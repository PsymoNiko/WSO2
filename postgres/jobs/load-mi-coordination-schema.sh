#!/bin/bash
set -Eeuo pipefail

SCHEMA=/mi-dbscripts/postgresql_cluster.sql
if [[ ! -r "$SCHEMA" || ! -s "$SCHEMA" ]]; then
    echo "Required MI cluster coordination schema is missing: $SCHEMA (see mi/dbscripts/README.md)" >&2
    exit 1
fi

MI_DB_PASSWORD="$(tr -d '\r\n' < /run/secrets/mi-coordination-db-password)"
POSTGRES_PASSWORD="$(tr -d '\r\n' < /run/secrets/postgres-superuser-password)"
export PGPASSWORD="$POSTGRES_PASSWORD"

applied="$(psql --no-align --tuples-only --set ON_ERROR_STOP=1 \
    --host=postgres --username=postgres --dbname=postgres \
    --command="SELECT EXISTS (SELECT 1 FROM compose_schema_history WHERE name = 'mi_coordination')")"
if [[ "$applied" == "t" ]]; then
    echo "MI coordination schema already applied"
    exit 0
fi

PGPASSWORD="$MI_DB_PASSWORD" psql --set ON_ERROR_STOP=1 --host=postgres \
    --username=mi_coordination_user --dbname=mi_coordination --file="$SCHEMA"
psql --set ON_ERROR_STOP=1 --host=postgres --username=postgres --dbname=postgres \
    --command="INSERT INTO compose_schema_history (name) VALUES ('mi_coordination') ON CONFLICT (name) DO NOTHING"
