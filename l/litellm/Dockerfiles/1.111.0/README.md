# LiteLLM — Docker Image (ppc64le / UBI 9.8)

| Field | Value |
|---|---|
| Package | [litellm](https://github.com/BerriAI/litellm) |
| Version | v1.111.0 |
| Base OS | `registry.access.redhat.com/ubi9/ubi-minimal` |
| Architecture | ppc64le |
| Proxy port | 4000 |
| Maintainer | Amit Kumar \<amit.kumar282@ibm.com\> |

---

## Prerequisites

- Docker installed and running
- Access to `registry.access.redhat.com` (Red Hat UBI images)
- Access to `https://wheels.developerfirst.ibm.com` (IBM ppc64le wheel index)
- Patch file `litellm_v1.111.0_ubi_9.8.patch` present alongside the `Dockerfile`

---

## Files

```
.
├── Dockerfile
├── litellm_v1.111.0_ubi_9.8.patch   # watsonx pass-through + pyproject.toml ppc64le adjustments
├── litellm_v1.111.0_ubi_9.8.sh      # bare-metal build/test script (non-Docker)
└── README.md
```

---

## Build

```bash
docker build -t litellm:v1.111.0 .
```

### Override build arguments (optional)

```bash
docker build \
  --build-arg PACKAGE_VERSION=v1.111.0 \
  --build-arg IBM_WHEEL_INDEX=https://wheels.developerfirst.ibm.com/ppc64le/linux \
  -t litellm:v1.111.0 .
```

---

## Test

### 1. Sanity check — version and core imports

```bash
docker run --rm --entrypoint sh litellm:v1.111.0 -c "
  /opt/venv/bin/python -c \"
import importlib.metadata
print('litellm version:', importlib.metadata.version('litellm'))
import litellm
import litellm.proxy.proxy_server
print('core imports OK')
\"
"
```

Expected output:
```
litellm version: 1.111.0
core imports OK
```

### 2. Start the proxy

> **Note:** v1.111.0 enforces a master key at startup. Use one of the options below.

**Option A — Production (recommended):**
```bash
docker run -d --name litellm-test -p 4000:4000 \
  -e LITELLM_MASTER_KEY="sk-$(openssl rand -hex 32)" \
  litellm:v1.111.0
```

**Option B — Local development only:**
```bash
docker run -d --name litellm-test -p 4000:4000 \
  -e LITELLM_DANGEROUSLY_PERMIT_WEAK_OR_UNSET_MASTER_KEY=true \
  litellm:v1.111.0
```

### 3. Health checks

```bash
# Wait for startup
sleep 15

# Liveness
curl -s http://localhost:4000/health/liveliness

# Readiness
curl -s http://localhost:4000/health/readiness
```

### 4. Verify proxy is serving

```bash
curl -s http://localhost:4000/models | python3 -m json.tool | head -20
```

### 5. Check proxy logs

```bash
docker logs litellm-test 2>&1 | tail -20
```

### 6. Cleanup

```bash
docker rm -f litellm-test
```

---

## Image details

| Metric | Value |
|---|---|
| Final image size | ~617 MB |
| Base image | `ubi9/ubi-minimal` |
| Python | 3.12 (system) + `/opt/venv` virtualenv |
| Non-root user | `litellm` (uid 1000, gid 1000) |
| Entrypoint | `litellm` CLI from `/opt/venv/bin` |

## Patch applied

`litellm_v1.111.0_ubi_9.8.patch` applies two changes:

1. **`litellm/proxy/pass_through_endpoints/pass_through_endpoints.py`** — watsonx pass-through post-call success hook
2. **`pyproject.toml`** — removes `litellm-enterprise` (proprietary, not publicly available) and replaces `pyroscope-io` with `prisma` (pyroscope has no ppc64le wheels)
