# Production Docker Compose deployment

`docker-compose-prod.yml` is a production-oriented, single-Docker-host deployment template based on `STRUCTURE.md`. It includes two WSO2 MI runtimes, the current WSO2 Integration Control Plane (ICP), PostgreSQL, a three-broker Kafka KRaft cluster, NGINX, and an optional Prometheus/Grafana/Loki/Tempo/OpenTelemetry profile.

**This is not a highly available production platform by itself.** All Compose services share one host; host loss takes down the entire stack. Kafka is isolated on a private Docker network but its example listener is plaintext. Obtain a distributed Kafka service or configure TLS/SASL before sending production data. The WSO2 Kafka connector compatibility for MI 4.7.0 also needs to be validated before deploying a Kafka integration.

Do not expose the services publicly until the domain names, allowed ICP access range, secrets, database schemas, and trusted certificates described below have been supplied. The production Compose file intentionally fails closed when these prerequisites are missing.

## What runs

| Component | Production profile behavior |
| --- | --- |
| NGINX | Publishes 80/443; redirects HTTP to HTTPS; proxies API and ICP traffic only. ICP UI/API access is restricted by `ICP_ALLOWED_CIDR`. |
| WSO2 MI 4.7.0 | Two separate runtime instances with distinct ICP runtime identities, deployment artifacts baked into the image, private HTTPS listeners, and readiness checks. |
| ICP 5.1 | Image is built locally from the WSO2 distribution ZIP; PostgreSQL-backed configuration and runtime listener stay on the private management network. |
| PostgreSQL 16 | Internal-only databases for ICP, credentials, the integration business database, and optional MI cluster coordination. |
| Apache Kafka 4.1.1 | Three KRaft brokers, private-only, enabled with the `integration` Compose profile. |
| Prometheus, Grafana, Loki, Tempo, OpenTelemetry Collector | Local observability stack, enabled with the `observability` profile. Grafana is host-bound to loopback only. |
| GitLab CI | Validates Compose and builds the MI image; deployment still requires organization-specific release approvals and secret handling. |

ICP uses MI's heartbeat tunnel (`miTunnelEnabled = true`), so the management API ports 9164/9201 are not published and ICP does not need direct access to either runtime's management API. The runtime registration secret is unique per node and is generated once in the ICP UI.

## Host requirements and limitations

- Docker Engine and Docker Compose v2.
- A supported host and sufficient CPU/RAM for two MI nodes, ICP, PostgreSQL, three Kafka brokers, and optional observability services. The `.env.prod.example` resource limits are starting values, not capacity recommendations.
- DNS records for `API_FQDN` and `ICP_FQDN`, pointing to the Docker host.
- Valid CA-issued TLS material for the public NGINX listener, ICP, and MI.
- WSO2 entitlement/license and access to download the ICP 5.1 distribution.
- A backup, restore, monitoring, and host recovery plan outside Compose.

Docker Compose on one host is not a substitute for multi-host orchestration, replicated storage, managed databases, or a supported multi-node Kafka deployment.

## Prepare the deployment

### 1. Configure public names and access

Copy the example variables and replace its documentation values:

```sh
cp .env.prod.example .env.prod
```

Set:

- `API_FQDN` and `ICP_FQDN` to real DNS names.
- `ICP_ALLOWED_CIDR` to the management VPN or trusted administrator network. The example uses the reserved documentation range `192.0.2.0/24`; replace it or ICP will not be reachable from normal client networks.
- `KAFKA_CLUSTER_ID` to a new ID created for this Kafka data set. Generate one with:

  ```sh
  docker run --rm apache/kafka:4.1.1 /opt/kafka/bin/kafka-storage.sh random-uuid
  ```

- Version variables to organization-approved versions/digests after reviewing vendor release and security notices.

### 2. Add the ICP distribution and database schemas

Download the WSO2 Integration Control Plane 5.1 distribution from WSO2's Integrator downloads. The distribution is not included in this repository.

```sh
mkdir -p icp/dist icp/dbscripts
cp /path/to/wso2-integration-control-plane-5.1.0.zip icp/dist/
```

Extract the distribution locally and copy its vendor schema scripts into `icp/dbscripts/`:

- `dbscripts/postgresql_init.sql`
- `dbscripts/credentials_postgresql_init.sql`

Also copy the WSO2 MI 4.7.0 cluster coordination schema from `<MI_HOME>/dbscripts/postgres/postgresql_cluster.sql` into `mi/dbscripts/postgresql_cluster.sql`.

The production-oriented ICP image in this file is built by `icp/Dockerfile` using Java 25 and the downloaded ZIP so that the release and its configuration inputs are explicit. For local evaluation, `docker-compose-ready.yml` uses the official `wso2/wso2-integration-control-plane:2.1.0` image; do not substitute its evaluation defaults for the production TLS, database, and secret configuration here.

### 3. Create secret files

Create the ignored `secrets/` directory with restrictive permissions. The PostgreSQL init script requires the database passwords to be at least 64 hexadecimal characters; generating them with OpenSSL avoids quoting/SQL injection issues:

```sh
install -d -m 700 secrets secrets/tls
umask 077
openssl rand -hex 32 > secrets/postgres_superuser_password
openssl rand -hex 32 > secrets/icp_db_password
openssl rand -hex 32 > secrets/business_db_password
openssl rand -hex 32 > secrets/mi_coordination_db_password
openssl rand -hex 32 > secrets/mi_tls_keystore_password
openssl rand -hex 32 > secrets/icp_tls_keystore_password
openssl rand -hex 32 > secrets/icp_tls_truststore_password
openssl rand -hex 32 > secrets/icp_jwt_hmac_secret
openssl rand -hex 32 > secrets/grafana_admin_password
chmod 0444 secrets/postgres_superuser_password secrets/icp_db_password \
  secrets/business_db_password secrets/mi_coordination_db_password \
  secrets/mi_tls_keystore_password secrets/icp_tls_keystore_password \
  secrets/icp_tls_truststore_password secrets/icp_jwt_hmac_secret \
  secrets/grafana_admin_password
```

Generate and store the two independent MI runtime secrets only after ICP is available. In ICP, add each runtime, select the MI profile, generate a secret, and write the generated value to its corresponding file:

- `secrets/mi_01_icp_runtime_secret`
- `secrets/mi_02_icp_runtime_secret`

The ICP displays each runtime secret once. Do not reuse the value between MI nodes.
The MI containers run as a non-root user; make the two file-backed runtime secrets readable to the container while keeping the parent directory private:

```sh
chmod 0444 secrets/mi_01_icp_runtime_secret secrets/mi_02_icp_runtime_secret
```

File-backed Compose secrets are protected from Git by `.gitignore`, but are still host files. Keep `secrets/` mode `0700`; source files use mode `0444` so the non-root service users can read them through Docker's file-backed secret mounts. For production, provision them from an approved secrets manager and restrict host access; do not treat local Compose secret files as encrypted storage.

### 4. Provision TLS material

Place the following operator-provisioned material under `secrets/tls/`:

- `fullchain.pem` and `privkey.pem`: public certificate/key for both API and ICP DNS names (SANs must include both).
- `internal-ca.pem`: PEM CA chain used to validate the private MI/ICP certificates.
- `mi-keystore.p12`: MI server certificate signed by that CA, with SAN `mi.internal` and the alias configured by `MI_KEYSTORE_ALIAS`.
- `icp-keystore.p12`: ICP server certificate signed by that CA, with SANs for `ICP_FQDN`, `icp.internal`, and `localhost`.
- `icp-truststore.jks`: ICP's distribution truststore with the issuing CA imported.

For example, after receiving certificates and keys from the organization's CA, create the MI and ICP PKCS12 keystores using the secret files created above:

```sh
openssl pkcs12 -export -in mi.crt -inkey mi.key -certfile secrets/tls/internal-ca.pem \
  -name mi -out secrets/tls/mi-keystore.p12 \
  -passout file:secrets/mi_tls_keystore_password

openssl pkcs12 -export -in icp.crt -inkey icp.key -certfile secrets/tls/internal-ca.pem \
  -name icp -out secrets/tls/icp-keystore.p12 \
  -passout file:secrets/icp_tls_keystore_password
```

Copy ICP's distribution truststore to `secrets/tls/icp-truststore.jks`, import the issuing CA, and configure its password to match `secrets/icp_tls_truststore_password`. Keep ICP's internal auth/observability certificate names valid as well as the external ICP DNS name. Restrict key file access on the host.

The MI entrypoint imports `internal-ca.pem` into the MI truststore, configures its PKCS12 server keystore, and enables ICP TLS verification and signed commands. The NGINX upstream TLS checks remain enabled. Do not use default WSO2 certificates or disable upstream verification.

### 5. Deploy artifacts and verify versions

Place tested `.car` integration artifacts in `mi/artifacts/` and the PostgreSQL JDBC driver in `mi/lib/`. The driver is required for the MI coordination datasource. The repository does not yet include a sample integration; business database objects and Kafka topics must be created for the actual application.

The WSO2 Kafka Connector compatibility table currently documents connector releases for MI 4.0–4.2, not MI 4.7.0. The brokers below are infrastructure only; do not assume the WSO2 connector works with this runtime/Kafka version without a compatible connector and integration test.

## Initialize and start

First validate the Compose model. This does not start containers:

```sh
docker compose -f docker-compose-prod.yml --env-file .env.prod config --quiet
```

Start PostgreSQL, the schema job, ICP, and NGINX first. This makes the ICP UI available so you can generate the MI runtime secrets before starting the MI nodes:

```sh
docker compose -f docker-compose-prod.yml --env-file .env.prod \
  up --build -d postgres icp-schema-init icp nginx
```

Sign in to ICP from an allowed administrator network, immediately change the initial `admin` / `admin` password, then add two MI runtimes and create their one-time secrets. Store the generated values in `secrets/mi_01_icp_runtime_secret` and `secrets/mi_02_icp_runtime_secret`. NGINX starts before MI and resolves its upstreams dynamically, so API requests return an upstream error until the runtimes are started.

Start the MI runtimes, Kafka, and observability:

```sh
docker compose -f docker-compose-prod.yml --env-file .env.prod \
  --profile integration --profile observability up --build -d
```

PostgreSQL creates the ICP, business, and MI coordination databases and roles on the first initialization of its data volume. The `icp-schema-init` job applies the two WSO2 ICP schemas before ICP starts. The `mi-coordination-schema-init` job applies the MI cluster schema before either runtime starts. If a schema job fails because its vendor file is missing, add the file and run the relevant job again:

```sh
docker compose -f docker-compose-prod.yml --env-file .env.prod \
  run --rm icp-schema-init
docker compose -f docker-compose-prod.yml --env-file .env.prod \
  run --rm mi-coordination-schema-init
docker compose -f docker-compose-prod.yml --env-file .env.prod \
  --profile integration --profile observability up -d
```

After startup:

```sh
docker compose -f docker-compose-prod.yml --env-file .env.prod ps
docker compose -f docker-compose-prod.yml --env-file .env.prod logs -f nginx mi-01 mi-02 icp postgres
```

Open the API and ICP URLs using the domain names configured as `API_FQDN` and `ICP_FQDN` in `.env.prod`, from a source address allowed by `ICP_ALLOWED_CIDR`. Grafana is accessible only on the Docker host at `http://127.0.0.1:<GRAFANA_PORT>` (default `3000`); use a secured SSH tunnel or private administrator access rather than publishing it publicly.

Only NGINX has public 80/443 ports. PostgreSQL, Kafka, ICP runtime/auth/adapter ports, MI application/management ports, Prometheus, Loki, Tempo, and the OTLP collector have no public host binding. Grafana is explicitly bound to loopback.

## Database and Kafka operations

PostgreSQL volumes persist across container replacement. The initialization scripts run only when the data volume is empty. Schema changes and password rotation need a planned database migration/maintenance procedure; editing a secret file does not rotate a password already stored in PostgreSQL.

Kafka starts only when `--profile integration` is enabled. Its three brokers share one physical Docker host and use a plaintext internal listener. Before production use, move Kafka to a supported multi-host cluster or configure broker TLS/SASL, ACLs, persistent storage, topic replication, monitoring, and backups. Verify connector compatibility with MI 4.7.0 separately.

The OTLP collector accepts OTLP traffic on the private observability network and exports traces to Tempo, logs to Loki, and metrics to Prometheus. Configure MI and each integration to emit OTLP data; the Compose stack does not automatically instrument application flows or collect every container log.

## Backup, restore, and shutdown

Back up PostgreSQL and the named Kafka/Grafana/Loki/Tempo volumes using an application-consistent process, encrypt off-host copies, and test restore procedures. Preserve the MI artifacts, approved image tags/digests, WSO2 deployment configurations, ICP distribution/version, certificates, and secret-manager records. Docker volumes alone are not backups.

To stop without removing persistent volumes:

```sh
docker compose -f docker-compose-prod.yml --env-file .env.prod \
  --profile integration --profile observability down
```

Do not use `down --volumes` in production unless intentionally destroying all stored data.

## CI

`.gitlab-ci.yml` validates the production Compose model and builds the MI image. It does not publish an image or deploy production; registry credentials, approval gates, rollout strategy, and environment-specific secrets must be configured in GitLab.

## References

- [WSO2 MI Docker image](https://hub.docker.com/r/wso2/wso2mi)
- [WSO2 MI 4.7 cluster deployment](https://mi.docs.wso2.com/en/4.7.0/install-and-setup/setup/deployment/deploying-wso2-mi/)
- [Connect MI to ICP](https://mi.docs.wso2.com/en/4.7.0/install-and-setup/install/connecting-an-integration-to-icp/)
- [Current ICP installation](https://choreolabs.com/integration-platform/docs/integrator/icp/install-icp)
- [ICP database configuration](https://choreolabs.com/integration-platform/docs/integrator/icp/database-configuration)
- [ICP TLS configuration](https://choreolabs.com/integration-platform/docs/integrator/icp/configure-tls)
- [ICP reverse proxy](https://choreolabs.com/integration-platform/docs/integrator/icp/reverse-proxy)
- [Kafka connector compatibility](https://mi.docs.wso2.com/en/4.7.0/reference/connectors/kafka-connector/kafka-connector-overview/)
