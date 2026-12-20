# Cow wisdom web server

## Prerequisites

```
sudo apt install fortune-mod cowsay -y
```

## How to use?

1. Run `./wisecow.sh`
2. Point the browser to server port (default 4499)

## What to expect?
![wisecow](https://github.com/nyrahul/wisecow/assets/9133227/8d6bfde3-4a5a-480e-8d55-3fef60300d98)

# Problem Statement
Deploy the wisecow application as a k8s app

## Requirement
1. Create Dockerfile for the image and corresponding k8s manifest to deploy in k8s env. The wisecow service should be exposed as k8s service.
2. Github action for creating new image when changes are made to this repo
3. [Challenge goal]: Enable secure TLS communication for the wisecow app.

## Expected Artifacts
1. Github repo containing the app with corresponding dockerfile, k8s manifest, any other artifacts needed.
2. Github repo with corresponding github action.
3. Github repo should be kept private and the access should be enabled for following github IDs: nyrahul

# Solution

| File | Purpose |
|------|---------|
| `Dockerfile` | Container image for wisecow (Debian slim, runs as a non-root user, port 4499) |
| `k8s/deployment.yaml` | Deployment with 2 replicas |
| `k8s/service.yaml` | ClusterIP Service exposing the app on port 80 |
| `k8s/ingress.yaml` | NGINX Ingress that serves the app over HTTPS using the `wisecow-tls` secret |
| `.github/workflows/ci-cd.yaml` | CI/CD pipeline: build, push, deploy and verify |

## Run with Docker
```
docker build -t wisecow .
docker run -p 4499:4499 wisecow
```
Open http://localhost:4499

## Deploy to Kubernetes
Prerequisite: a cluster with the [NGINX ingress controller](https://kubernetes.github.io/ingress-nginx/deploy/).

```
# 1. Create a self-signed TLS certificate and store it as a secret
openssl req -x509 -nodes -days 365 -newkey rsa:2048 -keyout tls.key -out tls.crt \
  -subj "/CN=wisecow.local" -addext "subjectAltName=DNS:wisecow.local"
kubectl create secret tls wisecow-tls --key tls.key --cert tls.crt

# 2. Deploy
kubectl apply -f k8s/
kubectl get pods,svc,ingress

# 3. Test over HTTPS (use the ADDRESS shown for the ingress)
curl -k --resolve wisecow.local:443:<INGRESS_IP> https://wisecow.local/
```
To open it in a browser, add `<INGRESS_IP> wisecow.local` to your hosts file and go to https://wisecow.local (accept the self-signed certificate warning). HTTP requests are redirected to HTTPS.

## CI/CD
`.github/workflows/ci-cd.yaml` runs on every push to `main` (or manually from the Actions tab):

1. **build-and-push**: builds the image and pushes it to GitHub Container Registry as `ghcr.io/<owner>/wisecow:<commit-sha>` and `:latest`.
2. **deploy**: creates a Kubernetes cluster with [kind](https://kind.sigs.k8s.io/) on the runner, installs the NGINX ingress controller, creates the TLS secret, deploys the new image and checks that the app responds over HTTPS.

No secrets are needed; the workflow uses the built-in `GITHUB_TOKEN`.
