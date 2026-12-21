# Wisecow Local Windows Setup and Troubleshooting Guide

This document describes the complete Wisecow setup used on a local Windows machine with Docker Desktop, WSL 2, Docker Desktop Kubernetes, GitHub Actions, NGINX Ingress, TLS, and Docker Desktop access.

It includes both the successful setup and the issues encountered during installation.

## 1. Architecture

```text
Developer workstation
        |
        | Push to main
        v
GitHub repository
        |
        +--> GitHub-hosted build runner
        |        |
        |        +--> Build Docker image
        |        +--> Push image to GHCR
        |
        v
Docker-hosted local GitHub Actions runner
        |
        | kubeconfig
        v
Docker Desktop Kubernetes
        |
        +--> NGINX Ingress
        +--> Wisecow Service
        +--> Wisecow Deployment
                |
                +--> Wisecow pod 1
                +--> Wisecow pod 2
```

The result is a persistent local Kubernetes deployment.

## 2. Prerequisites

Install or verify:

- Windows 10 or Windows 11
- 64-bit architecture
- Administrator access
- Hardware virtualization enabled
- Docker Desktop
- WSL 2
- Git
- GitHub CLI
- `kubectl`
- OpenSSL
- A GitHub repository with package permissions
- Docker Desktop Kubernetes enabled

Check virtualization firmware:

```powershell
Get-CimInstance Win32_Processor |
  Select-Object Name, VirtualizationFirmwareEnabled
```

The result should show:

```text
VirtualizationFirmwareEnabled: True
```

If it shows `False`, enable Intel VT-x or AMD-V in BIOS/UEFI.

## 3. Install WSL 2

Open PowerShell as Administrator and enable WSL:

```powershell
wsl --install --no-distribution
```

Enable the required Windows features:

```powershell
dism.exe /online /enable-feature `
  /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart

dism.exe /online /enable-feature `
  /featurename:VirtualMachinePlatform /all /norestart
```

Restart Windows:

```powershell
Restart-Computer
```

After restart:

```powershell
wsl --update
wsl --status
wsl --list --verbose
wsl --version
```

### WSL issue: installation appears corrupted

Symptom:

```text
WSL installation appears to be corrupted
Error code: Wsl/CallMsi/Install/REGDB_E_CLASSNOTREG
```

Resolution:

1. Uninstall WSL:

```powershell
winget uninstall --id Microsoft.WSL --exact
```

2. Reinstall WSL:

```powershell
winget install --id Microsoft.WSL --exact --source winget `
  --accept-package-agreements --accept-source-agreements
```

3. If download fails, open elevated PowerShell and run:

```powershell
wsl --install
```

4. Restart Windows.
5. Run `wsl --update`.

### WSL issue: Virtual Machine Platform missing

Symptom:

```text
Virtual Machine Platform is not enabled
```

Resolution:

```powershell
Enable-WindowsOptionalFeature `
  -Online `
  -FeatureName VirtualMachinePlatform

Restart-Computer
```

Always run this command in elevated PowerShell.

## 4. Install Docker Desktop

Install Docker Desktop using WinGet:

```powershell
winget install --id Docker.DockerDesktop --exact --source winget `
  --accept-package-agreements --accept-source-agreements
```

If Docker Desktop is already downloaded but is not listed in the Start menu, verify:

```powershell
Test-Path "C:\Program Files\Docker\Docker\Docker Desktop.exe"
Test-Path "C:\Program Files\Docker\Docker\resources\bin\docker.exe"
```

Both results should be `True`.

Start Docker Desktop:

```powershell
Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"
```

Wait until Docker Desktop reports that the engine is running.

Verify Docker:

```powershell
docker version
docker info
docker ps
```

Both `Client` and `Server` sections should appear.

### Docker issue: Virtualization firmware disabled

Symptom:

```text
WSL 2 requires virtualization
```

Resolution:

1. Restart the machine.
2. Enter BIOS/UEFI.
3. Enable Intel VT-x or AMD-V.
4. Save and reboot.
5. Verify with:

```powershell
Get-CimInstance Win32_Processor |
  Select-Object VirtualizationFirmwareEnabled
```

## 5. Install and configure Git

Install Git:

```powershell
winget install --id Git.Git --exact --source winget
```

Configure the repository identity:

```powershell
git config --global user.name lyadhav
git config --global user.email lyadhav761@gmail.com
```

Verify:

```powershell
git config --global --get user.name
git config --global --get user.email
```

## 6. Install GitHub CLI

Install GitHub CLI:

```powershell
winget install --id GitHub.cli --exact --source winget `
  --accept-package-agreements --accept-source-agreements
```

Authenticate:

```powershell
$env:Path += ";C:\Program Files\GitHub CLI"
gh auth login --hostname github.com --git-protocol https --web
```

Complete the browser authorization.

Verify:

```powershell
gh auth status
gh auth setup-git
```

### GitHub issue: workflow scope not present

Symptom:

```text
refusing to allow an OAuth App to create or update workflow
```

Resolution:

```powershell
gh auth refresh -h github.com -s workflow
gh auth setup-git
```

Approve the device authorization for the workflow scope.

### GitHub issue: password authentication rejected

Symptom:

```text
Password authentication is not supported for Git operations
Invalid username or token
```

GitHub account passwords cannot be used for Git HTTPS pushes.

Resolution:

1. Authenticate with GitHub CLI.
2. Run `gh auth setup-git`.
3. Push normally.

```powershell
git push origin main
```

## 7. Enable Docker Desktop Kubernetes

In Docker Desktop:

1. Open **Settings**.
2. Open **Kubernetes**.
3. Select **Enable Kubernetes**.
4. Wait for the status to show Kubernetes running.

Verify:

```powershell
kubectl config get-contexts
kubectl config use-context docker-desktop
kubectl cluster-info
kubectl get nodes
```

The Docker Desktop node should show `Ready`.

The Docker Desktop context should be:

```text
docker-desktop
```

## 8. Install NGINX Ingress

Install the cloud/static NGINX manifest:

```powershell
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.11.2/deploy/static/provider/cloud/deploy.yaml
```

Wait for readiness:

```powershell
kubectl wait `
  --namespace ingress-nginx `
  --for=condition=ready pod `
  --selector=app.kubernetes.io/component=controller `
  --timeout=180s
```

Check:

```powershell
kubectl get pods,service -n ingress-nginx
kubectl get ingressclass
```

For Docker Desktop, the NGINX controller should appear as a LoadBalancer:

```text
ingress-nginx-controller
EXTERNAL-IP: 172.x.x.x
```

## 9. Clone the repository

```powershell
git clone https://github.com/lyadhav/wisecow.git
cd wisecow
```

Verify files:

```powershell
Get-ChildItem
Get-ChildItem k8s
Get-ChildItem .github/workflows
```

Required files:

```text
Dockerfile
wisecow.sh
k8s/deployment.yaml
k8s/service.yaml
k8s/ingress.yaml
.github/workflows/ci-cd.yaml
docs/
```

## 10. Build Wisecow with Docker

Build locally:

```powershell
docker build -t wisecow:local .
```

Run temporarily:

```powershell
docker run --rm -d -p 4499:4499 --name wisecow-local wisecow:local
```

Test:

```powershell
curl.exe http://localhost:4499/
docker logs wisecow-local
```

Stop:

```powershell
docker stop wisecow-local
```

The response should contain a `<pre>` HTML block, a fortune, and an ASCII cow.

## 11. Create the local hosts entry

Open Notepad as Administrator.

Open:

```text
C:\Windows\System32\drivers\etc\hosts
```

Add:

```text
127.0.0.1 wisecow.local
```

Save the file.

Flush DNS:

```powershell
ipconfig /flushdns
```

Verify resolution:

```powershell
Resolve-DnsName wisecow.local
```

If it cannot resolve, verify the hosts line manually and clear browser DNS cache.

## 12. Create a local TLS certificate

Install or locate OpenSSL.

Git for Windows can provide:

```text
C:\Program Files\Git\usr\bin\openssl.exe
```

Create the certificate:

```powershell
$openssl = "C:\Program Files\Git\usr\bin\openssl.exe"
& $openssl req -x509 -nodes -days 365 -newkey rsa:2048 `
  -keyout tls.key `
  -out tls.crt `
  -subj "/CN=wisecow.local" `
  -addext "subjectAltName=DNS:wisecow.local"
```

Create the secret:

```powershell
kubectl create secret tls wisecow-tls `
  --key tls.key `
  --cert tls.crt
```

Update an existing secret if needed:

```powershell
kubectl create secret tls wisecow-tls `
  --key tls.key `
  --cert tls.crt `
  --dry-run=client -o yaml | kubectl apply -f -
```

Do not commit `tls.key` or `tls.crt`.

## 13. Deploy manually to Docker Desktop Kubernetes

Apply resources:

```powershell
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/ingress.yaml
kubectl apply -f k8s/deployment.yaml
```

Wait for rollout:

```powershell
kubectl rollout status deployment/wisecow --timeout=120s
```

Check:

```powershell
kubectl get deployment,pods,service,ingress
kubectl get endpoints wisecow
```

## 14. Deploy a GHCR image locally

Build and push through GitHub Actions, or pull a local image manually.

Set the Deployment to the commit-SHA image:

```powershell
kubectl set image deployment/wisecow `
  wisecow=ghcr.io/lyadhav/wisecow:<commit-sha>
```

Restart:

```powershell
kubectl rollout status deployment/wisecow --timeout=120s
```

If GHCR requires authentication:

```powershell
kubectl create secret docker-registry ghcr-credentials `
  --docker-server=ghcr.io `
  --docker-username=lyadhav `
  --docker-password="<github-token>" `
  --dry-run=client -o yaml | kubectl apply -f -
```

Never commit a GitHub token or password.

## 15. Access Wisecow

Open:

```text
https://wisecow.local
```

The certificate will be shown as not trusted because it is self-signed.

Accept the browser warning and continue.

Test with PowerShell:

```powershell
curl.exe -k `
  --resolve wisecow.local:443:127.0.0.1 `
  https://wisecow.local/
```

Test HTTP redirect:

```powershell
curl.exe -I `
  --resolve wisecow.local:80:127.0.0.1 `
  http://wisecow.local/
```

HTTP should return `308 Permanent Redirect` to HTTPS.

## 16. Local HTTPS port-forward fallback

This fallback is useful if Docker Desktop port 443 is unavailable:

```powershell
kubectl -n ingress-nginx port-forward `
  svc/ingress-nginx-controller 8443:443
```

Keep the terminal open.

Test:

```powershell
curl.exe -k `
  --resolve wisecow.local:8443:127.0.0.1 `
  https://wisecow.local:8443/
```

Open in browser:

```text
https://wisecow.local:8443
```

Stop the port-forward with `Ctrl+C`.

## 17. Docker-hosted GitHub Actions runner

GitHub-hosted runners cannot access Docker Desktop on this workstation.

For automatic deployment, use a local Docker container running the GitHub Actions runner.

The runner container name is:

```text
actions-runner-wisecow
```

Pull its image:

```powershell
docker pull ghcr.io/actions/actions-runner:latest
docker inspect ghcr.io/actions/actions-runner:latest
```

Check status:

```powershell
docker ps --filter name=actions-runner-wisecow
docker logs actions-runner-wisecow --tail 30
```

Verify in GitHub:

```powershell
gh api repos/lyadhav/wisecow/actions/runners `
  --jq '.runners[] | [.name,.status,.busy,.labels[].name] | @tsv'
```

The runner should show:

```text
wisecow-docker-runner  online  false
```

The workflow deploy job requires:

```yaml
runs-on: [self-hosted, Linux, wisecow-local]
```

## 18. Docker runner and Docker Desktop kubeconfig

The runner mount is:

```text
%USERPROFILE%\ .kube-docker-runner/config
```

Inside the runner:

```text
/home/runner/.kube/config
```

The runner kubeconfig server should use:

```text
https://host.docker.internal:<docker-desktop-api-port>
```

Mount the configuration read-only:

```powershell
-v "$env:USERPROFILE\.kube-docker-runner:/home/runner/.kube:ro"
```

The workflow copies the config to:

```text
/tmp/docker-desktop-kubeconfig
```

This writable copy allows `kubectl` to maintain lock and context data.

Test Kubernetes access inside the runner:

```powershell
docker exec actions-runner-wisecow bash -lc `
  'KUBECONFIG=/home/runner/.kube/config curl -k https://host.docker.internal:61970/healthz'
```

Response:

```text
ok
```

## 19. Runner issue: Windows Smart App Control

Symptom:

```text
System.IO.FileLoadException
Application Control policy has blocked this file
0x800711C7
```

Cause:

Windows Smart App Control can block locally downloaded Windows self-hosted runner DLLs.

Resolution:

Use the official GitHub Actions runner as a Docker container instead of extracting a native Windows runner.

Do not disable Smart App Control or security features as a project workaround.

## 20. Runner issue: certificate hostname mismatch

Symptom:

```text
x509: certificate is valid for desktop-control-plane, kubernetes, localhost
not valid for host.docker.internal
```

Resolution:

Use an isolated runner kubeconfig and set:

```yaml
insecure-skip-tls-verify: true
```

This is acceptable for a local Docker Desktop cluster. Never disable certificate verification for production Kubernetes clusters.

## 21. Runner issue: read-only kubeconfig

Symptom:

```text
open /home/runner/.kube/config.lock: read-only file system
```

Resolution:

Copy the mounted kubeconfig before running `kubectl`:

```bash
cp /home/runner/.kube/config /tmp/docker-desktop-kubeconfig
chmod 600 /tmp/docker-desktop-kubeconfig
export KUBECONFIG=/tmp/docker-desktop-kubeconfig
```

The workflow includes this fix.

## 22. Runner issue: runner restarts as already configured

Symptom:

```text
Cannot configure the runner because it is already configured
```

Resolution:

Configure only when credentials are absent:

```bash
if [ ! -f /home/runner/.runner ]; then
  ./config.sh --unattended --url https://github.com/lyadhav/wisecow --token "$TOKEN"
fi
./run.sh
```

Do not leave registration tokens in Dockerfiles or source code.

## 23. GitHub Actions workflow

Workflow file:

```text
.github/workflows/ci-cd.yaml
```

Push to `main` triggers:

1. GitHub-hosted Ubuntu build.
2. Docker image build.
3. Authentication to GHCR.
4. Push by commit-SHA and latest tags.
5. Deploy job on the local runner.
6. NGINX installation.
7. GHCR pull secret creation.
8. TLS secret creation.
9. Wisecow Deployment rollout.
10. HTTPS verification.

Trigger manually:

1. Open GitHub.
2. Open **Actions**.
3. Select **CI/CD**.
4. Select **Run workflow**.
5. Select `main`.

Check runs:

```powershell
gh run list --repo lyadhav/wisecow --limit 5
gh run view <run-id> --repo lyadhav/wisecow
```

## 24. GHCR package

The image is published as:

```text
ghcr.io/lyadhav/wisecow:<commit-sha>
ghcr.io/lyadhav/wisecow:latest
```

If Kubernetes cannot pull it:

1. Confirm the package exists.
2. Confirm package visibility.
3. Confirm the `ghcr-credentials` Secret exists.
4. Inspect pod events.

```powershell
kubectl get secret ghcr-credentials
kubectl describe pod -l app=wisecow
```

## 25. Browser issue: hosts entry missing

Symptom:

```text
This site can't be reached
DNS_PROBE_FINISHED_NXDOMAIN
```

Resolution:

Add:

```text
127.0.0.1 wisecow.local
```

to `C:\Windows\System32\drivers\etc\hosts`.

Flush DNS:

```powershell
ipconfig /flushdns
```

## 26. Browser issue: Not secure

Symptom:

```text
Your connection is not private
NET::ERR_CERT_AUTHORITY_INVALID
```

This is expected for the local self-signed certificate.

Resolution for local assessment:

1. Select **Advanced**.
2. Continue to `wisecow.local`.

For a trusted production certificate:

- Use a public DNS name.
- Install cert-manager.
- Configure a valid DNS-01 or HTTP-01 issuer.
- Terminate with a certificate from Let's Encrypt or an approved CA.

## 27. Browser issue: port 8443 works but 443 does not

The port-forward fallback:

```powershell
kubectl -n ingress-nginx port-forward `
  svc/ingress-nginx-controller 8443:443
```

Then open:

```text
https://wisecow.local:8443
```

For normal access, NGINX must publish port `443` on the Docker Desktop host.

Check:

```powershell
kubectl -n ingress-nginx get service ingress-nginx-controller
Test-NetConnection 127.0.0.1 -Port 443
```

## 28. Kubernetes troubleshooting commands

Resource overview:

```powershell
kubectl get all
kubectl get deployment,pods,service,ingress -A
kubectl get endpoints wisecow
```

Deployment:

```powershell
kubectl describe deployment wisecow
kubectl rollout status deployment/wisecow
kubectl rollout history deployment/wisecow
```

Pods:

```powershell
kubectl get pods -l app=wisecow
kubectl describe pod -l app=wisecow
kubectl logs deployment/wisecow
```

Ingress:

```powershell
kubectl describe ingress wisecow
kubectl get ingress wisecow -o yaml
```

NGINX:

```powershell
kubectl get pods -n ingress-nginx
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller
```

## 29. Expected application result

A successful request should return:

- HTTP status `200`
- HTML containing a `<pre>` element
- A random `fortune` message
- A Cowsay ASCII cow

The fortune text changes with every request.

## 30. Final verification checklist

Run:

```powershell
docker version
docker ps
wsl --status
kubectl config use-context docker-desktop
kubectl get nodes
kubectl get deployment,pods,service,ingress
kubectl rollout status deployment/wisecow
curl.exe -k --resolve wisecow.local:443:127.0.0.1 https://wisecow.local/
```

Success criteria:

- Docker engine is running.
- Docker Desktop Kubernetes node is ready.
- Two Wisecow pods are running.
- Wisecow Service targets port `4499`.
- Wisecow Ingress uses `wisecow-tls`.
- `wisecow.local` resolves through the hosts file.
- HTTPS returns the Cowsay page.
