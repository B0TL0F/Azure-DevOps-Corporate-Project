# ShackPulse: DevOps Practice Project

ShackPulse is an internal project tracker: a React front end, a Node.js API and a PostgreSQL database. This repository is a DevOps practice project. The application code came from an existing project, and the containers, infrastructure, pipeline, deployment and monitoring are being built here from scratch.

## Credit

The application code comes from [jaiswaladi246/Azure-DevOps-Corporate-Project](https://github.com/jaiswaladi246/Azure-DevOps-Corporate-Project) by Aditya Jaiswal (DevOps Shack). The original repository has no licence, and the application code is not my work. The original DevOps files were removed so that the DevOps setup could be rebuilt independently. They remain in this repository's git history, in commit `4419c4b`.

## What the application does

- **Projects:** client, owner, health, priority, progress, budget, milestones, time entries and status updates, with CSV export.
- **Clients and people:** client companies with their contacts, and team members with their titles and departments.
- **Dashboard:** portfolio health with charts.
- **Roles:** Admin, Project Manager, Member and Viewer.
- **Access requests:** a new user signs up and stays pending until an admin approves them and picks a role.

## Components

| Path | Purpose | Stack |
|---|---|---|
| `frontend/` | Web interface | React 19, Vite. The build output in `dist/` is static files. |
| `frontend/nginx/default.conf.template` | Web server configuration for the front end | nginx |
| `backend/` | REST API | Node.js 22, Express 5, PostgreSQL |
| `backend/src/db/migrations/` | Database schema, applied by the API on start | SQL |

## Build and test commands

| | Backend (`backend/`) | Frontend (`frontend/`) |
|---|---|---|
| Install dependencies | `npm ci` (add `--omit=dev` for production) | `npm ci` |
| Lint | none | `npm run lint` |
| Test | `npm test`, or `npm run test:ci` for JUnit and Cobertura reports | `npm test`, or `npm run test:ci` for a JUnit report |
| Build | none | `npm run build` (output in `dist/`) |
| Start | `node src/server.js` | Serve `dist/` with nginx |

The backend tests need a running PostgreSQL. By default they connect to `localhost:5432`, database `shackpulse_test`, user and password `shackpulse`, and they can be changed with the `DB_*` variables below. The frontend tests need no database.

## Runtime behaviour

### Backend API

- Listens on port `8080` (`PORT`).
- On start it waits up to about 60 seconds for the database, applies migrations and inserts demo data if the database is empty.
- Stops gracefully on `SIGTERM`.
- Logs are JSON, written to standard output.

| Endpoint | Purpose |
|---|---|
| `/healthz` | Liveness. The process is running. It does not check the database. |
| `/readyz` | Readiness. Returns `503` if the database does not answer. |
| `/metrics` | Prometheus metrics |
| `/api/info` | Environment, version, build ID, commit and pod name |

### Backend environment variables

| Variable | Purpose | Default |
|---|---|---|
| `DB_HOST`, `DB_PORT`, `DB_NAME` | Database location | `localhost`, `5432`, `shackpulse` |
| `DB_USER`, `DB_PASSWORD` | Database login. **The password is a secret.** | `shackpulse`, `shackpulse` |
| `DB_SSL` | Use TLS to the database (needed for Azure Database for PostgreSQL) | `false` |
| `JWT_SECRET` | Signs login tokens. **A secret.** Required when `NODE_ENV=production`. | development-only value |
| `SEED_ADMIN_PASSWORD` | Password of the seeded admin, `admin@devopsshack.com`. **A secret.** | `Admin@123` |
| `SEED_DEMO_PASSWORD` | Password of the seeded demo users. **A secret.** | `Demo@1234` |
| `NODE_ENV` | `production` in containers | `development` |
| `APP_ENV` | `local`, `dev` or `prod`. Shown in the UI. | `local` |
| `DEMO_LOGINS` | Allow demo users to sign in | `true`, except when `APP_ENV=prod` |
| `MIGRATE_ON_START`, `SEED_ON_START` | Apply the schema and demo data on start | `true`, `true` |
| `ALLOWED_EMAIL_DOMAINS` | Email domains allowed to sign up, comma-separated, or `*` | `devopsshack.com` |
| `APP_VERSION`, `BUILD_ID`, `COMMIT_SHA` | Shown by `/api/info`, for tracing a release | package version, `local`, `local` |
| `CORS_ORIGIN` | Allowed browser origins | `*` |
| `LOG_LEVEL`, `RATE_LIMIT_PER_MIN`, `JWT_EXPIRES_IN`, `DB_POOL_MAX` | Tuning | `info`, `300`, `12h`, `10` |
| `POD_NAMESPACE` | Shown by `/api/info` | none |

### Front end

- The browser app calls relative `/api` paths, so the web server must forward `/api`, `/healthz` and `/readyz` to the API.
- `frontend/nginx/default.conf.template` does this. It listens on port `8080`, forwards to the address in the `API_UPSTREAM` environment variable, answers `/nginx-health` itself and serves `index.html` for all other routes.
- The official nginx container images render files from `/etc/nginx/templates/*.template` into `/etc/nginx/conf.d/` at start, filling in environment variables.
- For local development, `npm run dev` serves on port `5173` and forwards `/api` to `http://localhost:8080`.

## Checkpoint (2026-11-30, Argo CD and monitoring)

**Branch:** `main`. The environment was rebuilt from scratch with the new setup, and it worked. Azure resources are billed until destroyed (see the last rebuild step).

### What was tested

| Test | Result |
|---|---|
| `terraform apply` | Worked: 19 resources created |
| Pipeline: tests, build, push to ACR, tag update | Worked |
| Ansible installs k3s | Worked: `failed=0` |
| Argo CD installed with Helm | Worked: chart `10.20.0`, Argo CD `v3.6.3` |
| External Secrets: Key Vault passwords and ACR token | Worked: all secrets synced |
| App running, `/readyz` from the internet | Worked: `{"status":"ready"}` |
| Signing in through the browser | Worked |
| Automatic deployment after a merge (pull request #6) | Worked: Argo CD deployed the new images without any commands |
| Monitoring installed (pull request #7) | Worked: all pods running, Prometheus reads the backend (`up = 1`) |
| Rollback, self-healing, the `BackendDown` alert firing, saving data across restarts | **Not tested yet** |

### How it works

1. A merge to `main` runs the tests and builds the images.
2. The pipeline pushes both images to ACR, tagged with the commit ID.
3. The `update-tags` job writes the new tag into `k8s/kustomization.yml` and pushes that change to `main`.
4. Argo CD, running inside k3s, sees the change and updates the cluster.

| Part | What it does |
|---|---|
| **Terraform** | Resource group, ACR, GitHub identity (OIDC), network, NSG, two VMs in `southindia` (`vm-ansible` `Standard_B2ats_v2`, `vm-k3s` `Standard_B2as_v2`), Key Vault `kv-shackpulse-01` and role assignments |
| **Ansible** (`ansible/site.yml`) | Installs k3s. Nothing else. |
| **Helm** | Installs Argo CD on `vm-k3s`. Argo CD also uses Helm charts to install External Secrets and monitoring. |
| **Argo CD** (`argocd/`) | Four Applications: External Secrets, the app (`k8s/`), the monitoring chart, and our monitoring files (`monitoring/`) |
| **External Secrets** | Copies the passwords from Key Vault into Kubernetes Secrets, and gets a new ACR pull token every hour. It logs in with the identity of `vm-k3s`. |
| **Kubernetes files** (`k8s/`) | Namespace, secrets, PostgreSQL 17 StatefulSet, backend and frontend Deployments, Services and a Traefik Ingress. `kustomization.yml` lists the files and holds the image tag. |
| **Monitoring** (`monitoring/`) | Prometheus, Grafana and Alertmanager (`kube-prometheus-stack` `94.2.2`), a ServiceMonitor for the backend `/metrics`, the `BackendDown` alert, and the Grafana login from Key Vault |
| **GitHub Actions** (`.github/workflows/ci.yaml`) | Tests, lint, image builds, push to ACR and the tag update. It does not connect to the VM. |

**Azure Database for PostgreSQL** was not deployed: Azure refused it in `southindia`, and returned `SkuNotAvailable` for `B1ms` in `centralindia` and `southeastasia`. The code is kept in `terraform/postgres.tf.disabled`.

### Roll back a bad release

1. On an up-to-date `main`, find the bad deploy commit: `git log --oneline -- k8s/kustomization.yml`. These commits start with `Deploy`.
2. `git revert --no-commit <commit-id>`
3. `git commit -m "Roll back bad release [skip ci]"` and `git push`.
4. Argo CD puts the previous version back.

Keep `[skip ci]`. Without it the pipeline rebuilds the current code, which still has the bug, and deploys it again. Fix the code before the next normal merge. A rollback does not undo database changes made by migrations. Do not use the rollback button in Argo CD: it does not work while automatic sync is on, and it does not change Git.

### Known limits

- One VM (not highly available), HTTP only, no database backups, no deployment approval, local Terraform state.
- Rollback is manual (`git revert`).
- A green pipeline only means the tag was updated in Git. Check Argo CD to see whether the deployment worked.
- Do not re-run old workflow runs: that can put an older version back.
- External Secrets uses the VM identity. Its documentation marks this login method as deprecated and recommends Workload Identity. Any pod on the VM could use the same identity.
- Monitoring runs on the same VM as the app, so it stops if the VM stops. Alerts are not sent anywhere yet. There is no ShackPulse dashboard in Grafana yet, and no central logs.
- Argo CD and Grafana are reached only through SSH tunnels. Argo CD still uses its first admin password.
- Argo CD itself is installed by hand with Helm, not from Git.
- Self-healing is on: Argo CD undoes changes made by hand in the cluster.

### Rebuild the environment

These steps were run on 2026-11-29 and 2026-11-30 and worked. Signing in to Grafana (step 16) has not been recorded as tested.

1. Install Git, the Azure CLI and Terraform 1.9 or newer. Clone this repository and run `az login`.
2. Create `terraform/terraform.tfvars` (ignored by Git) with `subscription_id`, `acr_name` and `my_ip_cidr` (your public IPv4 address followed by `/32`, in quotes; `curl -4 ifconfig.me` shows it). The registry name `shubhamacr01` and vault name `kv-shackpulse-01` must be globally unique. If you change one, also change it in the files in `k8s/` and `monitoring/`, and in the `ACR_LOGIN_SERVER` variable.
3. The VMs expect the SSH key `~/.ssh/shackpulse_k3s.pub`. If needed: `ssh-keygen -t rsa -b 4096 -f ~/.ssh/shackpulse_k3s`.
4. In `terraform/`: `terraform init`, `terraform plan -out=tfplan`, then `terraform apply tfplan`. **Billing starts here.** A saved plan does not ask for confirmation.
5. Add four secrets to Key Vault: `postgres-password`, `jwt-secret`, `admin-password` and `grafana-password`. For each: `az keyvault secret set --vault-name kv-shackpulse-01 --name <name> --value "$(openssl rand -hex 24)" --output none`. The value is random and never shown.
6. In GitHub Actions variables, update `AZURE_CLIENT_ID` (`terraform output -raw github_client_id`). Also needed: `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `ACR_LOGIN_SERVER`.
7. Push the images: **Actions > Build > Run workflow** on `main` (or `gh workflow run ci.yaml --ref main`). Check that both push jobs and `Update image tags` passed. Then `git pull`.
8. On `vm-ansible` (`ansible_public_ip` output): `sudo apt update`, `sudo apt install -y ansible git`, `ssh-keygen -t ed25519 -f ~/.ssh/ansible_k3s -C "ansible-control"`.
9. From your computer, **append** the control node's `ansible_k3s.pub` line to `~/.ssh/authorized_keys` on `vm-k3s` (`public_ip` output). Use `>>`, never `>`. Never copy a private key.
10. On `vm-ansible`: `git clone https://github.com/B0TL0F/Azure-DevOps-Corporate-Project.git shackpulse`, then in `shackpulse/ansible` copy `inventory.ini.example` to `inventory.ini` and set the `k3s_private_ip` output.
11. Install k3s: `eval "$(ssh-agent -s)"`, `ssh-add ~/.ssh/ansible_k3s`, then `ansible-playbook -i inventory.ini site.yml`.
12. On `vm-k3s`, install Helm and Argo CD:
    ```bash
    curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4
    bash get_helm.sh
    sudo /usr/local/bin/helm install argocd argo-cd --repo https://argoproj.github.io/argo-helm --version 10.20.0 \
      -n argocd --create-namespace --kubeconfig /etc/rancher/k3s/k3s.yaml --wait --timeout 5m
    ```
13. On `vm-k3s`, give Argo CD its four applications:
    ```bash
    B=https://raw.githubusercontent.com/B0TL0F/Azure-DevOps-Corporate-Project/main/argocd
    for f in external-secrets shackpulse monitoring monitoring-config; do sudo k3s kubectl apply -f $B/$f.yml; done
    ```
14. Check, and wait a few minutes if needed: `sudo k3s kubectl -n argocd get applications` should show all four as `Synced` and `Healthy`. `sudo k3s kubectl -n shackpulse get externalsecrets,pods` should show the secrets synced and the pods running.
15. Open `http://<public_ip>/`. Sign in as `admin@devopsshack.com` with the `admin-password` secret. HTTP is not encrypted: test only, on a trusted network, with no real data.
16. Dashboards, through SSH tunnels from your computer:
    - Argo CD: `ssh -i ~/.ssh/shackpulse_k3s -L 8081:localhost:8081 azureuser@<public_ip> "sudo k3s kubectl -n argocd port-forward svc/argocd-server 8081:443"`, then `https://localhost:8081`, user `admin`, password from the `argocd-initial-admin-secret` secret in the `argocd` namespace.
    - Grafana: `ssh -i ~/.ssh/shackpulse_k3s -L 3000:localhost:3000 azureuser@<public_ip> "sudo k3s kubectl -n monitoring port-forward svc/monitoring-grafana 3000:80"`, then `http://localhost:3000`, user `admin`, password from the `grafana-password` secret.
17. After this, merges to `main` deploy automatically through Argo CD.
18. When finished, run `terraform destroy` on the computer that ran `apply`. This deletes the database, its data and the Key Vault secrets. Check that `az group exists --name rg-shackpulse` prints `false`.

While resources are destroyed, the push jobs on `main` fail. Add `[skip ci]` to a commit message to skip the workflow.

### Next steps

1. Practise explaining each file for interviews.
2. Test rollback and the `BackendDown` alert.
3. Improvements: a ShackPulse dashboard in Grafana, alerts sent to email or Slack, HTTPS, database backups, deployment approval, automatic rollback (Argo Rollouts), security scanning, network policies, remote Terraform state, Workload Identity, central logs (Loki), Docker Compose.

## DevOps work to build

| Stage | What |
|---|---|
| 1 | Dockerfiles and `.dockerignore` for both parts, and a Docker Compose file to run everything locally |
| 2 | Terraform: resource group, container registry, Key Vault, PostgreSQL, Kubernetes cluster, identities with least privilege |
| 3 | GitHub Actions pipeline: tests, lint, security scans, build and push images, deploy to DEV, approval, deploy to PROD |
| 4 | Kubernetes manifests or Helm charts: deployments, services, probes, autoscaling, ingress with HTTPS, network policies |
| 5 | Secrets from Key Vault |
| 6 | Monitoring with Prometheus and Grafana, and alerts |

## How this was built

The DevOps setup was built with the help of an AI assistant (Claude Code). The project owner wrote many of the Terraform and Ansible files with guidance and review, ran the setup and fixed errors along the way. The assistant wrote some files on request, including parts of the pipeline, the shell scripts, the Kubernetes files, the Key Vault and deployment role Terraform, several playbooks, the move to Argo CD and External Secrets, and the monitoring setup. The application code is credited above.
