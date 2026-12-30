# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo does

Terraform for a single-subscription Azure landing zone, run as a home lab on a
personal subscription with a **£10/month budget**. A monorepo with one component
per landing zone concern, each its own root module with its own state, applied
independently.

## Layout

`terraform/<component>/` is a root module — `.tf` files directly in the directory,
with a committed `terraform.tfvars` that Terraform loads automatically. Components:
`bootstrap`, `governance`, `management`, `connectivity`, `landingzones`, and `workloads/<name>`
for spokes. Shared local modules live in `terraform/modules/`, which is *not* a
component — the Makefile validates `C=` against the `COMPONENTS` list so it can't be
planned or applied.

`terraform/` is the top-level directory rather than `components/` so the path matches
every other repo of Jay's and the template's own tooling globs (`terraform/**` in
paths-filter, `terraform/.tflint.hcl`, `TF_DIR`).

Apply order is `bootstrap → management → governance → connectivity → landingzones →
workloads/*`, and nothing enforces it. `bootstrap` is first because every other
component's backend points at the storage account it creates. `management` is next
because it has no other dependencies and
`governance` reads its Log Analytics workspace. `governance` precedes `connectivity`
so policy guardrails exist before the infrastructure that must comply.
`landingzones` reads `connectivity`'s hub, and spokes deploy into the resource groups
`landingzones` vends.

**Every component must tag its resource groups with `environment`.** `governance`
assigns the built-in *Require a tag on resource groups* policy, whose effect is
**Deny** — drop that tag from any component's `local.tags` and resource group
creation fails across the entire subscription. This is load-bearing, not cosmetic.

**Spokes currently live in their own repositories** — `terraform-root-aks` stays put,
by decision, to keep the RBAC boundary its vended identity provides. Do not propose
moving it in; `terraform/workloads/` is empty and its README is the spoke contract.
The vended identity is federated to a GitHub repo rather than a location, so this
choice is reversible without any RBAC change.

## A landing zone is a resource group

Single subscription, so `landingzones` makes the resource group the boundary rather
than a subscription, and vends a user-assigned identity federated to the workload's
GitHub repo alongside it. Consequences to preserve:

- **The workload does not create its own resource group** — it looks the vended one
  up. The vended identity has no rights to create resource groups.
- **Cross-boundary grants must stay targeted.** RG Contributor stops at the landing
  zone, so hub access is granted per resource: a custom five-action role for VNet
  peering (not `Network Contributor`, which would also allow editing hub subnets and
  NSGs), and `Private DNS Zone Contributor` per zone. Never "fix" an
  AuthorizationFailed by widening to subscription scope — that discards the boundary.
- **`Role Based Access Control Administrator` is opt-in** per landing zone and scoped
  to its own RG. AKS needs it because it creates role assignments; `Contributor`
  cannot. Chosen over `User Access Administrator` because it cannot assign Owner or
  UAA, so the boundary can't be escaped.
- Set `principal_type = "ServicePrincipal"` on every role assignment — without it
  azurerm does an Entra lookup that fails intermittently on a fresh identity. The
  one exception is `bootstrap`'s `state_stores.*.blob_contributors`, which include people,
  so `principal_type` comes from the input there — but it is still always set.

**One deliberate exception: this repo's own apply identity** (`bootstrap`'s
`main.pipeline.tf`, `uai-azure-landingzone-apply-dev`). It holds Contributor + User
Access Administrator on the subscription, federated only to this repo's `main`-only
`apply` environment, for cd-terraform over every component except `bootstrap`. It
lives in `bootstrap` because that component is never applied from CI, so no pipeline
apply can remove or re-scope the identity it runs as. Don't copy it for anything else.

**github-repos' apply identity is not this repo's.** `governance` used to create it.
github-repos' own `make bootstrap` now owns it (same rights, same reasoning), so the
container platform and apps can be rebuilt without this landing zone.
`governance/main.github-repos.tf` holds only the `removed` blocks that forgot it
without destroying it.

## The cost constraint is a design constraint

The budget is £10/month for everything (`governance`'s `monthly_budget`), and it only
sends alerts: no credit or spending limit stops the spend. Treat any hourly-billed
resource as a decision, not a default:

- **Azure Firewall** (~$0.40/hr Basic, ~$1.25/hr Standard) uses the
  whole month's budget in under two days. It is `count`-toggled off by default in `connectivity` and
  turned on per session with `-var`, never left set in tfvars.
- **Only billable resources toggle.** The firewall subnets, the policy and the route
  table are unconditional; the firewall, its public IPs and the default route are
  `count`-gated. Do not "tidy" the subnets under `firewall_enabled` — they are free,
  and gating them mutates the VNet on every toggle for no saving.
- **Do not add a bastion to `connectivity`.** The free Developer SKU cannot reach
  peered VNets so it cannot serve spokes from the hub, and a hub Basic bastion is
  ~$0.19/hr — about $140/month, many times the budget. Spokes deploy their own free
  Developer bastion instead; `terraform-root-aks` already does.
- The **firewall policy is not toggled**, deliberately. Policies are free when
  attached to a single firewall, so rules persist across the firewall being
  destroyed. Do not fold the policy into the toggle.
- **Never remove `daily_quota_gb`** from the Log Analytics workspace. Uncapped
  per-GB ingestion is the most likely source of a surprise bill.
- When adding anything billed hourly, add a toggle and a cost comment at the same
  time, and update the table in the README and the `make cost` target.

Prefer `az aks command invoke` over provisioning any jump box or Bastion to reach a
private cluster — it is free.

## Components find each other by name, never by state

A consumer builds the *producer's* names in its own `locals.naming.tf`, with the
same formula and the producer's suffix, and then uses a data source. Each
root's copy names the component whose copy must change with it. `terraform/governance/data.tf` is the worked example.

Do not introduce `terraform_remote_state`. The naming lookup is unchanged by local
vs remote state, by hand-apply vs per-component pipelines, and by whole-repo vs
single-directory checkout; remote state breaks at each of those transitions.

The `workload` variable is the contract — it plus `environment` determines every
name a component produces. Changing it is a breaking change to every consumer, so
consumers declare the producer's workload explicitly (`management_workload` in
`governance`).

## State

Remote, in the `azurerm` backend, except `bootstrap`. Each component's
`backend.tf` holds literal values (`rg-tfstate-dev` / `sttfstatedevcbe0` /
`tfstate` / `<component>.tfstate`, `use_azuread_auth = true`), because backend
blocks cannot take variables. A new component copies one and changes `key`.

`bootstrap` creates two state accounts: `platform` (this repo's components) and
`landingzones` (workload state, in a separate account so no grant on it can reach
platform state). `landingzones` vends one container per landing zone there and grants
the vended identity Storage Blob Data Contributor **scoped to that container**. Never
widen that grant to the account: it would let one workload read and lock another's
state. Workload backends omit `resource_group_name`, because with Entra auth the
backend never touches ARM.

`bootstrap` keeps its **own state local**, by
decision: self-hosting would let a bootstrap destroy delete its own state. Do not
add a `backend.tf` to it. Its names are deterministic — the state accounts' unique
part is the first four characters of the subscription ID
(`bootstrap/locals.naming.tf`, as the old naming module's `unique-seed` did) — so
lost state means `terraform import`, and `landingzones` reproduces the account
name with the same seed. Keep the seed: a
random suffix would make the backend literals unrecoverable and break that lookup.

The account is Entra-only (`shared_access_key_enabled = false`). Consequences:

- Access to state is Storage Blob Data Contributor via bootstrap's
  `state_stores.<store>.blob_contributors`. Subscription Owner is not enough. Never "fix" a backend
  403 by re-enabling shared keys — add the principal instead.
- `bootstrap`'s provider sets `storage_use_azuread = true`. After creating an
  account azurerm polls its blob endpoint, with a key by default, and the apply
  fails with `KeyBasedAuthenticationNotPermitted`.
- `azurerm_storage_container` uses `storage_account_id`, not
  `storage_account_name`, so it is created through ARM rather than the data plane,
  which a key-less account would refuse.
- The `CanNotDelete` locks and `prevent_destroy` (accounts and every container,
  including the vended ones) are deliberate. Do not remove them to make a destroy
  work. Removing a landing zone fails at plan until its container's
  `prevent_destroy` is lifted, and the workload has to be destroyed first.

`make validate-all` and the shared CI `validate` init with `-backend=false`, so they
need no credentials.

## Module choices

AVM modules for VNet, NSG, private DNS zone, resource group, as git sources
pinned by commit SHA; names written out in each root's `locals.naming.tf` (the archived
`Azure/naming` module's 0.4.4 formula, so no registry module builds them). Native `azurerm` resources for the firewall, its
policy and public IPs — the `count` toggles and the policy/firewall lifecycle split
read more plainly on bare resources. Keep that split.

The private DNS zone module takes `parent_id` (the resource group's *resource ID*),
not `resource_group_name`, each `virtual_network_links` entry needs an explicit
`name`, and from 0.6 it needs `location` while telemetry is on.

**Every AVM module sets `enable_telemetry = false`.** Since the 2026-11 releases the
telemetry is an ARM deployment that records each apply's time, so with it on every
plan shows a change and the nightly drift check never comes back clean.

**Pin modules by commit SHA** with the tag as a comment:
`source = "git::https://github.com/Azure/<repo>.git?ref=<sha>" # v0.6.0`.
Renovate's regex manager moves both together, one PR per module, never
auto-merged; without the comment it can't. They are all 0.x, where a minor may
break (privatednszone 0.6.0 once failed every connectivity plan). Each AVM
module still pulls `Azure/avm-utl-interfaces` from the registry itself.

## Commands

Applies normally go through cd-terraform (see CI below); these are for
`bootstrap`, local plans and break-glass. Every terraform target needs a
component:

```bash
make plan C=connectivity
make apply C=connectivity TFARGS='-var firewall_enabled=true'
make validate-all
make cost
```

Requires `ARM_SUBSCRIPTION_ID` exported — azurerm 4.x does not infer it from the
`az` CLI context.

## Relationship to template-terraform-root

This repo is aligned to
[`jay-withers/template-terraform-root`](https://github.com/jay-withers/template-terraform-root)
— same `mise.toml` tools, pre-commit hook set, scripts, Renovate preset, workflow
naming (`ci-` for PR checks, `cd-` for post-merge) and file-layout enforcement.

**The one structural divergence: the template's axis is per-environment, this repo's
is per-component.** The template is one module in `terraform/` planned via
`terraform/examples/basic/`, linted once per `terraform/environments/*.tfvars`. Here
there are four root configs under `terraform/`, one environment (single
subscription), each with its own committed `terraform.tfvars`. So:

- `scripts/tflint-per-env.sh` → `scripts/tflint-per-component.sh`
- `scripts/checkov-per-env.sh` → `scripts/checkov-per-component.sh`
- `ci-terraform`'s matrix is over components, not `[dev, stg, prd]`
- there is no `examples/` — components are root configs and plan directly
- provider lock files **are** committed (the template excludes them because it is a
  reusable module; these are root configs)

Keep the rest in step with the template. Ecosystem-wide Renovate policy belongs in
`renovate`, not here — `renovate.json` holds only `autoApprove` and the
regex manager for `.tflint.hcl` (Terraform is in `mise.toml`, bumped by the
shared preset's mise manager).

`scripts/check-tf-file-layout.sh` is a verbatim copy; if it changes upstream,
re-copy rather than hand-editing. One fix was needed in the per-component scripts:
the template uses `declare -A`, which is bash 4+ and fails on macOS's bash 3.2, so
dedup is done with `sort -u` instead.

## File layout is enforced

`locals`/`variable`/`output` blocks must live in a matching
`locals.tf`/`variables.tf`/`outputs.tf` or a topic-scoped variant
(`outputs.network.tf`), checked by `scripts/check-tf-file-layout.sh`. TFLint's
`terraform_standard_module_structure` is deliberately left disabled in
`terraform/.tflint.hcl` in favour of that script, which also covers locals and
topic-scoped names. Put new blocks in the right file from the start.

## Checkov skips

Every skip carries a justification. Never skip `CKV_TF_1`: modules are pinned by commit SHA. One pattern recurs:

- `CKV_AZURE_220` (firewall IDPS) — Premium-only, and Premium is ~$1,280/month
  against a £10 budget. The tier is the constraint, not the setting.

Checkov does not pass `--download-external-modules` (matching the template), so
resources created inside the AVM modules are not scanned — only what the components
declare directly.

## Commit messages

Conventional Commits, enforced by commitlint at commit-msg time. Examples:
`feat: add firewall toggle`, `fix: correct subnet prefix`, `chore: bump azurerm`.

## Pre-commit config

`.pre-commit-config.yaml` at the repo root. The `no-commit-to-branch` hook blocks
direct commits to `main`. TFLint and Checkov run via the local per-component scripts
rather than `pre-commit-terraform`'s own hooks, so a new component is picked up
automatically with no config change.

## CI

- **ci-pre-commit**: all linters on PRs to `main`, via the reusable workflow in
  `workflows`. Because it is a reusable-workflow call, the status check
  context is `pre-commit / Pre-commit`, not the bare job id — this matters for the
  required status checks configured in branch protection.
- **ci-terraform**: the shared credential-free validate, matrixed over every
  component through its `directories` input, reporting `terraform / Terraform`.
  No credentialled plan on pull requests, deliberately (as in github-repos): the
  only identity that reads everything is the apply identity, which trusts the
  main-only `apply` environment alone. The old local `plan` job never ran (no
  identity existed) and was removed with its `terraform-plan` gate.
- **cd-terraform**: on merge, plans management → governance → connectivity →
  landingzones through `workflows`' `terraform-deploy.yml`, one chained job per
  component, as `uai-azure-landingzone-apply-dev` in the `apply` environment. A
  plan with changes opens a `terraform-pending` issue per component; a manual run
  (Actions → Run workflow) applies them in order and stops at the first failure.
  Never dispatch it yourself; the user applies. `bootstrap` is never in it.
- **schedule-drift**: nightly `drift: true` plan of the same four components,
  recording `OpsEvents_CL` rows.
- **cd-tag**: semver tag on merge to `main`.

Note a real limitation of plans in CD: components resolve each other with data
sources, so a plan fails until the dependency has been applied at least once:
`governance` needs `management`, and `landingzones` needs `connectivity`. A new
component's first apply is therefore by hand, or comes from a manual run that
applies its dependency first.

## Decisions not to re-litigate

Changes considered and declined, one line each: what, why not, and what
would change the answer. Reviews read this first, so they don't propose
them again.

- None yet.
