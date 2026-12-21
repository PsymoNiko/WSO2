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

The ICP evaluation stack is defined in `docker-compose-ready.yml` and uses the pinned `wso2/wso2-integration-control-plane:2.1.0` image. The production-oriented multi-service stack is defined in `docker-compose-prod.yml`; validate it with `docker compose -f docker-compose-prod.yml --env-file .env.prod.example config --quiet`.

There are no application build, unit-test, or lint commands in this checkout. `docker compose config` is the configuration check; verify service readiness through `docker compose ps` and the MI `/healthz` check.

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

## Repository conventions

- Treat WSO2 Micro Integrator as the primary runtime. The legacy ESB architecture and legacy MI Dashboard are not the recommended starting point.
- Refer to the new centralized management component as **Integration Control Plane**, not as the legacy MI Dashboard.
- Keep management ports private; do not expose 9201 or 9164 publicly. The current Compose config exposes local API traffic through an HTTP-only NGINX proxy; it is not production-ready without TLS, firewall restrictions, secrets handling, resource limits, log retention, monitoring, and backups.
- Preserve `README.md` as an evaluation guide unless requested to convert it into setup or operator documentation.
- The pinned WSO2 image path has been verified for MI 4.7.0. Re-verify the version-specific image path and configuration before changing `MI_VERSION`.
- The evaluation ICP image is pinned to `2.1.0`; its self-signed TLS defaults and environment-variable runtime secret are local-only. The production stack builds ICP from the locally supplied WSO2 distribution and must retain its database, certificate, and secret hardening.
- The WSO2 Kafka connector compatibility table does not list MI 4.7.0; do not imply that the included Kafka brokers are already integrated with MI.
- Use the existing scenario terminology in `README.md` when documenting integration work: REST API, PostgreSQL, Kafka, JSON/XML transformation, external API orchestration, aggregation, error handling, and authentication.
