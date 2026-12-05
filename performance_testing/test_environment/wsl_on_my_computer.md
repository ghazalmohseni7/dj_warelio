# Test Environment

## 1. Overview

This document describes the hardware, operating system, containerization infrastructure, application stack, and network configuration used for performance testing of the Warelio application.

The testing environment consists of:

- A Windows 10 host machine.
- Ubuntu 24.04 running through WSL2.
- Docker Engine running directly inside WSL2.
- A Django-based backend application.
- PostgreSQL and RabbitMQ services.
- Nginx as the reverse proxy.
- Locust as the load-testing tool.

The backend services and Locust run in separate Docker Compose projects but share the same Docker network and physical host machine.

---

## 2. Host Machine

| Component | Specification |
|---|---|
| Operating System | Windows 10 Enterprise |
| Windows Version | 2009 |
| Architecture | 64-bit |
| CPU | Intel Core i7-6700HQ @ 2.60 GHz |
| Physical CPU Cores | 4 |
| Logical Processors | 8 |
| Total Physical Memory | Approximately 12 GB |

### 2.1 WSL Configuration

The application and Docker Engine run inside Windows Subsystem for Linux (WSL2).

| Component | Specification |
|---|---|
| WSL Version | 2 |
| Linux Distribution | Ubuntu 24.04.3 LTS |
| Distribution Codename | Noble Numbat |
| Kernel | 6.18.33.2-microsoft-standard-WSL2 |
| Architecture | x86_64 |
| Available Logical Processors | 8 |

### 2.2 WSL Resource Availability

The following values were obtained using `free -h` and `nproc`.

| Resource | Value |
|---|---:|
| Total Memory | 5.7 GiB |
| Used Memory | 1.1 GiB |
| Available Memory | 4.7 GiB |
| Total Swap | 2.0 GiB |
| Used Swap | 0 B |
| Logical Processors | 8 |

These values represent a point-in-time snapshot and may change during load testing.

No custom `.wslconfig` configuration has been confirmed.

---

## 3. Containerization Infrastructure

Docker Engine is installed and running directly inside Ubuntu on WSL2.

Docker Desktop is not part of the confirmed configuration.

### 3.1 Docker Versions

| Component | Version |
|---|---|
| Docker Engine | 28.3.3 |
| Docker API | 1.51 |
| Docker Compose | 2.39.1 |
| containerd | 1.7.27 |
| runc | 1.2.5 |

### 3.2 Docker Configuration

| Property | Value |
|---|---|
| Operating System | Ubuntu 24.04.3 LTS |
| Architecture | x86_64 |
| Storage Driver | overlay2 |
| Cgroup Driver | systemd |
| Cgroup Version | 2 |
| Logging Driver | json-file |
| Default Runtime | runc |
| Docker Context | default |
| Docker Root Directory | /var/lib/docker |
| Docker Socket | unix:///var/run/docker.sock |
| Available CPUs | 8 |
| Available Memory | 5.736 GiB |

---

## 4. Application Stack

The backend application is built with Django and runs inside a Docker container.

### 4.1 Application Versions

| Component | Version |
|---|---|
| Python (Backend) | 3.10.22 |
| Django | 5.2.1 |
| Gunicorn | 23.0.0 |
| PostgreSQL | 14.25 |
| RabbitMQ | 3.12.14 |
| Nginx | 1.31.10 |
| Python (Locust) | 3.11.18 |
| Locust | 2.47.0 |

### 4.2 Backend Runtime

The backend application runs using Gunicorn.

Startup command:

```bash
gunicorn dj_warelio.wsgi:application -b 0.0.0.0:8001
```

The application listens on port `8001` inside its container.

The exact Gunicorn worker configuration should be documented separately if it is customized in the entrypoint or application startup scripts.

---

## 5. Backend Docker Services

The backend Docker Compose project contains four services.

| Service | Container Name | Image / Runtime | Published Port |
|---|---|---|---|
| PostgreSQL | warelio-db | postgres:14 | 5434:5432 |
| RabbitMQ | warelio-pubsub | rabbitmq:3.12-management | 5672:5672, 15672:15672 |
| Django Backend | dj-warelio | Python 3.10 application | 8001:8001 |
| Nginx | nginx-dj-warelio | Nginx 1.31.10 | 80:80 |

### 5.1 PostgreSQL

- Database: PostgreSQL 14.
- Container name: `warelio-db`.
- Internal port: `5432`.
- Host-published port: `5434`.
- Persistent data volume: `psql_data`.
- Health check: `pg_isready`.

### 5.2 RabbitMQ

- Version: 3.12.14.
- Container name: `warelio-pubsub`.
- AMQP port: `5672`.
- Management UI port: `15672`.
- Persistent data volume: `rabbitmq_data`.
- Health check: `rabbitmq-diagnostics ping`.

### 5.3 Django Backend

- Container name: `dj-warelio`.
- Python version: 3.10.22.
- Django version: 5.2.1.
- Gunicorn version: 23.0.0.
- Internal application port: `8001`.
- Static files are mounted through a Docker volume.

### 5.4 Nginx

- Container name: `nginx-dj-warelio`.
- Version: 1.31.10.
- Internal port: `80`.
- Host-published port: `80`.
- Acts as a reverse proxy in front of the Django application.
- Serves static files directly from the mounted static directory.

---

## 6. Locust Docker Service

Locust runs in a separate Docker Compose project.

| Property | Value |
|---|---|
| Container Name | warelio-locust |
| Python Version | 3.11.18 |
| Locust Version | 2.47.0 |
| Internal Port | 8089 |
| Host-Published Port | 8089 |
| Execution Mode | Standalone |
| Web UI Host | 0.0.0.0 |

Startup command:

```bash
locust -f locustfile.py --web-host 0.0.0.0
```

Locust runs inside its own container and connects to the backend through the shared Docker network.

---

## 7. Docker Network Configuration

The backend and Locust services use the same Docker bridge network.

| Property | Value |
|---|---|
| Network Name | warelio_warelio-network |
| Driver | bridge |
| Scope | local |
| Subnet | 172.18.0.0/16 |
| Gateway | 172.18.0.1 |
| IPv6 | Disabled |
| Internal Network | No |

### 7.1 Connected Containers

The following containers are attached to the network:

| Container | IPv4 Address |
|---|---|
| warelio-pubsub | 172.18.0.2 |
| warelio-db | 172.18.0.3 |
| dj-warelio | 172.18.0.4 |
| nginx-dj-warelio | 172.18.0.5 |
| warelio-locust | 172.18.0.6 |

These addresses represent the network inspection snapshot. Container IP addresses may change after recreation.

The containers communicate using Docker service/container DNS names rather than relying on fixed IP addresses.

---

## 8. Request Routing

Locust sends requests to Nginx rather than directly to Gunicorn.

**Configured Locust target:**

```text
http://nginx-dj-warelio
```

**Request flow:**

```text
Locust
   |
   v
Nginx (nginx-dj-warelio:80)
   |
   v
Gunicorn (dj-warelio:8001)
   |
   v
Django Application
   |
   +---- PostgreSQL
   |
   +---- RabbitMQ (when required)
```

Nginx forwards application requests to:

```text
http://dj-warelio:8001
```

Static file requests under `/static/` are served directly by Nginx.

### Performance Testing Implications

Since Locust sends requests through Nginx, measured response times include the processing overhead of:

- Nginx reverse proxy.
- Gunicorn.
- Django request handling.
- Database operations, when required by the tested endpoint.
- Other application dependencies, when required.

Therefore, the results represent the performance of the complete request path rather than Django in isolation.

---

## 9. Container Resource Configuration

The following values were obtained using Docker inspection:

| Container | NanoCPUs | Memory Limit |
|---|---:|---:|
| dj-warelio | 0 | 0 |
| warelio-locust | 0 | 0 |
| nginx-dj-warelio | 0 | 0 |
| warelio-db | 0 | 0 |
| warelio-pubsub | 0 | 0 |

A value of `0` means no explicit per-container CPU or memory limit is configured through these Docker settings.

All containers share the resources available to the WSL2 environment.

Consequently, CPU and memory consumption by Locust can affect the resources available to the backend services, and vice versa.

---

## 10. Initial Container Resource Snapshot

The following measurements were collected using:

```bash
docker stats --no-stream
```

| Container | CPU Usage | Memory Usage | Memory % | PIDs |
|---|---:|---:|---:|---:|
| warelio-locust | 5.29% | 79.82 MiB | 1.36% | 1 |
| nginx-dj-warelio | 1.30% | 12.05 MiB | 0.21% | 9 |
| dj-warelio | 98.22% | 91.21 MiB | 1.55% | 5 |
| warelio-db | 1.04% | 22.40 MiB | 0.38% | 7 |
| warelio-pubsub | 0.21% | 121.80 MiB | 2.07% | 38 |

**Important notes:**

- These values are a single point-in-time snapshot, not average or peak measurements.
- Docker CPU percentages are expressed relative to one CPU equivalent. Therefore, a value close to 100% represents approximately one logical CPU being fully utilized, not the entire machine.
- The reported memory limit is the available Docker/WSL memory, not a separately configured limit for each container.

These measurements should not be treated as baseline performance results.

---

## 11. Testing Architecture and Limitations

The current testing environment has the following characteristics:

1. Locust and the backend application run on the same physical host.
2. Both services share the same WSL2 resource pool.
3. Locust communicates with the backend through Nginx.
4. All application services run in Docker containers.
5. No explicit per-container CPU or memory limits are configured.
6. Locust currently runs in standalone mode.
7. PostgreSQL and RabbitMQ are included in the backend environment.

### Important Considerations

Because the load generator and application share the same machine, high Locust resource consumption may influence backend performance.

For this reason, CPU and memory utilization should be monitored during test execution, especially when increasing the number of concurrent users.

The current setup is suitable for controlled local performance experiments, but its results should not automatically be interpreted as the capacity of an independently deployed production environment.

---

## 12. Information to Record During Future Tests

The following information belongs to individual test runs rather than the static environment configuration:

- Date and time of execution.
- Locust user count.
- Spawn rate.
- Test duration.
- Tested endpoints.
- Initial database state.
- Application and container resource utilization during the test.
- Locust response-time statistics.
- Failure count and error details.
- Whether the test was executed against a warm or cold application/database state.

These details should be recorded in the corresponding baseline, load, stress, spike, or capacity test documentation.

---

**Document Status:** Environment configuration documented.  
**Last Updated:** 2026-12-05