# Bootstrap guide (one-time setup)

Bootstrapping is the setup the deployment pipeline needs but can't create for itself: a resource group, an identity for GitHub Actions to sign in as, the trust between GitHub and Azure, and the GitHub-side protections. An admin does this **once per environment**. After that, all infrastructure and code changes go through the pipeline.

## Prerequisites (on your own machine)

These change nothing in Azure.

1. Install the Azure CLI:
   - Windows: `winget install --exact --id Microsoft.AzureCLI`
   - macOS: `brew install azure-cli`
   - Linux: see https://learn.microsoft.com/cli/azure/install-azure-cli
2. Restart your terminal (or editor) so `az` is found.
3. Sign in and install Bicep:
   ```
   az login
   az bicep install
   ```
4. Check you are on the right subscription:
   ```
   az account show --query "{name:name, id:id, tenant:tenantId}" -o table
   ```
   If not, run `az account set --subscription "<name or id>"`.
5. Recommended: the **Bicep** extension for VS Code (by Microsoft).

You need:
- **Owner** (or Contributor + User Access Administrator) on the subscription, because bootstrap creates role assignments.
- Permission to **create groups in Microsoft Entra ID** (e.g. Groups Administrator), because bootstrap creates the SQL admins group.

## Part 1: Azure

Files: `infra/bootstrap/bootstrap.bicep` (template), `infra/bootstrap/bootstrap.bicepparam` (values), and `infra/bicepconfig.json` (enables the Microsoft Graph extension used to create the Entra group).

### 1. Register resource providers (once per subscription)

Azure services must be switched on for a subscription before anything can use them. The pipeline identity only has rights inside one resource group, so it can't do this itself:

```
az provider register --namespace Microsoft.App --wait
az provider register --namespace Microsoft.ContainerRegistry --wait
az provider register --namespace Microsoft.Network --wait
az provider register --namespace Microsoft.Sql --wait
az provider register --namespace Microsoft.Web --wait
az provider register --namespace Microsoft.OperationalInsights --wait
az provider register --namespace Microsoft.Insights --wait
az provider register --namespace Microsoft.ManagedIdentity --wait
```

Providers that are already registered are skipped.

### 2. Deploy the bootstrap template

This creates:

| Resource | Purpose |
|---|---|
| Resource group `rg-leave-<env>` | Holds everything for this environment |
| Managed identity `id-github-<env>` | The account GitHub Actions signs in as. No password exists. |
| Federated credential | Trust: Azure only accepts sign-ins from this repo when the job runs in the GitHub Environment `<env>` |
| Role: Contributor on the resource group (for `id-github-<env>`) | The pipeline can build and change resources in this resource group only. It cannot grant permissions. |
| Managed identity `id-migrate-<env>` | The account the database migration job runs as |
| Role: AcrPull on the resource group (for `id-migrate-<env>`) | The migration job can pull its image from the container registry. Granted here so the pipeline never needs permission to grant roles. |
| Entra group `sql-admins-leave-<env>` | Becomes the SQL server's admin. Members: `id-migrate-<env>` (runs migrations and creates the app's database user) and the admin who ran bootstrap (break-glass access). |

1. Check the values in `bootstrap.bicepparam` (region, environment name, `owner/repo`).
2. Preview (changes nothing):
   ```
   az deployment sub what-if --location australiasoutheast --parameters infra/bootstrap/bootstrap.bicepparam
   ```
   Some role assignments may show as "unsupported". They can't be predicted before the identities exist. That's normal.
3. Deploy:
   ```
   az deployment sub create --name bootstrap-prod --location australiasoutheast --parameters infra/bootstrap/bootstrap.bicepparam
   ```
   If it prints `DeploymentNotFound`, it's a CLI timing glitch. Run the same command again (it's safe to repeat).
4. Note the `outputs`:
   - `clientId`: goes into GitHub (Part 2).
   - `sqlAdminGroupId`: paste into `infra/main.prod.bicepparam` as `sqlAdminGroupId`, then commit.

   Get the tenant and subscription IDs with:
   ```
   az account show --query "{tenant:tenantId, subscription:id}" -o table
   ```
5. Verify:
   ```
   az identity federated-credential list -g rg-leave-prod --identity-name id-github-prod --query "[].subject" -o tsv
   ```
   Expect `repo:<owner>/<repo>:environment:prod`.

## Part 2: GitHub

Environments with required reviewers and branch rules need a **public repo or a paid GitHub plan** (Pro, Team or Enterprise).

### 1. Create the environment

1. Go to **Settings → Environments → New environment**.
2. Name it exactly `prod`. It must match the trust in Part 1, or Azure rejects the sign-in.
3. Tick **Required reviewers** and add the approvers.
4. Under **Deployment branches and tags**, choose **Selected branches and tags** and add `main`.

A job targeting `prod` now waits for approval and only runs from `main`.

### 2. Add environment variables

On the `prod` environment page, under **Environment variables**, add:

| Name | Value |
|---|---|
| `AZURE_CLIENT_ID` | `clientId` from the bootstrap output |
| `AZURE_TENANT_ID` | Tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Subscription ID |

These are IDs, not passwords, so they're variables rather than secrets. Only jobs in `prod` can read them.

### 3. Protect `main`

1. Go to **Settings → Rules → Rulesets → New branch ruleset**.
2. Set the name to `protect-main`, enforcement **Active**, and target the **default branch**.
3. Tick **Restrict deletions** and **Block force pushes**.
4. On a team, also tick **Require a pull request before merging**.

### 4. Turn on secret scanning

Go to **Settings → Advanced Security** and enable **Secret Protection** and **Push protection**.

## Adding another environment (e.g. staging)

1. Copy `bootstrap.bicepparam`, change `environmentName`, and deploy with a new `--name` (e.g. `bootstrap-staging`).
2. Create a matching GitHub Environment with its own three variables.

Each environment gets its own identity, so one environment can never deploy to another.

## When bootstrap is done

The pipeline can now sign in to Azure as `id-github-<env>`. Nobody needs to make manual changes in the portal from here. Use the portal only to inspect.

## How deploys work after bootstrap

Workflow `.github/workflows/deploy-prod.yml` runs on every push to `main` (or by hand from the **Actions** tab). It waits for approval, then:

1. **Infrastructure:** previews (`what-if`) and deploys `infra/main.bicep` with `infra/main.prod.bicepparam`. Every deploy is safe to repeat; only differences are applied.
2. **Migrations:** builds `backend/Dockerfile.migrate`, pushes it to the registry, and runs the Container Apps job `job-migrate-<env>`. The job runs inside the private network (the database has no public access), creates the app's database user if missing, then runs `kysely migrate latest`. If it fails, the deploy stops here and the old app keeps running.
3. **Backend:** deploys `backend/` to App Service.
4. **Frontend:** builds `frontend/` and uploads it to the Static Web App.

The site URL is printed at the end of the run.

### What `infra/main.bicep` builds

| Module | Resources |
|---|---|
| `modules/network.bicep` | VNet with subnets for the app, private endpoints and the job; private DNS for SQL |
| `modules/monitoring.bicep` | Log Analytics (30 days) and Application Insights |
| `modules/sql.bicep` | SQL server (Entra-only, public access off, TLS 1.2, auditing to Log Analytics), Basic database, private endpoint |
| `modules/registry.bicep` | Container registry (Basic, admin user off) |
| `modules/app-service.bicep` | B1 Linux plan, Node 24 web app with its own identity (`id-app-<env>`), VNet integration, FTP and password deploys off |
| `modules/migration-job.bicep` | Container Apps environment (inside the VNet, internal only) and the manual migration job |
| `modules/static-web-app.bicep` | Standard Static Web App linked to the backend (same-origin `/api`, backend only accepts the Static Web App) |

All modules use pinned versions of [Azure Verified Modules](https://aka.ms/avm). To update one, change the version, run `what-if`, review, then merge.

### Database access model

| Who | Access | How |
|---|---|---|
| App (`id-app-<env>`) | Read and write rows only | Database user created by the migration job |
| Migration job (`id-migrate-<env>`) | Admin | Member of `sql-admins-leave-<env>` |
| People | Admin (break-glass) | Member of `sql-admins-leave-<env>`. The database is private, so access needs a machine inside the network. |

There are no SQL passwords anywhere (Entra-only authentication).
