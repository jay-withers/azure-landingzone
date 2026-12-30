# azure-landingzone

Terraform for a single-subscription Azure landing zone, built as a home lab on a
personal subscription with a £10/month budget.

One repo, one component per landing zone concern, one Terraform state each.
`bootstrap` is applied by hand. The rest plan on every merge and apply when you
run `cd-terraform` (see [Delivery](#delivery)).

## Components

| Component | Owns | Standing cost |
| --------- | ---- | ------------- |
| [`bootstrap`](terraform/bootstrap/) | Two state storage accounts, platform and landing zone (Entra-only, versioned, delete-locked). Its own state is local | cents/month |
| [`management`](terraform/management/) | Log Analytics workspace with a daily ingestion cap, shared action group, LA daily-cap alert | per GB ingested, capped |
| [`governance`](terraform/governance/) | Subscription policy assignments, activity log routing, spend budget, Service Health, admin-failure and privilege-change alerts, foundational Defender CSPM | free |
| [`connectivity`](terraform/connectivity/) | Hub VNet, private DNS zones, spoke route table, Azure Firewall (off by default) with health/SNAT alerts | ~$2/month with the firewall off |
| [`landingzones`](terraform/landingzones/) | A resource group per landing zone, plus the identity its pipeline authenticates as, its grants on the hub, and its own state container | free |

Apply in that order. On a fresh subscription that means by hand, because the
pipeline's identity is created by `bootstrap`:

```bash
make apply C=bootstrap
make apply C=management
make apply C=governance
make apply C=connectivity
make apply C=landingzones
```

After that, `cd-terraform` applies the last four in the same order. Nothing
enforces the order for a hand apply, and it is not arbitrary:

- **`bootstrap` first** — every other component's `backend.tf` points at the
  storage account it creates, so none of them can even `init` until it exists.
- **`management` next** — it has no other dependencies, and `governance` reads its Log
  Analytics workspace to route activity logs. Applying `governance` first fails at
  plan time with a "not found".
- **`governance` before `connectivity`** so the policy guardrails exist before the
  infrastructure that must satisfy them. This is also why every component tags its
  resource groups with `environment`: governance assigns the built-in *Require a tag
  on resource groups* policy, whose effect is **Deny**. Remove that tag from any
  component and resource group creation across the whole subscription starts failing.
- **`landingzones` last** — it reads `connectivity`'s hub VNet and discovers its
  private DNS zones to grant against them. It also looks up bootstrap's landing
  zone state account to vend each landing zone's state container.

Spokes then deploy into the resource groups `landingzones` vends. They live in
their own repos: [terraform-root-aks](https://github.com/jay-withers/terraform-root-aks)
is the one today (the `aks` landing zone).

## Cost, because the budget is the binding constraint

The budget is £10/month for everything combined, and nothing stops spend that goes
over it. Two resources in a normal landing zone blow straight through that:

| Resource | Hourly | If left running |
| -------- | ------ | --------------- |
| Azure Firewall Basic | ~$0.40 | ~$290/mo — **uses the whole budget in under two days** |
| Azure Firewall Standard | ~$1.25 | ~$910/mo |
| Azure Bastion Basic | ~$0.19 | ~$140/mo — uses the whole budget in about three days |

The firewall is therefore **off by default** and toggled on per session. Bastion
isn't here at all — see below.

A three-hour session with the firewall on costs a few dollars, which is fine.
A month does not exist within the budget. So:

```bash
make apply C=connectivity TFARGS='-var firewall_enabled=true'
# ... work ...
make apply C=connectivity      # off again; the policy and its rules persist
```

The firewall **policy** is deliberately not toggled. Azure only bills a policy
when it is shared across multiple firewalls, so a single-firewall policy is free
to leave standing — meaning your rules survive the firewall being destroyed and
come back unchanged when you flip it on. You are cycling the compute, not the
configuration.

`make cost` prints what is currently switched on.

Three more things that matter more than the firewall on this budget:

- **The Log Analytics daily cap.** Ingestion is billed per GB with no default
  ceiling, and AKS logs will produce several GB/day unattended. `management` sets
  `daily_quota_gb = 0.1`, at most about $8/month. Normal use peaks near 0.005 GB a
  day, so reaching the cap means something is logging out of control. Collection then
  stops until the workspace's daily reset, and the alert below emails you.
- **The budget alert.** It goes to `alert_email_address`, which isn't committed,
  as this repo is public: CI reads it from the `TF_VAR_ALERT_EMAIL_ADDRESS` secret
  github-repos sets on the `apply` environment, and a local plan needs
  `TF_VAR_alert_email_address` exported. A budget only notifies, it never caps.
  The same address gets a forecast warning at 100% and Cost Management's daily
  anomaly alert. `monthly_budget` is 10, in the billing currency (GBP): what I'm
  willing to pay, since no credit or spending limit sits behind it.
- **The operational alerts.** They go to the same address, through a shared action
  group in `management`: the Log Analytics daily cap actually being
  hit — the most direct signal that ingestion just stopped — and `governance`'s
  Service Health and failed admin-operation alerts. It's picked up automatically by `connectivity`'s
  firewall health/SNAT alerts once `firewall_enabled=true` — no separate toggle,
  they're destroyed along with the firewall when it's switched off. All free
  except the firewall's two metric alerts, ~$0.10/rule/month each while it's on.
- **There is no Bastion in this repo, on purpose.** The free Developer SKU cannot
  reach peered VNets, so it can't serve spokes from the hub — and a hub Basic
  bastion is ~$140/month. So each spoke deploys its own free Developer bastion next
  to its VM instead, which is what `terraform-root-aks` already does. Better still,
  check whether you need a VM: for a private AKS cluster `az aks command invoke`
  runs `kubectl` inside the cluster for free, with no jump box, bastion or VPN.

## A landing zone is a resource group, not a subscription

Real ALZ vends a subscription per platform or application landing zone. With one
subscription, [`landingzones`](terraform/landingzones/) makes the **resource group**
the boundary instead, and vends alongside it a user-assigned identity federated to
the workload's GitHub repository. The workload repo's pipeline authenticates as that
identity and can write only inside its own resource group.

What that keeps from the real thing:

- **A genuine RBAC boundary.** `Contributor` on one resource group cannot touch
  another, and cannot grant roles, so it cannot widen its own access.
- **Per-landing-zone policy** — `azurerm_resource_group_policy_assignment` scopes
  fine. You lose the *hierarchy*, not policy scoping.
- **Cost grouping**, since Cost Management groups by resource group — which on a
  small budget is the view that matters.
- **`az group delete`** as a teardown primitive.

What it loses: **quota isolation.** vCPU and public IP limits are subscription-wide,
so one landing zone can starve another. Irrelevant here — the budget runs out first.

Also note the workload no longer creates its own resource group. The group *is* the
thing being vended, and the vended identity has no rights to create resource groups,
so the workload looks its group up and deploys into it.

### Cross-boundary grants are the interesting part

Resource-group Contributor stops at the landing zone, so anything reaching into the
hub needs an explicit, targeted grant — and vending those deliberately is the whole
point. Granting `Contributor` at subscription scope to avoid the bookkeeping throws
the boundary away entirely.

- **Peering is a write on both VNets.** Without a grant on the hub the spoke creates
  only its half and the peering sits Disconnected. `landingzones` defines a **custom
  role** with just the five peering actions rather than using `Network Contributor`,
  which would also permit editing the hub's subnets and NSGs.
- **DNS zone links** are writes on the zone, so `Private DNS Zone Contributor` is
  granted per zone — a landing zone links only the zones it was given.
- **Creating role assignments** needs `Role Based Access Control Administrator`,
  which `Contributor` does not include. AKS needs it (subnet grants, ACR pull), so
  it is opt-in per landing zone via `rbac_administrator` and scoped to that landing
  zone's own resource group. Chosen over `User Access Administrator` because it
  cannot itself assign Owner or UAA, so the boundary can't be escaped.

Custom role definitions, identities, federated credentials and role assignments are
all free.

## How components find each other

Components do **not** read each other's state. A consumer reconstructs the
producer's resource names in its own `locals.naming.tf`, with the same formula
and the producer's suffix, then looks the resource up with a data source —
[`governance/data.tf`](terraform/governance/data.tf) is the worked example.

This is why: the lookup is byte-identical whether state is local or remote, whether
components are applied by hand or by separate pipelines, and whether a pipeline
checks out the whole repo or one directory. Nothing about the wiring needs to
change as this grows. `terraform_remote_state` would need rewriting at every one of
those transitions.

The cost is that a consumer can only read values it can *name* — VNet IDs, subnet
IDs, zone IDs, workspace IDs. That covers landing zone layering; it would not cover
passing arbitrary computed values around.

**The contract is the `workload` variable.** Each component's `workload` plus
`environment` determines every name it produces. Changing `workload` renames
everything and breaks every consumer, so consumers declare the producer's workload
explicitly (e.g. `management_workload` in `governance`).

## State

Remote, in `azurerm` backends, across two storage accounts that `bootstrap` creates:

| Store | Account | Holds | Who can write |
| ----- | ------- | ----- | ------------- |
| platform | `sttfstatedevcbe0` in `rg-tfstate-dev` | container `tfstate`, one `<component>.tfstate` per component here | `state_stores.platform.blob_contributors` |
| landingzones | `stlzstatedevcbe0` in `rg-lzstate-dev` | one container per landing zone, named after its key | that landing zone's identity, scoped to its container, plus break-glass admins |

Each component's `backend.tf` holds the platform literals, because backend blocks
cannot take variables. Workload state sits in a separate account so no grant on it,
at any scope, can reach platform state. `landingzones` vends each container next to
the landing zone's resource group and identity, and grants Storage Blob Data
Contributor on **that container only**, so one workload cannot read or lock
another's state. A workload repo takes its backend block from the `backend_config`
output and sets `ARM_USE_AZUREAD=true` in its pipeline. It needs no
`resource_group_name`, since with Entra auth the backend talks to the blob endpoint
directly.

**`bootstrap` keeps its own state locally**, and gitignored. It creates the account,
so storing its state there would let a bootstrap destroy delete the state it is
running from. That is cheap to accept: the account name is seeded from the
subscription ID rather than drawn at random, so every name bootstrap produces is
deterministic and lost state is a few `terraform import`s.

What protects the account:

- **Entra-only auth.** Shared keys are disabled and every backend sets
  `use_azuread_auth`. Owner on the subscription grants no blob data access, so
  readers and writers are listed in bootstrap's `state_stores.<store>.blob_contributors`,
  which assigns Storage Blob Data Contributor. A `403` on `init` means you are missing
  from that list.
- **Versioning plus 30-day soft delete** on blobs and containers. Every write keeps
  the previous version, so a bad state write is recovered by promoting an earlier
  version in the portal or with `az storage blob copy`.
- **A `CanNotDelete` lock** and `prevent_destroy` on both accounts, and
  `prevent_destroy` on every container. Removing one has to be a deliberate
  two-step change. Retiring a landing zone means destroying its workload first, then
  lifting `prevent_destroy` on its container.

State locking is a blob lease. If a crashed run leaves one behind:

```bash
az storage blob lease break --auth-mode login \
  --account-name sttfstatedevcbe0 --container-name tfstate --blob-name <component>.tfstate
```

### Migrating local state

Run this once per component that still has a local `terraform.tfstate`, in apply
order, after `make apply C=bootstrap`:

```bash
cp terraform/<component>/terraform.tfstate ~/tfstate-backup-<component>.json
terraform -chdir=terraform/<component> init -migrate-state   # answer yes
make plan C=<component>                                       # must show no changes
rm terraform/<component>/terraform.tfstate*
```

## Delivery

- **Pull requests** run `ci-pre-commit` and the shared credential-free validate
  (`terraform / Terraform`). There is no credentialled plan on a pull request: the
  only identity that can read everything here is the apply one, and branch code
  never gets it.
- **Merge to `main`** runs `cd-terraform`, which plans management, governance,
  connectivity and landingzones as `uai-azure-landingzone-apply-dev` in the
  main-only `apply` GitHub environment. A plan with changes opens a
  `terraform-pending` issue per component.
- **To apply:** Actions → cd-terraform → Run workflow. It applies each
  component's printed plan in order, and stops at the first failure.
- **Nightly**, `schedule-drift` plans each component and records the result in
  the platform's `OpsEvents_CL` table. It never applies.
- **`bootstrap` is always by hand.** It creates the apply identity and its grants
  (`main.pipeline.tf`), so no pipeline run can change what the pipeline may do.
  github-repos creates the `apply` environment and its variables
  (`pipeline_environments`).
- **Break-glass:** `make apply C=<component>` still works with your own login.
- **A stuck state lock:** run `manual-terraform-unlock` from the Actions tab with
  the lock ID from the "Error acquiring the state lock" message.
- `ci-codeql` scans the workflows with CodeQL, and `cd-tag` tags a semver release
  on every merge to `main`.
- **The firewall:** switching it on locally shows as drift on connectivity, and the
  next `cd-terraform` run switches it off again.

## Prerequisites

Once per machine, set up the tools with
[jay-withers/toolchain](https://github.com/jay-withers/toolchain)
(`bash src/setup.sh`), which installs [mise](https://mise.jdx.dev). Then, in
this repo:

```bash
mise trust && make install   # make install runs `mise install` first
```

`mise.toml` pins every tool this repo's hooks, build and CI use; CI installs
the same versions (jay-withers/workflows v1.26.1+). Add a tool there rather
than installing it by hand.

- Terraform, TFLint, terraform-docs, Checkov — versions per `mise.toml`
- Azure CLI, logged in, with Owner or Contributor + User Access Administrator
- The target subscription exported for the provider:

```bash
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
```

`azurerm` 4.x requires this explicitly — it does not infer the subscription from
your `az` context.

## Commands

```bash
make                                 # help, and the component list
make install                         # pre-commit hooks (once after cloning)
make lint                            # all linters
make fmt                             # terraform fmt across terraform/

make init     C=connectivity         # every terraform target but test needs C=
make validate C=connectivity
make plan     C=connectivity
make apply    C=connectivity         # break-glass; cd-terraform applies (bootstrap excepted)
make destroy  C=connectivity
make test                            # terraform test, mocked providers, every component (C= for one; no tests written yet)
make validate-all                    # validate every component
make cost                            # what is currently billing hourly
make remediate POLICY=diag-alllogs-dev  # sweep existing resources against a DeployIfNotExists policy
```

`make remediate` (`scripts/remediate-policy.sh`) forces a compliance scan and
creates fresh remediation tasks for one policy assignment, one per non-compliant
constituent of an initiative. Terraform's remediation resource only sweeps what
the policy engine had flagged at the moment of the first apply, which is usually
nothing; this is the top-up.

Extra flags go through `TFARGS`:

```bash
make apply C=connectivity TFARGS='-var firewall_enabled=true -var firewall_sku_tier=Standard'
```

## Structure

```text
terraform/
  .tflint.hcl            # shared by every component
  bootstrap/             # remote state storage accounts (local state)
  governance/            # subscription policy, activity logs, budget
  management/            # log analytics
  connectivity/          # hub vnet, private dns, firewall
  landingzones/          # rg + federated identity + hub grants per landing zone
scripts/
  check-tf-file-layout.sh
  tflint-per-component.sh
  checkov-per-component.sh
  remediate-policy.sh    # make remediate
.github/workflows/       # ci-pre-commit, ci-terraform, ci-codeql, cd-terraform, cd-tag,
                         # schedule-drift, manual-terraform-unlock
.pre-commit-config.yaml
mise.toml
commitlint.config.js
renovate.json
Makefile
```

Each component directory is a root module — `.tf` files sit directly in it, with a
committed `terraform.tfvars` holding non-sensitive values that Terraform loads
automatically, and a `README.md` whose `BEGIN_TF_DOCS`/`END_TF_DOCS` block is
generated by terraform-docs (don't hand-edit inside the markers).

`make` validates `C=` against the component list, so a typo can't be planned or
applied by mistake.

## Not built yet

- **Scheduled shutdown.** An Automation Account runbook to stop billable resources
  overnight. The `firewall_enabled` toggle covers most of the value already, and
  anything scheduled has to not fight Terraform's view of state.
