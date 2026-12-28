# Copilot instructions

## Repository state

This repository is a local WSO2 integration evaluation deployment. The main implementation is now:

- WSO2 Micro Integrator `4.7.0` customer API through Synapse artifacts
- Ballerina `2201.14.2` customer API for comparison
- Microsoft SQL Server `2022` as the shared business database
- Nginx for local routing
- WSO2 Integration Control Plane (ICP) `2.1.0` in the ready stack
- A separate, production-oriented Compose template with ICP `5.1.0`

Operational behavior is documented in `docs/docker-deployment.md` and `docs/production-deployment.md`; use `SQLSERVER-CUSTOMER-API.md` for the implemented customer APIs.

## Build, validate, and test

The primary validation is Docker Compose configuration, container health, and API smoke tests. There is no general unit-test or lint runner.

```sh
# Basic local MI + Nginx stack
cp .env.example .env
docker compose config
docker compose up --build -d
docker compose ps
docker compose logs -f mi nginx

# Ready MI + Ballerina + SQL Server + ICP stack
docker compose -f docker-compose-ready.yml config --quiet
docker compose -f docker-compose-ready.yml up --build -d
docker compose -f docker-compose-ready.yml ps
docker compose -f docker-compose-ready.yml logs -f mi icp nginx ballerina-customer
```

The ready stack is the default stack for the implemented customer APIs. It creates and persists its own `mssql_data` Docker volume and initializes `CompanyDB` plus the read-only SQL login automatically. Set the ignored `.env` values for SQL Server and runtime secrets; do not commit those values.

Useful readiness checks:

```sh
curl --fail http://127.0.0.1:8080/
docker compose exec mi curl --fail --silent http://localhost:9201/healthz
docker compose -f docker-compose-ready.yml exec icp \
  curl --insecure --fail --silent https://localhost:9446/
docker compose -f docker-compose-ready.yml exec ballerina-customer \
  bash -c '</dev/tcp/127.0.0.1/8091'
```

Run the customer API smoke suite:

```sh
./tests/test-customer-apis.sh
```

The script reads `CUSTOMER_API_KEY` from `.env`, tests both API implementations, and validates JSON responses and the missing-customer case. Override service URLs if needed:

```sh
BALLERINA_BASE_URL=http://127.0.0.1:8585/api/ballerina \
MI_BASE_URL=http://127.0.0.1:8585/api/mi \
./tests/test-customer-apis.sh
```

Build the Ballerina package directly when changing `ballerina/main.bal`:

```sh
cd ballerina
bal build
cd ..
```

There is no `bal test` suite in the checkout. For integration changes, build and start the Docker stack, inspect container health/logs, then run `./tests/test-customer-apis.sh`.

Validate the production-oriented template with the example environment:

```sh
docker compose -f docker-compose-prod.yml --env-file .env.prod.example config --quiet
docker compose -f docker-compose-prod.yml --env-file .env.prod \
  --profile integration --profile observability up --build -d
docker compose -f docker-compose-prod.yml --env-file .env.prod ps
docker compose -f docker-compose-prod.yml --env-file .env.prod \
  logs -f mi-01 mi-02 icp nginx
```

The production stack is not turnkey. It requires `.env.prod`, `icp/dist/` vendor files, vendor database scripts, `mi/dbscripts/postgresql_cluster.sql`, secret files, and TLS material described in `docs/production-deployment.md`. GitLab CI validates that Compose model and builds `mi/Dockerfile.prod` when MI or production Compose files change.

## Architecture

The ready Compose stack separates the implementations at the reverse proxy:

```text
Nginx :80
  /api/ballerina -> Ballerina customer API :8091 -> SQL Server
  /api/mi        -> MI CustomerDataService/CustomerMIAPI -> SQL Server
  /              -> MI :8290
Nginx :443 -> ICP :9446
ICP :9445  <- MI heartbeat and BI runtime heartbeat
```

The MI customer implementation is split between Synapse API and Data Service artifacts:

- `mi/artifacts/apis/CustomersMIAPI.xml` provides `/api/mi` routing and API-key filtering.
- `mi/artifacts/dataservices/CustomersDataService.dbs` owns SQL Server JDBC and customer queries.
- `mi/Dockerfile` copies artifacts and JDBC libraries into the version-specific MI installation. Rebuild the MI image after any artifact or library change.
- `mi/ready/entrypoint.sh` restores the base MI configuration, replaces runtime placeholders, and appends the ICP runtime block before starting MI.

The Ballerina implementation is in `ballerina/main.bal`. `ballerina/entrypoint.sh` generates `Config.toml` from environment variables before starting the jar; `ballerina/Dockerfile` builds it with Ballerina `2201.14.2` and runs it as an unprivileged Java process.

SQL Server initialization files are in `sqlserver/`. `setup-companydb.sql` creates `CompanyDB` and seed data; `create-readonly-login.sql` configures the read-only login using SQLCMD variables.

The ready stack is a development/evaluation topology. It uses loopback HTTP/Nginx plus self-signed ICP HTTPS. Production Compose uses private networks, Docker secrets, PostgreSQL, TLS, two distinct MI runtimes, and optional Kafka/observability profiles.

## Key conventions

- MI is the primary integration runtime. Call the management component **Integration Control Plane (ICP)**, not the legacy MI Dashboard.
- The MI Docker image is pinned to `wso2/wso2mi:4.7.0`. Re-verify the version-specific `MI_HOME` layout before changing `MI_VERSION`.
- Deployable MI artifacts belong under `mi/artifacts/`; third-party MI libraries belong under `mi/lib/`. A changed artifact or JAR requires rebuilding the MI image.
- Runtime placeholders in ready MI artifacts use `__NAME__` syntax and are replaced by `mi/ready/entrypoint.sh`. Do not put real passwords or API keys in the XML/DBS files.
- Use distinct ICP runtime identities and secrets for separate MI and Ballerina runtimes. For MI, generate the secret from the **MI** runtime profile; for Ballerina BI, use the **BI** runtime profile.
- Keep `.env`, `.env.prod`, `certs/`, `secrets/`, ICP distribution ZIPs, vendor SQL scripts, private keys, keystores, and runtime secrets out of Git. The repository ignores them.
- MI management ports `9201` and `9164` remain private; local traffic is exposed through Nginx. Do not publish them or proxy `/management` publicly.
- Ready-stack ICP is local-only and uses evaluation certificates/TLS settings. Do not copy its `ssl_verify = false` setting into production.
- Kafka services in the production template are infrastructure scaffolding. The repository does not include verified MI `4.7.0` Kafka connector artifacts or compatibility claims.
- Nginx routes the Ballerina API under `/api/ballerina/` and preserves `/api/mi/` when proxying to the MI API artifact. Both implementations require `X-API-Key`; update `nginx/default.conf` and `tests/test-customer-apis.sh` together when changing API contexts.
