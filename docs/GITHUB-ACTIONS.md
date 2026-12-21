# GitHub Actions CI/CD

The workflow is [.github/workflows/ci-cd.yaml](../.github/workflows/ci-cd.yaml).

It runs on every push to `main` and supports manual runs through **Actions > Run workflow**.

## Workflow flow

```text
Push to main
    |
    v
Build-and-push job
    |
    +--> Build Docker image
    +--> Log in to GHCR
    +--> Push commit-SHA tag
    +--> Push latest tag
    |
    v
Deploy job
    |
    +--> Select local Docker runner
    +--> Connect to Docker Desktop Kubernetes
    +--> Install NGINX Ingress
    +--> Create GHCR pull secret
    +--> Create TLS secret
    +--> Deploy Wisecow
    +--> Verify HTTPS
```

## Build and push job

The `build-and-push` job runs on a GitHub-hosted Ubuntu runner.

It uses:

- `actions/checkout`
- `docker/login-action`
- `docker/build-push-action`
- The built-in `GITHUB_TOKEN`

No manually created Docker credentials are required.

The image name is generated from the GitHub repository owner:

```text
ghcr.io/<owner>/wisecow
```

For this repository, it is:

```text
ghcr.io/lyadhav/wisecow
```

## Deploy job

The `deploy` job runs on the self-hosted Docker runner labeled:

```text
self-hosted
Linux
wisecow-local
```

The runner is a Docker container running the official GitHub Actions runner image. It has access to the Docker Desktop Kubernetes API through the mounted kubeconfig.

The deployment job:

1. Copies the Docker Desktop kubeconfig to a writable temporary file.
2. Installs or verifies `kubectl`.
3. Verifies Docker Desktop Kubernetes.
4. Installs NGINX Ingress.
5. Creates a GHCR image-pull secret.
6. Creates or updates the `wisecow-tls` secret.
7. Applies the Kubernetes Service and Ingress.
8. Updates the Deployment to use the current commit-SHA image.
9. Waits for the rollout.
10. Verifies HTTPS through NGINX.

## Required GitHub runner state

The Docker runner container must remain running:

```powershell
docker ps --filter name=actions-runner-wisecow
docker logs actions-runner-wisecow --tail 20
```

Docker Desktop and Docker Desktop Kubernetes must remain running for deployment.

## Trigger a deployment

Push a commit:

```powershell
git add .
git commit -m "Update Wisecow"
git push origin main
```

Or open **Actions**, select **CI/CD**, and run the workflow manually.

## Verify a run

Use GitHub CLI:

```powershell
gh run list --repo lyadhav/wisecow --limit 5
gh run view <run-id> --repo lyadhav/wisecow
```
