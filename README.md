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

## Docker
```
docker build -t wisecow .
docker run -p 4499:4499 wisecow
```

## Kubernetes
Files are in `k8s/`: a Deployment, a Service (port 80 -> 4499) and an Ingress that serves the app over HTTPS (TLS).

Prerequisite: an NGINX ingress controller. Then:
```
# create a self-signed certificate and store it as a TLS secret
openssl req -x509 -nodes -days 365 -newkey rsa:2048 -keyout tls.key -out tls.crt -subj "/CN=wisecow.local"
kubectl create secret tls wisecow-tls --key tls.key --cert tls.crt

kubectl apply -f k8s/
curl -k --resolve wisecow.local:443:<INGRESS_IP> https://wisecow.local/
```

## CI/CD
`.github/workflows/ci-cd.yaml` runs on every push to `main`:
1. Builds the image and pushes it to GitHub Container Registry (`ghcr.io/<owner>/<repo>:<commit-sha>`).
2. Deploys it to the cluster with `kubectl`.

Add a repository secret `KUBE_CONFIG` containing the base64-encoded kubeconfig of the cluster.
