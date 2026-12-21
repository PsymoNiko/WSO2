# **WSO2 ESB – Technical Evaluation & Deployment Guide**

## **1. Introduction**

**WSO2** is an enterprise integration platform that provides Enterprise Service Bus (ESB), API integration, message routing, data transformation, and connectivity between distributed systems.

For a modern deployment, I recommend evaluating **WSO2 Micro Integrator (MI)** rather than starting with the legacy WSO2 ESB architecture.

The evaluation covers three main components:

**Development Layer**

## **VS Code Extension**

Design, develop, test and debug integrations

**Runtime Layer**

## **WSO2 Micro Integrator**

Execute APIs, message routing and transformations

**Management Layer**

## **Integration Control Plane**

Centralized management and runtime monitoring

## **2. Docker Deployment**

Official Docker Image

The official Docker image is:

`wso2/wso2mi`

Version to evaluate: `4.7.0`.

[WSO2 Integrator: MI - Visual Studio Marketplace](https://images.openai.com/static-rsc-4/qMZg01Uol6mdH5CrlDhDA2QG7uj0pRPk0CI-7Gm1BObSBp8Ty81oC0SITtiBmMT9kxKI1yeDmM-wYXa0ClPyFknZ89F9GJ5OCSl9Os7YgWytnWoYsNN9tNpXeBnSnzijbz3lYU3j6KcJyGYe3Bwi8ws3T9jPQarpWAhd9abgeQo?purpose=inline)

**WSO2 Micro Integrator**

Containerized integration runtime

[Official Docker Hub Repository](https://hub.docker.com/r/wso2/wso2mi?utm_source=chatgpt.com)

### **Self-hosted Docker Compose setup**

The runnable single-host setup builds a WSO2 MI image from the official `4.7.0` image, deploys artifacts from `mi/artifacts/`, and routes local HTTP traffic through NGINX. Run `docker compose -f docker-compose-ready.yml up --build -d` to add the WSO2 Integration Control Plane `2.1.0` image; its NGINX HTTPS URL is `https://localhost:8443/login/` after creating the local TLS certificate. Follow [the Docker deployment guide](docs/docker-deployment.md) for setup and runtime registration steps.

The NGINX proxy is bound to `127.0.0.1` by default. MI management ports are not published to the host. This setup is for local evaluation, not public production traffic.

For the production-oriented multi-service Compose template, see [Production Docker Compose deployment](docs/production-deployment.md). It requires operator-provided ICP files, TLS certificates, and secret files before startup.

### **Main ports**

| Port | Purpose          |
| ---- | ---------------- |
| 8290 | HTTP transport   |
| 8253 | HTTPS transport  |
| 9201 | Management HTTP  |
| 9164 | Management HTTPS |

Management interfaces should not be exposed publicly.

## **3. Management Dashboard**

WSO2 has different generations of management interfaces.

### **A. Integration Control Plane**

Recommended for evaluation

[Centralized Control of All Integrations](https://images.openai.com/static-rsc-4/vLijiJfqEzL0aHI7JBku2_c6xwjs8PRmZkJJ6mQIxx0ZijaZhSmfDO5fBusDpgwBxbujZXCId9adGahWHZwR-MctmpgJznSy4jZo-j9VGKeQfXwI65CClZTPb1KTSfm6R6L9AxNwIsHwXPv_ArfenD0dcu2_LjvmjkF8vpGRasE?purpose=inline)

[wso2.com](https://wso2.com/integration-platform/monitoring-and-management/?utm_source=chatgpt.com)

The Integration Control Plane provides centralized management capabilities.

Key features:

- Runtime instance monitoring.
- Integration artifact visibility.
- Centralized management.
- Multi-instance administration.
- Integration deployment visibility.

Resources:

- [Integration Control Plane Docker Image](https://hub.docker.com/r/wso2/wso2-integration-control-plane?utm_source=chatgpt.com)
- [Official Documentation](https://mi.docs.wso2.com/en/latest/?utm_source=chatgpt.com)

### **B. Legacy MI Dashboard**

[Micro Integrator Dashboard - WSO2 API Manager Documentation 4.2.0](https://images.openai.com/static-rsc-4/PMpEVoxlAYAjkuvIH6pZDVyIXnPpz5SVnIDRrRQ8IMC1IJhxc6uSVb9XcRQD0Q3E4ab3s2s9_0YDJqArBi_-HEnWxA_TGMPxJ9U7dYXRK04pb1p5H0L3RJS0SbGjbDGNFUqL3xVCFQAKlreRPQ0l-BBjLgPv5393uJKIJRxfFWg?purpose=inline)

[apim.docs.wso2.com](https://apim.docs.wso2.com/en/4.2.0/observe/mi-observe/working-with-monitoring-dashboard/?utm_source=chatgpt.com)

The older MI Dashboard was designed for previous generations of Micro Integrator.

Its Docker image is:

`wso2/wso2mi-dashboard`

This is not my preferred choice for a new deployment.

[Legacy Dashboard Docker Repository](https://hub.docker.com/r/wso2/wso2mi-dashboard?utm_source=chatgpt.com)

## **4. VS Code Development Environment**

Official Development Extension

**WSO2 Integrator: MI**

[Route and Transform messages - WSO2 Integrator: MI Documentation 4.5.0](https://images.openai.com/static-rsc-4/N0f7rr-87kVpfsNouh1tshWSnbHd0j-8Ikdz3MACsoaei30y0qIIVNLTCsx0nHpPimEjLpgizAUTf9CTmm5C1WsFMfVM3G8UyhAe9jqqnJ3bkhBvu9fQGOAhJ7-ad5dB_NBzHrwGy-vlITe8SrkJ5HWqUJbD82cOYoQnYBYKHfw?purpose=inline)

[Mediation Debugging - WSO2 Integrator: MI Documentation 4.5.0](https://images.openai.com/static-rsc-4/rmXXLB463wTb6Rn3kjChortl7A0vpU0x9e85ov2TZIc7tsFBrw-XKg_RiF9qkNxo8x7Iq4-vcQtm4S6rNMmD3T6BNvJ-7px7IHW7yYDKPHgve_fUlbn7QJo80b-ZYHl1ao45DYDbBy0gaf52GvzsGU7tBOuw9tGoVKAM0Y9t9r4?purpose=inline)

[WSO2 Integrator: MI for VSCode Overview - WSO2 Integrator: MI Documentation 4.5.0](https://images.openai.com/static-rsc-4/0zdijNHDF5dBv93j2kxgsArsEQdikTK70nUKkzVWqFBzdikHeVo9weQpnSaYeTqFHuD-DeonkVfUxeOgmb76KWI60_es_YQbTypipi-VVo8SS_hhwc8G5T9X0FpL0X1YHGl-zFNb53p21m0dAiqmdAaG3kORRkd8Ri6ehAujqGU?purpose=inline)

11

This extension provides an IDE-based environment for developing integration solutions.

### **Main capabilities**

| Feature          | Description                       |
| ---------------- | --------------------------------- |
| Visual Designer  | Graphical integration development |
| Project Explorer | Integration artifact management   |
| REST API         | Build REST APIs                   |
| Proxy Services   | Create proxy services             |
| Sequences        | Define integration flows          |
| Connectors       | Integrate external services       |
| Debugger         | Debug mediation flows             |
| Testing          | Test integration components       |
| Build & Deploy   | Package and deploy artifacts      |

### **Installation and source code**

- [VS Code Marketplace](https://marketplace.visualstudio.com/items?itemName=WSO2.micro-integrator\&utm_source=chatgpt.com)
- [GitHub Repository](https://github.com/wso2/mi-vscode?utm_source=chatgpt.com)
- [WSO2 MI Documentation](https://mi.docs.wso2.com/en/latest/?utm_source=chatgpt.com)

### **AI Integration**

WSO2 Integrator Copilot is another interesting capability.

It can assist with:

- Generating integration artifacts.
- Explaining existing integrations.
- Creating connectors.
- Generating data mappings.
- Supporting integration development.

Documentation: [WSO2 Integrator Copilot](https://mi.docs.wso2.com/en/latest/develop/mi-for-vscode/wso2-integrator-copilot/overview/?utm_source=chatgpt.com).

## **5. Proposed Infrastructure Architecture**

For a scalable deployment, I recommend separating development, runtime, management, and observability.

## **WSO2 Integration Platform**

**Developer Workstation**

VS Code + MI Extension + Git

Git / CI-CD / Artifact Deployment

**Docker Environment**

**MI Node 1**

Runtime

**MI Node 2**

Runtime

**Integration Control Plane**

Central Management

**PostgreSQL**

Control Plane database, if required by configuration

**Observability Stack**

Prometheus + Grafana + Loki + OpenTelemetry

### **Production considerations**

- Nginx as a reverse proxy.
- TLS encryption.
- Secure management interfaces.
- Secrets management.
- Docker health checks.
- Resource limits.
- Centralized logging.
- Metrics and distributed tracing.
- CI/CD automation.
- Backup and recovery strategy.

## **6. Recommended Evaluation Scenarios**

To understand whether WSO2 is suitable for our infrastructure, I recommend implementing these practical scenarios.

| Scenario                   | Objective                    |
| -------------------------- | ---------------------------- |
| REST API → PostgreSQL      | Database integration         |
| REST API → Kafka           | Message publishing           |
| JSON → XML                 | Data transformation          |
| API → External API         | Service orchestration        |
| Multiple APIs → Single API | API aggregation              |
| Error handling             | Retry and fault management   |
| Authentication             | Secure service communication |

These scenarios will help evaluate WSO2 beyond simply installing and running the platform.

## **7. Technology Stack Summary**

| Component           | Recommended Technology     |
| ------------------- | -------------------------- |
| Integration Runtime | WSO2 Micro Integrator 4.7  |
| Containerization    | Docker / Docker Compose    |
| Management          | Integration Control Plane  |
| Development         | VS Code MI Extension       |
| Reverse Proxy       | Nginx                      |
| Database            | PostgreSQL, where required |
| Monitoring          | Prometheus + Grafana       |
| Logging             | Loki                       |
| Tracing             | OpenTelemetry              |
| CI/CD               | GitLab CI / GitHub Actions |
| Source Control      | Git                        |

## **8. Implementation Scope**

Before starting implementation, we should establish the deployment requirements.

**Deployment environment**

Docker Compose – Single Server

Kubernetes

Docker for Development + Kubernetes for Production

**Management interface**

Integration Control Plane

Runtime and Management API only

Both

**Project objective**

Learning and Technical Lab

Production Deployment

Technical Evaluation and ESB Comparison

**Required integrations**

REST API, PostgreSQL, Kafka, Nginx

Prepare Implementation Plan

**My recommendation:** Build a complete working WSO2 lab first, with Docker Compose, VS Code development tools, Integration Control Plane, Nginx, and observability. Once the integration workflows are validated, move toward a production deployment.

The goal should be a maintainable integration platform, not just another running Docker container.
