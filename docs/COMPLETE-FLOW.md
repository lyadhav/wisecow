# Complete Wisecow Build and Deployment Flow

This document describes the complete Wisecow flow from a Git push to a browser-accessible HTTPS application running in Docker Desktop Kubernetes.

## 1. Final architecture

```text
Developer workstation
        |
        | git push origin main
        v
GitHub Repository: lyadhav/wisecow
        |
        v
GitHub Actions: CI/CD workflow
        |
        +--> GitHub-hosted Ubuntu build runner
        |       |
        |       +--> Checkout source
        |       +--> Build Docker image
        |       +--> Authenticate with GHCR
        |       +--> Push commit-SHA image
        |       +--> Push latest image
        |
        v
GitHub Container Registry
ghcr.io/lyadhav/wisecow:<commit-sha>
ghcr.io/lyadhav/wisecow:latest
        |
        v
Docker-hosted local GitHub Actions runner
        |
        | Docker Desktop kubeconfig
        v
Docker Desktop Kubernetes
        |
        +--> NGINX Ingress Controller
        +--> wisecow-tls TLS Secret
        +--> ghcr-credentials pull Secret
        +--> Wisecow Deployment
                |
                +--> Wisecow pod replica 1
                +--> Wisecow pod replica 2
                        |
                        v
                   wisecow.sh
                   TCP port 4499
        |
        v
Wisecow Service on port 80
        |
        v
NGINX Ingress on HTTPS port 443
        |
        v
https://wisecow.local
```

## 2. Components

| Component | Purpose |
|---|---|
| [Dockerfile](../Dockerfile) | Builds the Wisecow container image |
| [wisecow.sh](../wisecow.sh) | Runs the Wisecow TCP HTTP response loop |
| [ci-cd.yaml](../.github/workflows/ci-cd.yaml) | Builds, pushes, deploys and verifies Wisecow |
| GHCR | Stores versioned Wisecow Docker images |
| Docker Desktop | Provides Docker and Kubernetes |
| Docker-hosted runner | Runs deployment jobs on the local machine |
| Docker Desktop Kubernetes | Hosts persistent Wisecow resources |
| NGINX Ingress | Terminates TLS and routes traffic |
| Deployment | Runs two Wisecow replicas |
| Service | Routes Ingress traffic to Wisecow pods |
| Ingress | Maps `wisecow.local` to the Service |
| Hosts file | Resolves `wisecow.local` locally |

## 3. Source flow

Wisecow is a shell application.

The container entry point runs:

```text
./wisecow.sh
```

The script:

1. Sets its listening port to `4499`.
2. Verifies `fortune` and `cowsay`.
3. Creates a named response pipe.
4. Accepts a TCP connection using `netcat`.
5. Reads the HTTP request line.
6. Generates a random fortune.
7. Formats it with `cowsay`.
8. Writes an HTTP `200` response containing an HTML `<pre>` block.
9. Repeats for the next request.

## 4. Docker build flow

The Docker build begins with [Dockerfile](../Dockerfile).

It:

1. Starts from `debian:bookworm-slim`.
2. Installs:
   - `fortune-mod`
   - `fortunes-min`
   - `cowsay`
   - `netcat-openbsd`
3. Adds `/usr/games` to `PATH`.
4. Creates a non-root user with UID `10001`.
5. Copies `wisecow.sh` into `/app`.
6. Makes the script executable.
7. Runs the container as UID `10001`.
8. Exposes container port `4499`.
9. Executes `./wisecow.sh`.

Local build command:

```powershell
docker build -t wisecow:local .
```

Local run command:

```powershell
docker run --rm -p 4499:4499 wisecow:local
```

Local test:

```powershell
curl.exe http://localhost:4499/
```

## 5. GitHub Actions trigger

The workflow begins when:

- A commit is pushed to `main`.
- **Actions > CI/CD > Run workflow** is selected.

The trigger is defined in:

```yaml
on:
  push:
    branches: [main]
  workflow_dispatch:
```

## 6. Build-and-push job

The `build-and-push` job runs on GitHub-hosted Ubuntu.

Flow:

```text
Checkout repository
    |
    v
Generate image name
    |
    v
Authenticate to ghcr.io
    |
    v
Build Docker image
    |
    v
Push commit-SHA image
    |
    v
Push latest image
```

Checkout:

```yaml
- uses: actions/checkout@v4
```

Image name:

```text
ghcr.io/<github-owner>/wisecow
```

For this repository:

```text
ghcr.io/lyadhav/wisecow
```

The build produces two tags:

```text
ghcr.io/lyadhav/wisecow:<commit-sha>
ghcr.io/lyadhav/wisecow:latest
```

The workflow authenticates using:

```text
github.actor
GITHUB_TOKEN
```

No manually created Docker password is needed.

The job output contains the image name and is passed to the deployment job.

## 7. GHCR result

After the build job succeeds, GHCR contains:

```text
ghcr.io/lyadhav/wisecow:9d06f45
ghcr.io/lyadhav/wisecow:latest
```

The SHA example must be replaced with the actual commit SHA.

The commit-SHA tag is used for deployment because it identifies one exact image.

The `latest` tag is convenient for manual local pulls or fallback deployment.

## 8. Docker Desktop Kubernetes target

The local target cluster must be the Docker Desktop context:

```powershell
kubectl config use-context docker-desktop
kubectl get nodes
```

A ready node should appear:

```text
desktop-control-plane   Ready   control-plane
```

Docker Desktop Kubernetes is persistent across GitHub workflow runs.

It is not a temporary kind cluster.

## 9. Local GitHub Actions runner

The `deploy` job runs on:

```text
self-hosted
Linux
wisecow-local
```

The runner is a Docker container named:

```text
actions-runner-wisecow
```

It runs the GitHub Actions Linux runner, receives workflow jobs, and executes `kubectl`.

Check:

```powershell
docker ps --filter name=actions-runner-wisecow
docker logs actions-runner-wisecow --tail 30
```

Check GitHub registration:

```powershell
gh api repos/lyadhav/wisecow/actions/runners `
  --jq '.runners[] | [.name,.status,.busy,.labels[].name] | @tsv'
```

The runner should show `online`.

## 10. Runner kubeconfig

The runner mounts Docker Desktop Kubernetes credentials:

```text
%USERPROFILE%\ .kube-docker-runner/config
```

Inside the container:

```text
/home/runner/.kube/config
```

The workflow first copies it:

```bash
cp /home/runner/.kube/config /tmp/docker-desktop-kubeconfig
chmod 600 /tmp/docker-desktop-kubeconfig
export KUBECONFIG=/tmp/docker-desktop-kubeconfig
```

This is necessary because the mounted kubeconfig is read-only.

The Docker Desktop API is reached through:

```text
host.docker.internal
```

The runner-only kubeconfig may use local TLS verification disabled because Docker Desktop may generate a certificate not matching `host.docker.internal`.

Do not disable certificate verification for production Kubernetes clusters.

## 11. Deployment job verification

The deployment job first checks Kubernetes:

```bash
kubectl cluster-info
kubectl get nodes
```

It confirms that the target is Docker Desktop Kubernetes.

## 12. NGINX Ingress installation

The workflow applies the Kubernetes NGINX Ingress manifest:

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.11.2/deploy/static/provider/cloud/deploy.yaml
```

It waits for readiness:

```bash
kubectl -n ingress-nginx wait \
  --for=condition=ready \
  pod \
  -l app.kubernetes.io/component=controller \
  --timeout=180s
```

NGINX provides:

- HTTP listener on port `80`
- HTTPS listener on port `443`
- TLS termination
- Host-based routing

## 13. GHCR pull secret

The workflow creates:

```text
Secret: ghcr-credentials
Type: kubernetes.io/dockerconfigjson
```

Conceptually:

```bash
kubectl create secret docker-registry ghcr-credentials \
  --docker-server=ghcr.io \
  --docker-username=<github-actor> \
  --docker-password=<GITHUB_TOKEN>
```

The Deployment is patched to include:

```yaml
imagePullSecrets:
  - name: ghcr-credentials
```

This allows Kubernetes to pull the private or restricted GHCR image.

If the GHCR package is public, the pull secret is not strictly required, but it is safe to retain.

## 14. TLS secret creation

The workflow creates a local self-signed certificate:

```text
CN=wisecow.local
SAN=DNS:wisecow.local
Validity=365 days
RSA=2048
```

It creates:

```text
Secret: wisecow-tls
Type: kubernetes.io/tls
```

The files contain:

```text
tls.crt
tls.key
```

Commands:

```bash
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout tls.key -out tls.crt \
  -subj "/CN=wisecow.local" \
  -addext "subjectAltName=DNS:wisecow.local"

kubectl create secret tls wisecow-tls \
  --key tls.key \
  --cert tls.crt \
  --dry-run=client -o yaml | kubectl apply -f -
```

The private key is not committed to GitHub.

## 15. Wisecow Service

The Service manifest is [k8s/service.yaml](../k8s/service.yaml).

It:

- Selects pods with `app=wisecow`.
- Exposes cluster port `80`.
- Targets container port `4499`.

```text
Ingress port 80
    |
    v
Wisecow Service port 80
    |
    v
Wisecow pod port 4499
```

## 16. Wisecow Deployment

The Deployment manifest is [k8s/deployment.yaml](../k8s/deployment.yaml).

It:

- Creates two replicas.
- Applies the `app=wisecow` label.
- Uses `ghcr.io/lyadhav/wisecow:latest` initially.
- Updates the image to the current commit-SHA image.
- Exposes container port `4499`.
- Uses a TCP readiness probe.

The workflow applies it and patches the image:

```bash
kubectl apply -f k8s/deployment.yaml
kubectl patch deployment wisecow \
  --type merge \
  -p '{"spec":{"template":{"spec":{"imagePullSecrets":[{"name":"ghcr-credentials"}]}}}}'

kubectl set image deployment/wisecow \
  wisecow="$IMAGE"

kubectl rollout status deployment/wisecow --timeout=120s
```

Only a successful rollout completes the deployment job.

## 17. Wisecow Ingress

The Ingress manifest is [k8s/ingress.yaml](../k8s/ingress.yaml).

It:

- Uses the `nginx` Ingress class.
- Accepts host `wisecow.local`.
- Uses secret `wisecow-tls`.
- Routes `/` to:

```text
Service: wisecow
Port: 80
```

NGINX provides TLS termination.

## 18. Browser DNS setup

The Windows hosts file must contain:

```text
C:\Windows\System32\drivers\etc\hosts

127.0.0.1 wisecow.local
```

Open the hosts file using Notepad as Administrator.

Flush DNS:

```powershell
ipconfig /flushdns
```

## 19. Browser HTTPS flow

The browser request flow is:

```text
https://wisecow.local
        |
        v
Windows resolves wisecow.local to 127.0.0.1
        |
        v
Docker Desktop exposes NGINX port 443
        |
        v
NGINX reads Host: wisecow.local
        |
        v
NGINX finds Wisecow Ingress
        |
        v
Ingress forwards to Wisecow Service port 80
        |
        v
Service forwards to pod port 4499
        |
        v
wisecow.sh generates fortune and Cowsay output
        |
        v
Pod returns HTTP 200 with HTML <pre> content
        |
        v
Browser displays the cowsay response
```

## 20. HTTPS verification

The workflow verifies HTTPS using port forwarding:

```bash
kubectl -n ingress-nginx port-forward \
  svc/ingress-nginx-controller 8443:443 &

curl -sk --fail --retry 10 --retry-delay 3 --retry-all-errors \
  --resolve wisecow.local:8443:127.0.0.1 \
  https://wisecow.local:8443/
```

The success criteria are:

- Port forwarding starts.
- DNS is forced to `127.0.0.1`.
- TLS verification is skipped for the local self-signed certificate.
- HTTPS returns HTTP `200`.
- The response contains Wisecow `<pre>` content.

## 21. Manual verification commands

Check Docker:

```powershell
docker version
docker ps
```

Check Kubernetes:

```powershell
kubectl config use-context docker-desktop
kubectl get nodes
kubectl get deployment,pods,service,ingress
```

Check rollout:

```powershell
kubectl rollout status deployment/wisecow
kubectl logs deployment/wisecow
```

Check TLS:

```powershell
kubectl get secret wisecow-tls
kubectl describe ingress wisecow
```

Check HTTPS:

```powershell
curl.exe -k `
  --resolve wisecow.local:443:127.0.0.1 `
  https://wisecow.local/
```

Check HTTP redirect:

```powershell
curl.exe -I `
  --resolve wisecow.local:80:127.0.0.1 `
  http://wisecow.local/
```

## 22. Triggering a new deployment

Make a source or manifest change:

```powershell
git add .
git commit -m "Update Wisecow"
git push origin main
```

GitHub Actions then:

1. Rebuilds the Docker image.
2. Generates a new commit-SHA tag.
3. Pushes it to GHCR.
4. Runs the local deployment job.
5. Updates the Kubernetes Deployment.
6. Rolls out the new image.
7. Verifies HTTPS.

Monitor:

```powershell
gh run list --repo lyadhav/wisecow --limit 5
kubectl get pods
kubectl rollout status deployment/wisecow
```

## 23. Persistent and temporary components

Persistent:

- Docker Desktop engine
- Docker Desktop Kubernetes
- NGINX Ingress
- Wisecow Deployment
- Wisecow pods
- Wisecow Service
- Wisecow Ingress
- Wisecow TLS Secret
- GHCR image
- Local runner container
- Windows hosts entry

Temporary or rebuilt:

- New Docker image for each commit
- Pod containers during a rollout
- TLS certificate if recreated
- Port-forward process

## 24. Expected result

A successful deployment should show:

```text
deployment.apps/wisecow   2/2
pod/wisecow-...           1/1 Running
pod/wisecow-...           1/1 Running
service/wisecow           80/TCP
ingress/wisecow           wisecow.local
```

The browser should display a random `<pre>`-formatted fortune and Cowsay ASCII art.

The exact fortune changes on each request.

## 25. Complete final checklist

Confirm:

- Docker Desktop is running.
- WSL 2 is working.
- Docker Desktop Kubernetes is enabled.
- Docker Desktop node is `Ready`.
- NGINX Ingress is running.
- Local GitHub runner is `online`.
- GHCR image exists.
- `ghcr-credentials` exists.
- `wisecow-tls` exists.
- Wisecow Deployment is at `2/2`.
- Wisecow pods are `Running`.
- Wisecow Service exists.
- Wisecow Ingress exists.
- `wisecow.local` exists in the hosts file.
- HTTP redirects to HTTPS.
- HTTPS returns Wisecow output.
