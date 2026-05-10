# DevOps Sandbox Platform

A self-service platform for spinning up isolated, short-lived temporary environments, complete with dynamic routing, health monitoring, and chaos engineering capabilities.

## Architecture

```text
User/API Request 
       │
       ▼
 ┌─────────────┐       ┌─────────────────┐       ┌─────────────────┐
 │ Control API │──────▶│  Docker Engine  │       │ Cleanup Daemon  │
 │  (Python)   │       │ (Network/Vols)  │       │ (Bash / Cron)   │
 └─────────────┘       └─────────────────┘       └─────────────────┘
       │                        │                         │
       │ updates config         │ creates                 │ watches TTL
       ▼                        ▼                         ▼
 ┌─────────────┐       ┌─────────────────┐       ┌─────────────────┐
 │ Nginx Proxy │──────▶│ Isolated Env A  │       │ State Files     │
 │ (Container) │       │ (nginx/app)     │       │ (envs/*.json)   │
 └─────────────┘       └─────────────────┘       └─────────────────┘
                                ▲
                                │ polls
                       ┌─────────────────┐
                       │ Health Monitor  │
                       └─────────────────┘ 
```

## Prerequisites

- Linux/macOS or Windows (with WSL/Git Bash)
- Docker & Docker Compose
- Python 3.x
- `make` utility installed

---

# Quick Start (Under 5 Commands)

1. Clone the repository and navigate to the root directory.

2. Start the core infrastructure (Nginx, API, Daemon, Poller):

```bash
make up
```

## Create Your First Environment

Create your first environment (follow the prompts):

```bash
make create
```

Access the generated `*.localhost` URL in your browser.

---

## Wipe Everything Clean

Wipe everything clean when done:

```bash
make clean
```

---

# Demo Walkthrough Sequence

## 1. Create

Run `make create` to spin up a new container.

```bash
make create
```

---

## 2. Deploy

The app automatically deploys via the `create_env.sh` script, attaching to the proxy network.

---

## 3. Check Health

Run the following command to view real-time polling logs for the active environment:

```bash
make health
```

---

## 4. Simulate Outage

Kill the container with:

```bash
make simulate ENV=<id> MODE=crash
```

---

## 5. Observe

Check `make health` to see the status drop to a non-200 failure.

---

## 6. Recover

Bring the environment back online with:

```bash
make simulate ENV=<id> MODE=recover
```

---

## 7. Auto-Destroy

Wait for the TTL to expire and observe the cleanup daemon reap the environment, or manually destroy it with:

```bash
make destroy ENV=<id>
```

# Known Limitations

- Hardcoded to use `nginx:alpine` as the default demo application.

- Log shipping uses **Approach A (file redirection)**, which is lightweight but less robust than a dedicated Fluentd/Loki stack for production use.

- `.localhost` routing depends on the host OS properly resolving localhost subdomains (works out-of-the-box on most modern Windows/macOS/Ubuntu systems).