# Docker

Docker packages the Wisecow application and all required Linux dependencies into a container image.

## Dockerfile purpose

The [Dockerfile](../Dockerfile) is based on `debian:bookworm-slim`. It:

1. Installs `fortune-mod`, `cowsay`, and `netcat-openbsd`.
2. Adds `/usr/games` to `PATH` because Debian installs Fortune and Cowsay there.
3. Creates a non-root user with UID `10001`.
4. Copies [wisecow.sh](../wisecow.sh) into `/app`.
5. Runs the application as the non-root user.
6. Exposes TCP port `4499`.

The container does not run a conventional web server. `wisecow.sh` starts a small TCP HTTP response loop using `nc`.

## Docker build flow

```text
Source files
    |
    v
Docker build
    |
    v
Container image
    |
    v
GHCR repository
    |
    v
Kubernetes pod
```

Build the image locally:

```powershell
docker build -t wisecow:local .
```

Run it locally:

```powershell
docker run --rm -p 4499:4499 wisecow:local
```

Open:

```text
http://localhost:4499
```

Stop the container with:

```powershell
docker stop <container-name-or-id>
```

## GHCR image names

The workflow publishes two tags:

```text
ghcr.io/lyadhav/wisecow:<commit-sha>
ghcr.io/lyadhav/wisecow:latest
```

The commit-SHA image is used by the deployment workflow because it is immutable and ensures the deployed pod corresponds to the exact source commit.

## Docker checks

```powershell
docker build -t wisecow:local .
docker run --rm -d -p 4499:4499 --name wisecow-check wisecow:local
docker logs wisecow-check
curl.exe http://localhost:4499/
docker stop wisecow-check
```
