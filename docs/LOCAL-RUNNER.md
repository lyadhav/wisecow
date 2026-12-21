# Local Docker-Hosted GitHub Actions Runner

The local runner allows a GitHub Actions deployment job to access Docker Desktop Kubernetes.

GitHub-hosted runners cannot reach `127.0.0.1:61970` or Docker Desktop on this Windows machine. A runner must therefore run locally and use the Docker Desktop kubeconfig.

## Why this runner is needed

```text
GitHub Actions
    |
    | Build job
    v
GHCR image
    |
    | Deployment job
    v
Docker-hosted local runner
    |
    | Kubernetes API
    v
Docker Desktop Kubernetes
```

The runner container does not run Wisecow. It runs GitHub Actions jobs and executes `kubectl`.

## Required services

Keep these running:

1. Docker Desktop
2. Docker Desktop Kubernetes
3. NGINX Ingress
4. `actions-runner-wisecow` container

Check Docker Desktop:

```powershell
docker version
kubectl config use-context docker-desktop
kubectl get nodes
```

The node should show `Ready`.

## Runner container

The runner container is based on the official image:

```text
ghcr.io/actions/actions-runner:latest
```

Its container name is:

```text
actions-runner-wisecow
```

Check it:

```powershell
docker ps --filter name=actions-runner-wisecow
docker logs actions-runner-wisecow --tail 30
```

## Runner kubeconfig

The runner reads a Docker Desktop kubeconfig from:

```text
/home/runner/.kube/config
```

On Windows, the source directory is:

```text
%USERPROFILE%\ .kube-docker-runner
```

The mounted file must use `host.docker.internal` so it can reach Docker Desktop from inside the container:

```text
https://host.docker.internal:61970
```

The kubeconfig should use `insecure-skip-tls-verify: true` for this local-only setup because Docker Desktop may generate certificates that are valid for Kubernetes names but not `host.docker.internal`.

Test access from the runner:

```powershell
docker exec actions-runner-wisecow bash -lc `
  'KUBECONFIG=/home/runner/.kube/config curl -k https://host.docker.internal:61970/healthz'
```

A successful response is:

```text
ok
```

## Runner labels

The workflow deploy job uses:

```yaml
runs-on: [self-hosted, Linux, wisecow-local]
```

The runner must expose all three labels.

Verify it in GitHub:

```powershell
gh api repos/lyadhav/wisecow/actions/runners `
  --jq '.runners[] | [.name,.status,.busy,.labels[].name] | @tsv'
```

It should show:

```text
wisecow-docker-runner  online  false  self-hosted Linux X64 wisecow-local
```

## Kubeconfig workflow behavior

The runner mount is read-only. Therefore, the workflow copies it to a writable temporary file:

```text
/tmp/docker-desktop-kubeconfig
```

This prevents `kubectl` from trying to create a lock file in the read-only mount.

The workflow sets:

```yaml
env:
  KUBECONFIG: /tmp/docker-desktop-kubeconfig
```

## Start Docker Desktop Kubernetes

In Docker Desktop:

1. Open **Settings**.
2. Open **Kubernetes**.
3. Enable **Enable Kubernetes**.
4. Wait for the status to show Kubernetes running.

Verify:

```powershell
kubectl config use-context docker-desktop
kubectl cluster-info
kubectl get nodes
```

## Start or recreate the runner

Create a GitHub runner registration token:

```powershell
gh api --method POST repos/lyadhav/wisecow/actions/runners/registration-token |
  ConvertFrom-Json
```

The Docker container command must configure the runner only once and then run it:

```powershell
docker rm -f actions-runner-wisecow
docker run -d `
  --name actions-runner-wisecow `
  --restart unless-stopped `
  --add-host host.docker.internal:host-gateway `
  -v "$env:USERPROFILE\.kube-docker-runner:/home/runner/.kube:ro" `
  ghcr.io/actions/actions-runner:latest `
  bash -lc '<configure-the-runner-if-needed>; ./run.sh'
```

Do not expose the runner token in source files or commit it to GitHub.

## Restart and inspect

Restart:

```powershell
docker restart actions-runner-wisecow
```

Check status:

```powershell
docker ps --filter name=actions-runner-wisecow
docker logs actions-runner-wisecow --tail 50
```

Stop:

```powershell
docker stop actions-runner-wisecow
```

Remove:

```powershell
docker rm -f actions-runner-wisecow
```

## Offline behavior

If Docker Desktop, the runner container, or Kubernetes stops:

- New workflow runs can build and push.
- The deploy job cannot reach Docker Desktop Kubernetes.
- The local application may continue running until Docker Desktop is stopped.
- Restart Docker Desktop and the runner container before retrying the workflow.
