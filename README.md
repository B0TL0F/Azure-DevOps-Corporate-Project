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

## Checkpoint (2026-11-29)

**Branch:** `main`. The full path worked end to end: merge to `main`, tests, image build, push to ACR, deploy to k3s. The site answered on `/readyz` with the database connected. Azure resources are billed until destroyed (see the last rebuild step).

### Setup

- **Terraform:** resource group, ACR, GitHub identity (OIDC), network, NSG, two VMs in `southindia` (`vm-ansible` `Standard_B2ats_v2`, `vm-k3s` `Standard_B2as_v2`), Key Vault `kv-shackpulse-01`, and role assignments including a custom Run Command role for GitHub on `vm-k3s` only (21 resources).
- **Ansible** (`ansible/site.yml`): installs k3s, sets up the ACR pull secret (refreshed every 2 hours by a systemd timer), copies secrets from Key Vault into Kubernetes, and deploys the app.
- **Kubernetes** (`k8s/`): PostgreSQL 17 StatefulSet with a local volume, backend and frontend Deployments, Services and a Traefik Ingress.
- **GitHub Actions** (`.github/workflows/ci.yaml`): tests, lint and image builds. On `main` it also pushes images tagged with the commit SHA, then runs `scripts/deploy-app.sh` on `vm-k3s` through Azure VM Run Command.
- **Azure Database for PostgreSQL** was not deployed: Azure refused it in `southindia`, and returned `SkuNotAvailable` for `B1ms` in `centralindia` and `southeastasia`. The code is kept in `terraform/postgres.tf.disabled`.

**Known limits:** one VM (not highly available), HTTP only, no database backups, no deployment approval, no automatic rollback, no monitoring, local Terraform state. CD updates only the two application images. Kubernetes, Ansible and Terraform changes are applied by hand. Signing in through the browser has not been recorded as tested.

### Rebuild the environment

1. Install Git, the Azure CLI and Terraform 1.9 or newer. Clone this repository (or `git switch main` and `git pull`). Run `az login`.
2. Create `terraform/terraform.tfvars` (ignored by Git) with `subscription_id`, `acr_name` and `my_ip_cidr` (your public IPv4 address followed by `/32`, in quotes). The registry name `shubhamacr01` and vault name `kv-shackpulse-01` must be globally unique. If you change one, also change it in the Ansible scripts, the files in `k8s/` and `scripts/deploy-app.sh`.
3. The VMs expect the SSH key `~/.ssh/shackpulse_k3s.pub`. If needed: `ssh-keygen -t rsa -b 4096 -f "$HOME\.ssh\shackpulse_k3s"`.
4. In `terraform/`: `terraform init`, `terraform plan`, `terraform apply`. **Billing starts here.**
5. Add three secrets to Key Vault: `postgres-password`, `jwt-secret` and `admin-password`. Use long random values (letters and numbers) and keep them out of Git: `az keyvault secret set --vault-name kv-shackpulse-01 --name <name> --value "<value>"`. A value typed this way can stay in your shell history, so clear it afterwards.
6. In GitHub Actions variables, update `AZURE_CLIENT_ID` (`terraform output -raw github_client_id`). Also needed: `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `ACR_LOGIN_SERVER`.
7. Push the images: **Actions > Build > Run workflow** on `main`. **The `deploy` job is expected to fail this first time**, because the app is not on k3s yet. Check that both push jobs passed.
8. On `vm-ansible` (`ansible_public_ip` output): `sudo apt update`, `sudo apt install -y ansible git`, `ssh-keygen -t ed25519 -f ~/.ssh/ansible_k3s -C "ansible-control"`.
9. From your computer, connect to `vm-k3s` (`public_ip` output) and **append** the control node's `ansible_k3s.pub` line to `~/.ssh/authorized_keys` (use `>>`). Never copy a private key.
10. On `vm-ansible`: `git clone https://github.com/B0TL0F/Azure-DevOps-Corporate-Project.git shackpulse`, then in `shackpulse/ansible` copy `inventory.ini.example` to `inventory.ini` and set the `k3s_private_ip` output.
11. First deployment, using the commit the workflow built in step 7: `eval "$(ssh-agent -s)"`, `ssh-add ~/.ssh/ansible_k3s`, then `ansible-playbook -i inventory.ini site.yml -e image_tag=$(git rev-parse HEAD)`. Make sure `main` has not moved since step 7.
12. Open `http://<public_ip>/`. Sign in as `admin@devopsshack.com` with the `admin-password` secret. HTTP is not encrypted: test only, on a trusted network, with no real data.
13. After this, merges to `main` deploy automatically.
14. When finished, run `terraform destroy` on the computer that ran `apply`. This deletes the database, its data and the Key Vault secrets. Check that `az group exists --name rg-shackpulse` prints `false`.

While resources are destroyed, the push and deploy jobs on `main` fail. Add `[skip ci]` to a commit message to skip the workflow.

These rebuild steps were written from the working setup but have not been run again from scratch.

### Next steps

1. Practise explaining each file for interviews.
2. Improvements: HTTPS, database backups, deployment approval, rollback, monitoring (Prometheus and Grafana), security scanning, network policies, remote Terraform state, automating the control node setup, Docker Compose.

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

The DevOps setup was built with the help of an AI assistant (Claude Code). The project owner wrote many of the Terraform and Ansible files with guidance and review, ran the setup and fixed errors along the way. The assistant wrote some files on request, including parts of the pipeline, the shell scripts, the Kubernetes files, the Key Vault and deployment role Terraform, and several playbooks. The application code is credited above.
