Absolutely, Ali. I checked the current WSO2 documentation and Docker registries before designing this, and there is one **important production caveat** we need to handle correctly:

- `wso2/wso2mi:4.7.0` is an officially published WSO2 Docker image. [Docker Hub](https://hub.docker.com/r/wso2/wso2mi?utm_source=chatgpt.com)
- The current MI 4.7.0 documentation supports connecting MI to the newer **Integration Control Plane (ICP)** through the `[icp_config]` mechanism. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/install-and-setup/install/connecting-an-integration-to-icp/)
- However, the publicly listed Docker image `wso2/wso2-integration-control-plane:1.0.0` exposes the **older dashboard-style interface on port 9743**, while the current ICP documentation describes the newer ICP with ports **9446/9445** and ICP 2.1.0. [Docker Hub](https://hub.docker.com/r/wso2/wso2-integration-control-plane)
- Therefore, I would **not silently deploy the old `wso2-integration-control-plane:latest` image as a production ICP**. For production, we should use the current ICP distribution/containerization approach supplied by WSO2, rather than confusing the legacy Dashboard image with the current ICP.

With that distinction made, here's the production architecture I recommend.

# 1. Target Architecture

```text
                         Internet / Internal Clients
                                  |
                                  |
                             HTTPS :443
                                  |
                              +-------+
                              | NGINX |
                              +---+---+
                                  |
                    +-------------+-------------+
                    |                           |
                    v                           v
              REST API :8253              ICP :9446
                    |                           |
                    v                           |
          +---------------------+               |
          | WSO2 MI Runtime #1  |<--------------+
          |     4.7.0           |
          +----------+----------+
                     |
             +-------+-------+
             |               |
             v               v
        PostgreSQL          Kafka
             |               |
             |               |
             +-------+-------+
                     |
                     v
                Other systems


                 MANAGEMENT NETWORK
                       |
                       v
                +-------------+
                | ICP 2.x     |
                | :9446       |
                | :9445       |
                +-------------+
                       |
                 MI heartbeat
                       |
                 +-----+-----+
                 |           |
              MI-01       MI-02
```

The important architectural separation is:

**NGINX → application traffic**

**ICP → management/control traffic**

**MI → actual integration runtime**

**PostgreSQL/Kafka → internal dependencies**

The management ports must never be exposed through the public NGINX path. WSO2 explicitly recommends blocking the `/management` context at the DMZ boundary and restricting ports 9201/9164. [MI Documentation](https://mi.docs.choreolabs.com/en/4.6.0/install-and-setup/setup/deployment-best-practices/security-guidelines-for-production-deployment/)

---

# 2. Version Matrix

I would pin the platform rather than using `latest`.

| Component | Version |
|---|---:|
| WSO2 Micro Integrator | **4.7.0** |
| MI Docker image | `wso2/wso2mi:4.7.0` |
| Integration Control Plane | **ICP 2.x compatible with MI 4.7** |
| PostgreSQL | 16/17 |
| Kafka | Current supported Kafka distribution |
| NGINX | 1.27+ |
| VS Code | Current |
| MI VS Code Extension | Current |
| Java for MI development | As required by WSO2 tooling |
| Docker Compose | v2 |

The current ICP documentation states that the MI profile in ICP 2.1.0 supports **MI 4.7.0 and later**. [Choreo Labs | Trusted AI Governance](https://choreolabs.com/integration-platform/docs/integrator/icp?utm_source=chatgpt.com)

---

# 3. Docker Project Structure

I would organize the repository like this:

```text
wso2-platform/
│
├── docker-compose.yml
├── .env.example
├── .gitignore
├── README.md
│
├── nginx/
│   ├── nginx.conf
│   └── conf.d/
│       ├── api.conf
│       └── icp.conf
│
├── mi/
│   ├── Dockerfile
│   ├── conf/
│   │   └── deployment.toml
│   ├── artifacts/
│   │   ├── api/
│   │   ├── sequences/
│   │   ├── endpoints/
│   │   └── data-services/
│   └── lib/
│       └── postgresql-jdbc.jar
│
├── icp/
│   ├── Dockerfile
│   ├── conf/
│   │   └── deployment.toml
│   └── README.md
│
├── postgres/
│   └── init/
│       └── 001-init.sql
│
├── kafka/
│   └── init/
│       └── topics.sh
│
├── integrations/
│   └── orders/
│       ├── pom.xml
│       ├── README.md
│       └── src/
│
├── tests/
│   ├── api/
│   └── integration/
│
└── .gitlab-ci.yml
```

This gives us a proper GitOps-style integration repository rather than putting random WSO2 configuration into the server.

---

# 4. Docker Compose

The core infrastructure should look approximately like this:

```yaml
services:

  nginx:
    image: nginx:1.27-alpine
    container_name: wso2-nginx
    restart: unless-stopped

    ports:
      - "80:80"
      - "443:443"

    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro
      - ./nginx/conf.d:/etc/nginx/conf.d:ro
      - ./certs:/etc/nginx/certs:ro

    depends_on:
      - mi

    networks:
      - edge
      - management


  mi:
    image: wso2/wso2mi:4.7.0
    container_name: wso2-mi
    restart: unless-stopped

    environment:
      TZ: ${TZ}

    expose:
      - "8290"
      - "8253"
      - "9164"
      - "9201"

    volumes:
      - ./mi/conf:/home/wso2carbon/wso2mi-4.7.0/conf
      - ./mi/artifacts:/home/wso2carbon/wso2mi-4.7.0/repository/deployment/server
      - ./mi/lib:/home/wso2carbon/wso2mi-4.7.0/lib

    depends_on:
      postgres:
        condition: service_healthy
      kafka:
        condition: service_started

    networks:
      - integration
      - management


  postgres:
    image: postgres:16
    container_name: wso2-postgres
    restart: unless-stopped

    environment:
      POSTGRES_DB: ${POSTGRES_DB}
      POSTGRES_USER: ${POSTGRES_USER}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}

    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./postgres/init:/docker-entrypoint-initdb.d:ro

    healthcheck:
      test:
        [
          "CMD-SHELL",
          "pg_isready -U ${POSTGRES_USER} -d ${POSTGRES_DB}"
        ]
      interval: 10s
      timeout: 5s
      retries: 5

    networks:
      - integration


  kafka:
    image: apache/kafka:latest
    container_name: wso2-kafka
    restart: unless-stopped

    networks:
      - integration


  # Current ICP should be installed using the
  # WSO2-supported ICP distribution/container build.
  #
  # Do NOT substitute the legacy
  # wso2/wso2-integration-control-plane:latest
  # here without verifying ICP compatibility.

  icp:
    build:
      context: ./icp
    container_name: wso2-icp
    restart: unless-stopped

    expose:
      - "9446"
      - "9445"

    depends_on:
      postgres:
        condition: service_healthy

    networks:
      - management


volumes:
  postgres_data:


networks:
  edge:
  integration:
    internal: true
  management:
    internal: true
```

### Important

I deliberately did **not** put the legacy ICP Docker image into the production Compose file.

The public WSO2 image currently documented as `wso2/wso2-integration-control-plane:1.0.0` uses the older dashboard architecture and port `9743`. [Docker Hub](https://hub.docker.com/r/wso2/wso2-integration-control-plane)

The current ICP uses:

```text
9446 = ICP web/API
9445 = runtime registration/communication
9447 = internal auth
9449 = internal observability adapter
```

according to the current documentation. [Choreo Labs | Trusted AI Governance](https://choreolabs.com/integration-platform/docs/integrator/icp?utm_source=chatgpt.com)

That distinction matters for a **production** implementation.

---

# 5. WSO2 MI Configuration

The runtime should contain an environment-specific `deployment.toml`.

For example:

```toml
[server]
hostname = "mi"

[transport.http]
listener.port = 8290

[transport.https]
listener.port = 8253

[management_api]
port = 9164

[management_api]
hostname = "mi"


[icp_config]
enabled = true

environment = "production"

project = "enterprise-integration"

integration = "core-integration"

runtime = "mi-production-01"

secret = "${ICP_RUNTIME_SECRET}"

icp_url = "https://icp:9445"

heartbeat_interval = 10

ssl_verify = true

require_signed_commands = true
```

The exact generated ICP block should be taken from **ICP's Add Runtime → Generate Secret** workflow rather than manually inventing the secret. WSO2 explicitly says the generated secret is displayed only once. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/install-and-setup/install/connecting-an-integration-to-icp/)

---

# 6. ICP Runtime Registration

The process is:

```text
ICP
 |
 | Add Runtime
 |
 v
Generate Secret
 |
 v
deployment.toml
 |
 v
MI startup
 |
 v
ICP heartbeat
 |
 v
Runtime appears as RUNNING
```

ICP can automatically create the project/integration when the MI runtime connects using the generated configuration. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/install-and-setup/install/connecting-an-integration-to-icp/)

For production, I'd use:

```text
Project:
enterprise-integration

Environment:
production

Integration:
core-integration

Runtime:
mi-production-01
mi-production-02
```

If we later add a second MI node:

```text
mi-production-01
mi-production-02
```

Both can belong to the same project/integration/environment, while each runtime gets its own runtime identity. WSO2 specifically warns that copied MI installations must not reuse the same `.icp_runtime_id`. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/install-and-setup/install/connecting-an-integration-to-icp/)

---

# 7. ICP Behind NGINX

ICP should have its own hostname.

For example:

```text
api.example.com
    |
    +--> WSO2 MI

integration.example.com
    |
    +--> ICP
```

NGINX:

```nginx
server {

    listen 443 ssl http2;

    server_name api.example.com;

    ssl_certificate     /etc/nginx/certs/fullchain.pem;
    ssl_certificate_key /etc/nginx/certs/privkey.pem;

    location / {

        proxy_pass https://mi:8253;

        proxy_ssl_verify off;

        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto https;
    }
}
```

For ICP:

```nginx
server {

    listen 443 ssl http2;

    server_name integration.example.com;

    ssl_certificate     /etc/nginx/certs/fullchain.pem;
    ssl_certificate_key /etc/nginx/certs/privkey.pem;

    location / {

        proxy_pass https://icp:9446;

        proxy_ssl_verify off;

        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto https;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

        proxy_http_version 1.1;
    }
}
```

For a hardened production implementation, I would additionally configure the correct upstream CA verification instead of `proxy_ssl_verify off`.

---

# 8. PostgreSQL Integration

There are actually **two different PostgreSQL use cases**.

### A. PostgreSQL as the business database

For example:

```text
REST request
     |
     v
WSO2 MI
     |
     v
PostgreSQL
```

The MI DB Connector supports JDBC-based relational database operations. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/reference/connectors/db-connector/db-connector-overview/?utm_source=chatgpt.com)

### B. PostgreSQL for WSO2 infrastructure

For example:

```text
ICP
 |
 +--> ICP metadata DB

MI
 |
 +--> coordination DB
```

WSO2's MI documentation explicitly supports PostgreSQL for cluster coordination and user-store scenarios. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/install-and-setup/setup/databases/setting-up-postgresql/?utm_source=chatgpt.com)

The PostgreSQL JDBC driver should be included in the MI image under:

```text
MI_HOME/lib/
```

WSO2 explicitly documents this requirement. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/install-and-setup/setup/databases/setting-up-postgresql/?utm_source=chatgpt.com)

---

# 9. REST API

The first production integration should be:

```text
POST /api/v1/orders

        |
        v

Validate JSON

        |
        v

Transform

        |
        +---------> PostgreSQL
        |
        +---------> Kafka

        |
        v

HTTP 201
```

Example:

```json
{
  "customer_id": "12345",
  "product": "coffee",
  "quantity": 2
}
```

Response:

```json
{
  "id": "ord_123456",
  "status": "accepted"
}
```

This gives us one integration that exercises:

- REST
- validation
- transformation
- PostgreSQL
- Kafka
- error handling
- logging
- monitoring

rather than building several disconnected demos.

---

# 10. Kafka

There is an important version issue here.

The WSO2 Kafka connector documentation currently lists connector versions whose published compatibility matrix is primarily for older MI versions. For example, connector 3.2.0 is listed for MI 4.0–4.2. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/reference/connectors/kafka-connector/kafka-connector-overview/)

Therefore I would **not blindly install Kafka connector 3.2.0 into MI 4.7.0** just because it appears in a search result.

For MI 4.7, we should use the Kafka mechanism explicitly supported by the 4.7 runtime/documentation and test it in CI before production promotion.

MI 4.7 also documents a Kafka inbound endpoint, although its configuration is based on Kafka/ZooKeeper-era semantics. [MI Documentation](https://mi.docs.choreolabs.com/en/latest/reference/synapse-properties/inbound-endpoints/polling-inbound-endpoints/kafka-inbound-endpoint-properties/?utm_source=chatgpt.com)

For a modern Kafka deployment, this is an area I would specifically validate against the exact Kafka broker version before freezing the production architecture.

---

# 11. VS Code Development

Install:

[WSO2 Integrator: MI – VS Code Marketplace](https://marketplace.visualstudio.com/items?itemName=WSO2.micro-integrator)

The official extension provides:

- graphical design
- Project Explorer
- integration artifacts
- testing
- debugging
- build
- Docker image generation
- deployment workflow

WSO2 explicitly documents Docker image creation from the MI VS Code extension. [marketplace.visualstudio.com](https://marketplace.visualstudio.com/items?itemName=WSO2.micro-integrator)

Developer workflow:

```text
VS Code
   |
   v
Create MI Project
   |
   v
Develop Integration
   |
   v
Run locally
   |
   v
Unit / Integration Tests
   |
   v
Git commit
   |
   v
GitLab CI
   |
   v
Build Docker Image
   |
   v
Registry
   |
   v
Production
```

---

# 12. CI/CD

For your infrastructure, I'd use GitLab CI.

```text
Developer
    |
    v
GitLab
    |
    +---- validate
    |
    +---- test
    |
    +---- package
    |
    +---- docker-build
    |
    +---- security-scan
    |
    +---- push-registry
    |
    +---- deploy-staging
    |
    +---- approval
    |
    +---- deploy-production
```

Example pipeline:

```yaml
stages:
  - validate
  - test
  - build
  - security
  - publish
  - deploy


variables:
  IMAGE_NAME: $CI_REGISTRY_IMAGE/wso2-mi


validate:
  stage: validate
  image: maven:3.9-eclipse-temurin-17
  script:
    - mvn validate


test:
  stage: test
  image: maven:3.9-eclipse-temurin-17
  script:
    - mvn test


build:
  stage: build
  image: maven:3.9-eclipse-temurin-17
  script:
    - mvn clean package
  artifacts:
    paths:
      - "**/target/*.car"


docker:
  stage: build
  image: docker:27
  services:
    - docker:27-dind
  script:
    - docker build -t "$IMAGE_NAME:$CI_COMMIT_SHA" .
    - docker push "$IMAGE_NAME:$CI_COMMIT_SHA"


security:
  stage: security
  image:
    name: aquasec/trivy:latest
    entrypoint: [""]
  script:
    - trivy image "$IMAGE_NAME:$CI_COMMIT_SHA"


publish:
  stage: publish
  script:
    - echo "Publish production artifact"


deploy_production:
  stage: deploy
  when: manual
  script:
    - ./scripts/deploy-production.sh
```

For your environment, I'd replace the generic deployment script with an SSH-based deployment to the Docker host or a controlled GitOps mechanism.

---

# 13. Image Security

Do **not** use:

```yaml
image: wso2/wso2mi:latest
```

Use:

```yaml
image: wso2/wso2mi:4.7.0
```

Then, ideally, promote an immutable digest into production:

```yaml
image: wso2/wso2mi@sha256:<verified-digest>
```

The official repository currently lists `4.7.0` as a supported tag. [Docker Hub](https://hub.docker.com/r/wso2/wso2mi?utm_source=chatgpt.com)

The CI pipeline should perform:

```text
Docker build
       |
       v
Trivy scan
       |
       v
SBOM
       |
       v
Image signing
       |
       v
Registry
       |
       v
Production
```

---

# 14. Secrets

Never put this into Git:

```toml
password = "MySuperPassword"
secret = "abc123"
```

Instead:

```text
Docker Secrets
        or
External Secret Manager
        |
        v
Environment / runtime configuration
```

At minimum:

```text
POSTGRES_PASSWORD
ICP_RUNTIME_SECRET
KAFKA_PASSWORD
TLS_PRIVATE_KEY
WSO2_ADMIN_PASSWORD
```

must live outside Git.

WSO2 also recommends using Secure Vault for encrypted configuration secrets in production. [MI Documentation](https://mi.docs.choreolabs.com/en/4.6.0/install-and-setup/setup/deployment-best-practices/security-guidelines-for-production-deployment/)

---

# 15. TLS

Production should have TLS at **both boundaries**.

```text
Client
  |
 HTTPS
  |
NGINX
  |
 HTTPS
  |
WSO2 MI
```

And:

```text
MI
 |
 HTTPS
 |
ICP
```

The default WSO2 certificates must not remain in production. WSO2 explicitly recommends replacing the default keystores and certificates. [MI Documentation](https://mi.docs.choreolabs.com/en/4.6.0/install-and-setup/setup/deployment-best-practices/security-guidelines-for-production-deployment/)

---

# 16. Network Segmentation

I'd create three Docker networks:

```text
edge
 |
 +-- nginx


integration
 |
 +-- MI
 +-- PostgreSQL
 +-- Kafka


management
 |
 +-- MI
 +-- ICP
```

Only:

```text
80/443
```

should be publicly exposed.

Never:

```text
5432
9092
9201
9164
9445
```

to the public Internet.

---

# 17. Management API

This is particularly important.

WSO2 states that the MI Management API can perform administrative operations, including actions that can result in code execution. Therefore it should be treated as a **high-trust administrative interface**. [MI Documentation](https://mi.docs.choreolabs.com/en/4.6.0/install-and-setup/setup/deployment-best-practices/security-guidelines-for-production-deployment/)

The production firewall should effectively implement:

```text
Internet
   X
   |
9201 / 9164

ICP
   |
   +----> 9164
```

And:

```toml
make_non_admin_users_read_only = true
```

should be considered where appropriate to reduce the management attack surface. [MI Documentation](https://mi.docs.choreolabs.com/en/4.6.0/install-and-setup/setup/deployment-best-practices/security-guidelines-for-production-deployment/)

---

# 18. Health Checks

NGINX:

```text
GET /
```

MI:

```text
GET /health
```

or the appropriate MI health endpoint for the deployed configuration.

ICP:

```text
HTTPS :9446
```

Infrastructure:

```text
Docker healthcheck
```

The monitoring hierarchy becomes:

```text
Docker
  |
  +-- container health
        |
        +-- MI
        +-- ICP
        +-- PostgreSQL
        +-- Kafka
        +-- NGINX
```

---

# 19. Observability

I would integrate this with the monitoring stack you already use:

```text
WSO2 MI
 |
 +---- Metrics
 |
 +---- Logs
 |
 +---- Traces
       |
       v
OpenTelemetry
       |
       +---- Prometheus
       +---- Grafana
       +---- Loki
       +---- Tempo
```

The current WSO2 Integration Platform architecture explicitly supports OpenTelemetry and integration with external observability systems. [Choreo Labs | Trusted AI Governance](https://choreolabs.com/integration-platform/docs/integrator/platform-overview?utm_source=chatgpt.com)

ICP itself provides runtime visibility, health information, logs and metrics, but it should complement rather than replace your infrastructure observability stack. [Choreo Labs | Trusted AI Governance](https://choreolabs.com/integration-platform/docs/integrator/icp?utm_source=chatgpt.com)

---

# 20. Production Database Layout

I recommend **not** putting everything into one PostgreSQL database/schema.

Instead:

```text
PostgreSQL
│
├── icp_database
│
├── icp_credentials
│
├── mi_coordination
│
└── business_database
```

ICP's current production documentation supports PostgreSQL and specifically separates its main metadata database from its credentials database. [Choreo Labs | Trusted AI Governance](https://choreolabs.com/integration-platform/docs/integrator/icp/install-icp?utm_source=chatgpt.com)

---

# 21. Backup Strategy

At minimum:

```text
PostgreSQL
   |
   +-- daily full backup
   +-- WAL/PITR
   +-- encrypted backup
   +-- off-host copy


WSO2
   |
   +-- deployment.toml
   +-- certificates
   +-- integration artifacts
   +-- Docker configuration


ICP
   |
   +-- database
   +-- configuration
```

Do **not** consider Docker volumes alone a backup strategy.

---

# 22. Production Deployment Sequence

I would deploy in this order:

### Phase 1 — Infrastructure

```text
Docker
PostgreSQL
Kafka
NGINX
```

### Phase 2 — WSO2

```text
MI 4.7.0
ICP
```

### Phase 3 — Security

```text
TLS
Secrets
Firewall
Management API restrictions
```

### Phase 4 — Development

```text
VS Code
MI extension
Git repository
```

### Phase 5 — Integration

```text
REST
  ↓
PostgreSQL
  ↓
Kafka
```

### Phase 6 — CI/CD

```text
GitLab
  ↓
Build
  ↓
Test
  ↓
Scan
  ↓
Registry
  ↓
Production
```

### Phase 7 — Observability

```text
Prometheus
Grafana
Loki
Tempo
OpenTelemetry
```

---

# 23. Final Production Architecture

The resulting system should look like this:

```text
                         ┌──────────────────┐
                         │     Clients      │
                         └────────┬─────────┘
                                  │
                                HTTPS
                                  │
                         ┌────────▼─────────┐
                         │      NGINX       │
                         │ Reverse Proxy    │
                         └────────┬─────────┘
                                  │
                              HTTPS :8253
                                  │
                    ┌─────────────▼─────────────┐
                    │      WSO2 MI 4.7.0       │
                    │                           │
                    │ REST API                  │
                    │ Routing                   │
                    │ Transformation            │
                    │ Error Handling             │
                    └───────┬─────────┬─────────┘
                            │         │
                            │         │
                         JDBC      Kafka
                            │         │
                  ┌─────────▼───┐ ┌──▼────────┐
                  │ PostgreSQL  │ │   Kafka   │
                  └─────────────┘ └───────────┘


              ┌─────────────────────────────────┐
              │       MANAGEMENT NETWORK       │
              │                                 │
              │        ┌──────────────┐         │
              │        │ ICP 2.x      │         │
              │        │              │         │
              │        │ :9446 UI/API │         │
              │        │ :9445 MI     │         │
              │        └──────┬───────┘         │
              │               │                 │
              │          heartbeat              │
              │               │                 │
              │          ┌────▼────┐            │
              │          │ MI      │            │
              │          │ Runtime │            │
              │          └─────────┘            │
              └─────────────────────────────────┘


                    DEVELOPMENT / DELIVERY

        ┌──────────────┐
        │    VS Code   │
        │ MI Extension │
        └──────┬───────┘
               │
              Git
               │
        ┌──────▼───────┐
        │    GitLab    │
        │     CI/CD    │
        └──────┬───────┘
               │
        ┌──────▼───────┐
        │ Trivy / SBOM │
        └──────┬───────┘
               │
        ┌──────▼───────┐
        │   Registry   │
        └──────────────┘
```

## My final recommendation

**Use WSO2 Micro Integrator 4.7.0 as the runtime, Docker as the deployment platform, current ICP 2.x as the management plane, NGINX as the only public entry point, PostgreSQL and Kafka on private networks, and GitLab CI/CD for immutable image-based delivery.**

The one thing I would **not** do is blindly use `wso2/wso2-integration-control-plane:latest` for production. The public Docker image is a legacy ICP/dashboard implementation using port 9743, whereas the current ICP architecture uses 9446/9445 and supports MI 4.7.0. [Docker Hub](https://hub.docker.com/r/wso2/wso2-integration-control-plane)

That distinction is exactly the kind of thing that can turn a seemingly correct WSO2 deployment into a painful production migration later.

**The next practical step should be to build the actual repository** — `docker-compose.yml`, MI `Dockerfile`, `deployment.toml`, NGINX configuration, PostgreSQL initialization, Kafka configuration, sample REST→PostgreSQL→Kafka integration, GitLab CI pipeline, security configuration, and a production `README.md` — with the ICP installation isolated so that we can plug in the exact WSO2 ICP distribution/version without making up an unsupported Docker image.
