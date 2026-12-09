DevOps Intern Final Assessment

CI

Name: Omobolanle (Bola) Ajatta
Submission date: 2026-12-09

A containerised NGINX web app taken from source control through CI, orchestrated deployment and log aggregation.

Architecture
 Source (GitHub)  -->  CI (GitHub Actions)  -->  Registry (GHCR)  -->  Nomad + Consul  -->  Loki (via Promtail) --> Grafana
   app/, scripts/      lint, build, test,        image tagged with      runs the container     collects container      query logs
                       publish                   commit SHA and latest  and checks /healthz   logs with labels
I push code to GitHub and open a pull request into main.
GitHub Actions lints, builds and tests the image, and publishes it to GHCR after a merge to main.
Nomad pulls the image from GHCR by its commit-SHA tag and runs it on a dynamic port. Consul registers the service and checks /healthz.
Promtail reads the container's logs, adds labels and ships them to Loki. Grafana queries Loki.
Prerequisites

Tested on Ubuntu (WSL2) with these versions:

Tool	Version
Docker	29.1.3 (with the docker compose plugin)
Nomad	v2.1.1
Consul	v2.1.1
ShellCheck	0.11.0
Git	2.53.0
curl, jq	from apt
Quick Start
bash
git clone https://github.com/Bajatta/devops-intern-final.git && cd devops-intern-final
docker build --build-arg BUILD_SHA=$(git rev-parse --short HEAD) -t nginx-app:local app
docker run -d --name nginx-app -p 8080:8080 nginx-app:local
./scripts/healthcheck.sh
docker rm -f nginx-app
nohup consul agent -dev > /tmp/consul.log 2>&1 &
sudo nohup nomad agent -dev > /tmp/nomad.log 2>&1 &
nomad job run nomad/nginx-app.nomad.hcl
docker compose -f monitoring/docker-compose.yaml up -d

Docker must be running (sudo service docker start on WSL). The page appears at http://localhost:8080 after the third command, and Grafana at http://localhost:3000 (admin / admin) after the last one. In Grafana, add a Loki data source with the URL http://loki:3100, then query {job="nginx-app"} in Explore.

Task 1: Source control
Public repository devops-intern-final, with a .gitignore that excludes .idea/, .vscode/ and other local files.
Incremental commits with conventional messages (feat:, ci:, docs:, chore:).
Work was done on feature/* branches and merged to main through pull requests, each with a self-review comment.
The final state is tagged v1.0.0.

Commit history Pull request #1

Task 2: Linux scripting

Both scripts start with a shebang and set -euo pipefail, pass ShellCheck, and are executable in Git (git ls-files --stage scripts/ shows 100755).

./scripts/sysinfo.sh output:

User: bolan (effective UID: 1000)
Hostname: DESKTOP-AHR714S
Kernel: 6.18.33.1-microsoft-standard-WSL2
Date: 2026-12-08T20:40:55Z
Disk usage:
Filesystem      Size  Used Avail Use% Mounted on
/dev/sdd       1007G  3.3G  953G   1% /
Memory usage:
               total        used        free      shared  buff/cache   available
Mem:           3.7Gi       538Mi       2.8Gi       3.6Mi       474Mi       3.2Gi
Swap:          1.0Gi          0B       1.0Gi
Docker daemon: running

sysinfo output

./scripts/healthcheck.sh [url] defaults to http://localhost:8080, asserts HTTP 200, and exits 0 or 1:

$ ./scripts/healthcheck.sh
OK: http://localhost:8080 returned HTTP 200        (exit code 0)
$ ./scripts/healthcheck.sh http://localhost:8080/missing
FAIL: http://localhost:8080/missing returned HTTP 404 (expected 200)   (exit code 1)
$ ./scripts/healthcheck.sh        # container stopped
FAIL: http://localhost:8080 returned HTTP 000 (expected 200)           (exit code 1)

healthcheck pass and fail

Task 3: Containerisation
Base image nginx:1.27-alpine-slim (pinned, not latest).
app/nginx.conf serves the site on port 8080 and returns 200 on /healthz. Temp and pid files live in /tmp so it can run as a non-root user.
The Dockerfile uses USER nginx, EXPOSE 8080 and a HEALTHCHECK on /healthz.
The BUILD_SHA build argument replaces __BUILD_SHA__ in the served page.
bash
docker build --build-arg BUILD_SHA=$(git rev-parse --short HEAD) -t nginx-app:local app
docker run -d --name nginx-app -p 8080:8080 nginx-app:local
curl -i localhost:8080/
curl -i localhost:8080/healthz
docker images nginx-app:local
docker run --rm nginx-app:local id

Observed: / returns HTTP/1.1 200 OK with the page (name, date and Build: 956a463). /healthz returns HTTP/1.1 200 OK with body ok. Image size: 19.5 MB on disk (5.45 MB content), under the 60 MB limit. The id command prints uid=101(nginx) gid=101(nginx), so NGINX is not running as root.

curl on / healthz and image size Non-root user

Task 4: Continuous integration

.github/workflows/ci.yml runs on pushes and pull requests to main:

Job	What it does
lint	ShellCheck on scripts/, Hadolint on app/Dockerfile
build	Builds the image with BUILD_SHA=${{ github.sha }} and saves it as an artifact
test	Loads that image, starts it, waits for /healthz, then runs scripts/healthcheck.sh (the job fails if it does not return 200)
publish	On pushes to main only, pushes the image to ghcr.io/bajatta/devops-intern-final tagged with the commit SHA and latest

Actions are pinned to major versions. The default token is read-only, and only publish gets packages: write, authenticated with GITHUB_TOKEN (no stored credentials). All four jobs are green on main, and the image is public on GHCR.

PR checks CI green GHCR package

Task 5: Orchestration with Nomad

nomad/nginx-app.nomad.hcl is a service job with one group and one task on the docker driver. The image tag is an HCL variable (image_tag, defaulting to a commit SHA). It uses a dynamic port named http mapped to container port 8080, a Consul service with an HTTP check on /healthz (interval 10s, timeout 2s), an update stanza (max_parallel = 1, min_healthy_time = 10s, healthy_deadline = 2m, auto_revert = true), plus restart and reschedule policies. Resources are 100 MHz CPU and 64 MB memory, as specified.

bash
nomad job validate nomad/nginx-app.nomad.hcl
nomad job plan nomad/nginx-app.nomad.hcl
nomad job run nomad/nginx-app.nomad.hcl
nomad job status nginx-app

Observed: validation succeeded, and the status shows Status = running, Latest Deployment Status = successful, and 1 healthy allocation (ed79172b). Consul reports the check as passing. On the dynamic port it picked (26714), ./scripts/healthcheck.sh http://127.0.0.1:26714 printed OK: http://127.0.0.1:26714 returned HTTP 200.

Nomad status, part 1 Nomad status, part 2 Consul health

Task 6: Log aggregation with Loki

monitoring/docker-compose.yaml starts Loki, Promtail and Grafana, using the committed loki-config.yaml and promtail-config.yaml. Promtail discovers the container Nomad starts and attaches the labels job, container, nomad_alloc_id and service. Full notes are in monitoring/loki_setup.md.

LogQL queries run in Grafana Explore:

{job="nginx-app"}                  -> all access logs
{job="nginx-app"} |= " 404 "       -> only the requests for /missing-page

Grafana Explore, part 1 Grafana Explore, part 2

Troubleshooting
docker run failed with a permission error on the Docker socket. My user was not in the docker group. I ran sudo usermod -aG docker $USER, then restarted WSL (wsl --shutdown).
git push was rejected ("Password authentication is not supported"). GitHub no longer accepts account passwords. I logged in with gh auth login and pushed again.
nginx.conf turned into a folder. Running docker run -v .../nginx.conf:... before the file existed made Docker create an empty folder with that name. I removed it with rmdir and created the real file.

nginx.conf mounted as a folder

CI never ran: the workflow was saved in .github/workflow/. GitHub only reads .github/workflows/ (with an "s"). I moved the file.
The publish job failed with denied when pushing to GHCR. The token lacked permission to write the package. After adjusting the repository's workflow permissions I re-ran the failed job and it succeeded.

GHCR denied, then fixed

Grafana could not reach Loki. I had set the data source URL to localhost. Grafana runs inside Docker, so the URL has to be http://loki:3100.
Known limitations
Nomad and Consul run in single-node dev mode: no ACLs, no TLS, and no persistence, so they are not production-ready.
Grafana uses its default admin / admin login, and Loki has no authentication.
The scripts use #!/usr/bin/env bash because pipefail is not strictly POSIX.
Promtail is deprecated by Grafana in favour of Grafana Alloy. I used Promtail because the task asks for it.
The Nomad job's image tag is a commit SHA that I update by hand. There is no automatic redeploy after CI.
There is no HTTPS, no image vulnerability scan (for example Trivy), and the base image tag should be reviewed regularly.
With more time I would add TLS, a Trivy scan to CI, and automatic deployment from the pipeline.
