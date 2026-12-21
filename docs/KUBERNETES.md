# Kubernetes Deployment

Docker Desktop Kubernetes hosts the persistent Wisecow Deployment for local use.

## Kubernetes resources

| Resource | File | Purpose |
|---|---|---|
| Deployment | [k8s/deployment.yaml](../k8s/deployment.yaml) | Runs two Wisecow pod replicas |
| Service | [k8s/service.yaml](../k8s/service.yaml) | Exposes pods on cluster port `80` |
| Ingress | [k8s/ingress.yaml](../k8s/ingress.yaml) | Terminates TLS and routes `wisecow.local` to the Service |

## Request flow

```text
Browser
  |
  | HTTPS port 443
  v
NGINX Ingress
  |
  | HTTP port 80
  v
Wisecow Service
  |
  | HTTP port 4499
  v
Wisecow pod
```

## Deployment manifest

The Deployment:

- Uses the GHCR commit-SHA image.
- Creates two replicas.
- Exposes container port `4499`.
- Uses a TCP readiness probe on port `4499`.

The rollout is complete only after both replicas are ready.

## Service manifest

The Service:

- Selects pods with `app=wisecow`.
- Exposes port `80`.
- Targets container port `4499`.

The Service is an internal Kubernetes ClusterIP. NGINX is the external local entry point.

## Ingress and TLS manifest

The Ingress:

- Uses the `nginx` Ingress class.
- Accepts the host `wisecow.local`.
- Terminates TLS using the `wisecow-tls` Kubernetes Secret.
- Routes `/` to the Wisecow Service on port `80`.

The current TLS certificate is self-signed and is only suitable for local testing.

## Prerequisites

Docker Desktop must be running, and Kubernetes must be enabled:

```powershell
kubectl config use-context docker-desktop
kubectl get nodes
```

Install NGINX Ingress:

```powershell
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.11.2/deploy/static/provider/cloud/deploy.yaml
kubectl wait --namespace ingress-nginx --for=condition=ready pod --selector=app.kubernetes.io/component=controller --timeout=180s
```

## Create the TLS secret

```powershell
openssl req -x509 -nodes -days 365 -newkey rsa:2048 `
  -keyout tls.key `
  -out tls.crt `
  -subj "/CN=wisecow.local" `
  -addext "subjectAltName=DNS:wisecow.local"

kubectl create secret tls wisecow-tls --key tls.key --cert tls.crt
```

## Deploy manually

```powershell
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/ingress.yaml
kubectl apply -f k8s/deployment.yaml
kubectl rollout status deployment/wisecow --timeout=120s
```

## Add the local hostname

Open `C:\Windows\System32\drivers\etc\hosts` through Notepad or PowerShell as Administrator and add:

```text
127.0.0.1 wisecow.local
```

Flush DNS:

```powershell
ipconfig /flushdns
```

## Verify resources

```powershell
kubectl get deployment,pods,service,ingress
kubectl rollout status deployment/wisecow
kubectl logs deployment/wisecow
```

Both Wisecow pods should show `Running` and `READY 1/1`.

## Access Wisecow

Open:

```text
https://wisecow.local
```

For the expected response, accept the browser warning and look for a `<pre>` block containing a random fortune and an ASCII cow.

Test with PowerShell:

```powershell
curl.exe -k --resolve wisecow.local:443:127.0.0.1 https://wisecow.local/
```

## Local HTTPS port-forward fallback

Use this if direct port `443` access is unavailable:

```powershell
kubectl -n ingress-nginx port-forward svc/ingress-nginx-controller 8443:443
```

Then open:

```text
https://wisecow.local:8443
```
