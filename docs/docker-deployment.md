# Self-hosted WSO2 Micro Integrator with Docker

This repository provides a single-host evaluation setup for WSO2 Micro Integrator (MI) `4.7.0`. Docker Compose builds a small MI image from the official WSO2 image and routes local HTTP traffic through NGINX. The optional `docker-compose-ready.yml` also starts the WSO2 Integration Control Plane (ICP) image `2.1.0`.

This is a development/evaluation deployment, not a production-ready internet-facing platform. HTTPS termination, production secrets, backups, high availability, and production ICP configuration require environment-specific hardening.

## Architecture

```text
Browser / local client
        |
 http://127.0.0.1:8080
        |
      NGINX
        |
   MI HTTP :8290

MI management endpoints :9201/:9164 are not published to the host.
```

The MI image is pinned to `4.7.0` by default. The `mi` image copies deployable artifacts from `mi/artifacts/` into the version-specific MI deployment directory at build time. Rebuild the image when changing or adding artifacts. Container logs are available through Docker; no host-directory mount is used for runtime state.

The NGINX listener is plain HTTP and bound to the host loopback interface. It is suitable for local access only. NGINX and MI share a Docker bridge network; MI also has a separate outbound-capable network for integrations. The host does not publish MI's ports.

## Run with ICP

Use the ready Compose file to run MI, NGINX, and the pinned ICP `2.1.0` image. It replaces the running local MI/NGINX containers in the same Compose project. The ICP UI is reverse-proxied by NGINX over HTTPS on host port `8443`.

Create a self-signed certificate with the exact server IP in its SAN, then set the ignored `.env` values to that same IP and HTTPS origin:

```sh
SERVER_IP=192.168.1.20
mkdir -p certs
openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
  -keyout certs/mi-ip.key -out certs/mi-ip.crt \
  -subj "/CN=$SERVER_IP" \
  -addext "subjectAltName=IP:$SERVER_IP"
chmod 600 certs/mi-ip.key
```

Set `HOST_IP=192.168.1.20` and `ICP_PUBLIC_BASE_URL=https://192.168.1.20:8443` in `.env`, replacing the example with the host's LAN IP. Keep `HOST_IP` bound to a specific trusted interface; do not use `0.0.0.0` unless you intend to expose it on every interface.

```sh
docker compose -f docker-compose-ready.yml config --quiet
docker compose -f docker-compose-ready.yml up --build -d
docker compose -f docker-compose-ready.yml ps
```

NGINX HTTPS proxies the complete ICP console (including `/login/`, assets, and API calls) to the `icp` service. The TLS private key and certificate are mounted read-only into NGINX.

Open `https://<server-ip>:8443/login/`. The browser will warn because the certificate is self-signed; sign in with `admin` / `admin`, change the default password, and trust the certificate on your client if you need to suppress the warning. ICP state is persisted in the `icp_data` Docker volume.

To register MI, choose the **MI** tab in ICP's Add Runtime dialog and use environment `dev`, project `test`, integration `first`, and a unique runtime name matching `ICP_RUNTIME` (default `mi-local-01`). Copy the newly generated MI secret into the ignored `.env` as `ICP_RUNTIME_SECRET=...`, then recreate MI:

```sh
docker compose -f docker-compose-ready.yml up -d --force-recreate mi
docker compose -f docker-compose-ready.yml logs -f mi
```

The local Compose configuration disables ICP certificate verification for the self-signed certificate; the ICP console is loopback-only. Do not reuse this setting or the image's evaluation defaults for production. The runtime secret is passed as a container environment variable in this local-only setup.

## Advantages and trade-offs

| Advantages | Trade-offs |
| --- | --- |
| Docker Compose provides a repeatable, version-pinned single-host runtime. | A single Docker host is a single point of failure; Compose does not provide orchestration or high availability. |
| The deployment can be rebuilt with integration artifacts packaged into the MI image. | Updating an artifact requires rebuilding and restarting the MI container. |
| Only NGINX is published, and its host port is bound to `127.0.0.1`; MI management ports are not host-published. | The included NGINX configuration is HTTP-only and is not appropriate for public traffic. |
| Runtime logs are accessible through the Docker logging interface without host permission/ownership issues. | Logs and runtime state are not backed up by this Compose setup; configure log retention and backups for a persistent deployment. |
| The official WSO2 MI image and its documented default ports are used. | WSO2 runtime sizing, licensing, support, and production hardening remain the operator's responsibility. |

## Requirements

- Docker Engine with Docker Compose v2 (`docker compose`)
- Network access to pull `wso2/wso2mi:4.7.0` and `nginx:1.27-alpine`
- Host port `8080` available by default

## Start the runtime

From the repository root:

```sh
cp .env.example .env
```

Edit `.env` if needed:

- `MI_VERSION`: WSO2 MI version. The Dockerfile derives the installation directory from this version; verify the official image layout before changing it.
- `MI_HTTP_PORT`: host loopback port used to access the local NGINX proxy.
- `TZ`: timezone passed to the MI container.

Validate the Compose configuration and build/start the services:

```sh
docker compose config
docker compose up --build -d
docker compose ps
```

Wait for the MI service health check to pass, then open <http://127.0.0.1:8080> (or the configured `MI_HTTP_PORT`). The bare root path may return an MI 404 until you deploy an API artifact; that is expected.

Follow startup logs:

```sh
docker compose logs -f mi nginx
```

Stop the services:

```sh
docker compose down
```

## Deploy an integration artifact

Build/export a deployable Carbon Application (`.car`) with the WSO2 Integrator: MI tooling, then place it under `mi/artifacts/`. Rebuild and restart MI to package the artifact:

```sh
docker compose build mi
docker compose up -d mi
docker compose ps
docker compose logs -f mi
```

Use the API's configured context and endpoint when testing; this repository does not include a sample integration artifact yet.

## Network and management access

- NGINX is the only service with a host-published port, bound to loopback.
- MI application listeners use ports `8290` (HTTP) and `8253` (HTTPS). NGINX forwards local HTTP requests to `8290`.
- MI health/readiness and management listeners use ports `9201` and `9164`. They are not published to the host. Do not publish these ports or proxy them publicly.
- The Compose health check queries MI's documented readiness endpoint at `http://localhost:9201/healthz` from inside the MI container.

To serve traffic beyond the local host, first configure NGINX with a certificate and HTTPS listener, update the Compose port binding deliberately, restrict host firewall access, and review MI production hardening requirements. Do not expose the management API to the public network.

## Scope and next components

The README describes PostgreSQL, Kafka, and observability as evaluation/production directions. This local setup does not start them because the repository has no integration artifacts/configuration for them, and the WSO2 Kafka connector compatibility for MI 4.7.0 must be verified before wiring it to a broker.

For the production-oriented stack with PostgreSQL, Kafka, and observability profiles, see [Production Docker Compose deployment](production-deployment.md). The local `2.1.0` ICP image uses evaluation defaults and is not a production configuration.

## Prospective production checklist

- Configure TLS with trusted certificates on the public proxy and secure MI-to-management communication as required.
- Restrict inbound traffic with a host firewall; keep MI management ports private.
- Move credentials and certificates to a secret manager or Docker secrets; do not commit them in `.env`.
- Pin base images to verified immutable digests for production and scan them before release.
- Define resource limits, log retention, monitoring/alerting, and backup/recovery procedures.
- Use an orchestrator and a tested multi-node topology if high availability is required.

## References

- [WSO2 MI Docker image](https://hub.docker.com/r/wso2/wso2mi)
- [WSO2 MI 4.7 production deployment checklist](https://mi.docs.wso2.com/en/4.7.0/install-and-setup/setup/deployment-best-practices/production-deployment-guidelines/)
- [WSO2 MI 4.7 health checks](https://mi.docs.wso2.com/en/4.7.0/install-and-setup/setup/deployment-best-practices/basic-health-checks/)
- [WSO2 MI 4.7 security guidelines](https://mi.docs.wso2.com/en/4.7.0/install-and-setup/setup/deployment-best-practices/security-guidelines-for-production-deployment/)
