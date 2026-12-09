# Loki setup

## How I started the stack
```bash
cd monitoring
docker compose up -d
docker compose ps
```
Grafana runs at http://localhost:3000. I added a Loki data source with the URL `http://loki:3100`.

## Labels applied
Promtail discovers the Docker container that Nomad starts (name `nginx-<alloc id>`) and attaches:
- `job=nginx-app`
- `service=nginx-app`
- `container=nginx-<alloc id>`
- `nomad_alloc_id=<alloc id>`

Loki also adds `service_name` by itself.

## LogQL queries and results
1. `{job="nginx-app"}` returned 9 lines: 3 x 200 (curl), 3 x 404 (curl on /missing-page) and 3 x 304 (browser).
2. `{job="nginx-app"} |= " 404 "` returned only the 3 requests for /missing-page.

## Problems and fixes
1. `compose up -d` was not found. The command is `docker compose up -d`.
2. Grafana could not reach Loki with `localhost`. Grafana runs inside Docker, so the data source URL must be `http://loki:3100`.
3. My first query was missing its closing quote. Closing it (`{job="nginx-app"}`) fixed it.
