# Copilot instructions

## Repository state

This checkout contains a technical evaluation guide and a Docker Compose deployment for WSO2 Micro Integrator (MI) 4.7.0. It does not currently contain a sample integration project or test suite.

The deployment details and operational trade-offs are documented in `docs/docker-deployment.md`.

## Build, test, and lint

Validate the deployment configuration and build/start the local stack with:

```sh
docker compose config
docker compose up --build -d
docker compose ps
docker compose logs -f mi nginx
```

Use `docker-compose-ready.yml` for the local MI plus ICP evaluation stack:

```sh
docker compose -f docker-compose-ready.yml config --quiet
docker compose -f docker-compose-ready.yml up --build -d
docker compose -f docker-compose-ready.yml ps
docker compose -f docker-compose-ready.yml logs -f mi icp nginx
```

The ready stack uses the pinned `wso2/wso2-integration-control-plane:2.1.0` image. Copy `.env.example` to ignored `.env` before use; set `ICP_RUNTIME_SECRET` and recreate `mi` after generating a runtime secret in ICP.

The production-oriented multi-service stack is `docker-compose-prod.yml`:

```sh
docker compose -f docker-compose-prod.yml --env-file .env.prod.example config --quiet
docker compose -f docker-compose-prod.yml --env-file .env.prod --profile integration --profile observability up --build -d
docker compose -f docker-compose-prod.yml --env-file .env.prod ps
docker compose -f docker-compose-prod.yml --env-file .env.prod logs -f mi-01 mi-02 icp nginx
```

The production stack requires `.env.prod`, `icp/dist/` vendor files and database scripts, `mi/dbscripts/postgresql_cluster.sql`, `secrets/`, and TLS material described in `docs/production-deployment.md`.

There are no application build, unit-test, or lint commands in this checkout. `docker compose config` is the configuration check; verify service readiness through `docker compose ps` and the MI `/healthz` check.

Useful readiness and smoke checks:

```sh
curl --fail http://127.0.0.1:8080/
docker compose exec mi curl --fail --silent http://localhost:9201/healthz
docker compose -f docker-compose-ready.yml exec icp curl --insecure --fail --silent https://localhost:9446/
```

For the ready stack, replace `8080` in the smoke check with `MI_HTTP_PORT` from `.env` when testing a custom host port. Use Docker container logs for runtime and deployment diagnostics; the MI management ports are not published to the host.

There is no application test runner or a command that runs one integration test. For an integration artifact, the smallest current check is to rebuild its MI image, start it, inspect `docker compose ps` and MI logs, then call the API path through the configured NGINX port.

GitLab CI validates `docker-compose-prod.yml` and builds `mi/Dockerfile.prod` when MI or production Compose files change. There is no separate local lint command in this repository.

The ready stack ICP UI is at `https://<HOST_IP>:8443/login/`. The bare local MI root can legitimately return 404 until a REST API artifact is deployed.

## Architecture

The proposed platform separates concerns across four layers:

1. **Developer workstation:** VS Code with the WSO2 Integrator: MI extension, Git, and CI/CD tooling.
2. **Integration runtime:** WSO2 Micro Integrator in Docker or Kubernetes.
3. **Management:** Integration Control Plane for centralized runtime and artifact visibility.
4. **Operations:** PostgreSQL, Nginx, Prometheus, Grafana, Loki, and OpenTelemetry where required.

The evaluation target is WSO2 Micro Integrator `4.7.0`. `docker-compose.yml` runs a local MI image behind NGINX bound to `127.0.0.1`; `docker-compose-prod.yml` describes two MI runtimes, current ICP, PostgreSQL, Kafka, an NGINX edge, and optional observability services on private networks. Docker Compose is single-host and does not provide host-level high availability.

The runtime uses these ports:

| Port | Purpose |
| --- | --- |
| 8290 | HTTP transport |
| 8253 | HTTPS transport |
| 9201 | Management HTTP |
| 9164 | Management HTTPS |

The local image copies deployment artifacts from `mi/artifacts/` into MI's versioned install directory (`/home/wso2carbon/wso2mi-4.7.0/repository/deployment/server`). Rebuild the MI image to deploy changed artifacts. The MI container logs are read through Docker.

Compose provides separate deployment modes:

- `docker-compose.yml`: loopback-only MI evaluation stack with Nginx on host port `8080` and no host-published MI management ports.
- `docker-compose-ready.yml`: the MI/NGINX local evaluation stack plus ICP `2.1.0`, HTTPS on host port `8443`, and persisted ICP data.
- `docker-compose-prod.yml`: a production-oriented, single-host template with two MI runtimes, locally built ICP `5.1.0`, PostgreSQL, private networks, Kafka integration profile, and optional observability profile.

The ready and production Compose files are separate entrypoints, not variants of the same runtime wiring:

- `docker-compose-ready.yml` uses the official ICP `2.1.0` evaluation image and the simple `mi/ready/entrypoint.sh` configuration.
- `docker-compose-prod.yml` builds ICP `5.1.0` from an operator-provided distribution, uses Docker secrets and database-init jobs, and starts Kafka and observability services through profiles.

Dockerfiles under `mi/` package integration content into immutable images. `mi/Dockerfile` is used by the local stacks; `mi/Dockerfile.prod` adds configuration templating, PostgreSQL JDBC validation, and secret-backed runtime setup. Production entrypoint logic in `mi/production/entrypoint.sh`:

- reads one-time runtime secrets and passwords from Docker secret files;
- verifies the PostgreSQL JDBC driver exists;
- imports the ICP CA into MI's truststore;
- renders `mi/production/deployment.toml.template` with `envsubst`;
- starts the standard WSO2 image entrypoint.

The ready MI entrypoint in `mi/ready/entrypoint.sh` appends an `[icp_config]` block when `ICP_RUNTIME_SECRET` is set. The ICP-ready entrypoint updates `publicBaseUrl` in its deployment configuration.

In ICP, MI runtime secrets must belong to an MI runtime. A BI or other runtime secret will produce an HTTP 409 runtime-type mismatch and stop MI heartbeat registration.

## Repository conventions

- Treat WSO2 Micro Integrator as the primary runtime. The legacy ESB architecture and legacy MI Dashboard are not the recommended starting point.
- Refer to the new centralized management component as **Integration Control Plane**, not as the legacy MI Dashboard.
- Keep management ports private; do not expose 9201 or 9164 publicly. The current Compose config exposes local API traffic through an HTTP-only NGINX proxy; it is not production-ready without TLS, firewall restrictions, secrets handling, resource limits, log retention, monitoring, and backups.
- Preserve `README.md` as an evaluation guide unless requested to convert it into setup or operator documentation.
- Preserve `docs/docker-deployment.md` and `docs/production-deployment.md` as the operational reference for local and production Compose behavior.
- The pinned WSO2 image path has been verified for MI 4.7.0. Re-verify the version-specific image path and configuration before changing `MI_VERSION`.
- The evaluation ICP image is pinned to `2.1.0`; its self-signed TLS defaults and environment-variable runtime secret are local-only. The production stack builds ICP from the locally supplied WSO2 distribution and must retain its database, certificate, and secret hardening.
- The production ICP build is intentionally not turnkey: `icp/dist/wso2-integration-control-plane-${ICP_VERSION}.zip`, `icp/dbscripts/postgresql_init.sql`, `icp/dbscripts/credentials_postgresql_init.sql`, and `mi/dbscripts/postgresql_cluster.sql` must come from the operator's WSO2 distribution before startup.
- In production, change only generated/runtime inputs through the existing template and entrypoint patterns; do not commit passwords, certificates, private keys, runtime secrets, or the generated `deployment.toml`.
- Use distinct ICP runtime identities and secrets for `mi-01` and `mi-02`. Do not reuse one runtime secret or copy `.icp_runtime_id` state between nodes.
- Put deployable integration artifacts under `mi/artifacts/` and third-party MI libraries such as the PostgreSQL JDBC driver under `mi/lib/`. A changed artifact or library requires rebuilding the MI image.
- Runtime secrets, database passwords, keystores, certificates, and `.env` files with secret values must remain outside Git. JARs and vendor SQL scripts under the ignored production inputs follow the existing README files and Compose entrypoints rather than being invented in application code.
- Kafka services in `docker-compose-prod.yml` are infrastructure scaffolding. The repository does not include verified MI 4.7.0 Kafka connector compatibility or integration artifacts; do not claim they are already connected or supported.
- The WSO2 Kafka connector compatibility table does not list MI 4.7.0; do not imply that the included Kafka brokers are already integrated with MI.
- Use the existing scenario terminology in `README.md` when documenting integration work: REST API, PostgreSQL, Kafka, JSON/XML transformation, external API orchestration, aggregation, error handling, and authentication.
