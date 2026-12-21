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

There are no application build, unit-test, or lint commands in this checkout. `docker compose config` is the configuration check; verify service readiness through `docker compose ps` and the MI `/healthz` check.

## Architecture

The proposed platform separates concerns across four layers:

1. **Developer workstation:** VS Code with the WSO2 Integrator: MI extension, Git, and CI/CD tooling.
2. **Integration runtime:** WSO2 Micro Integrator in Docker or Kubernetes.
3. **Management:** Integration Control Plane for centralized runtime and artifact visibility.
4. **Operations:** PostgreSQL, Nginx, Prometheus, Grafana, Loki, and OpenTelemetry where required.

The evaluation target is WSO2 Micro Integrator `4.7.0`, with Docker Compose intended for a single-server lab. Kubernetes is reserved for the production direction. `docker-compose.yml` runs the custom MI image behind NGINX; the proxy is bound to `127.0.0.1` and MI management ports are not published to the host.

The runtime uses these ports:

| Port | Purpose |
| --- | --- |
| 8290 | HTTP transport |
| 8253 | HTTPS transport |
| 9201 | Management HTTP |
| 9164 | Management HTTPS |

The custom image copies deployment artifacts from `mi/artifacts/` into MI's versioned install directory (`/home/wso2carbon/wso2mi-4.7.0/repository/deployment/server`). Rebuild the MI image to deploy changed artifacts. The MI container logs are read through Docker.

## Repository conventions

- Treat WSO2 Micro Integrator as the primary runtime. The legacy ESB architecture and legacy MI Dashboard are not the recommended starting point.
- Refer to the new centralized management component as **Integration Control Plane**, not as the legacy MI Dashboard.
- Keep management ports private; do not expose 9201 or 9164 publicly. The current Compose config exposes local API traffic through an HTTP-only NGINX proxy; it is not production-ready without TLS, firewall restrictions, secrets handling, resource limits, log retention, monitoring, and backups.
- Preserve `README.md` as an evaluation guide unless requested to convert it into setup or operator documentation.
- The pinned WSO2 image path has been verified for MI 4.7.0. Re-verify the version-specific image path and configuration before changing `MI_VERSION`.
- Do not add the legacy `wso2/wso2-integration-control-plane` image as a substitute for the current ICP; follow `STRUCTURE.md` and the deployment guide's compatibility caveat.
- Use the existing scenario terminology in `README.md` when documenting integration work: REST API, PostgreSQL, Kafka, JSON/XML transformation, external API orchestration, aggregation, error handling, and authentication.
