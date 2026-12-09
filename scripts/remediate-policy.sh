#!/usr/bin/env bash
# Terraform's remediation resource only sweeps once, usually before the first
# compliance evaluation has finished, so this scans and remediates on demand.
# An initiative needs one task per non-compliant reference ID.
#
# Usage:
#   ./scripts/remediate-policy.sh diag-alllogs-dev
set -euo pipefail

policy_assignment_name=${1:?"usage: $0 <policy-assignment-name>"}
: "${ARM_SUBSCRIPTION_ID:?ARM_SUBSCRIPTION_ID must be exported}"

assignment_id="/subscriptions/${ARM_SUBSCRIPTION_ID}/providers/Microsoft.Authorization/policyAssignments/${policy_assignment_name}"

wait_for_remediation() {
  local name=$1
  while :; do
    local state
    state=$(az policy remediation show --name "$name" --subscription "$ARM_SUBSCRIPTION_ID" --query provisioningState --output tsv)
    case "$state" in
    Succeeded | Failed | Canceled) break ;;
    *) sleep 10 ;;
    esac
  done
  az policy remediation show --name "$name" --subscription "$ARM_SUBSCRIPTION_ID" \
    --query "{state:provisioningState, deployed:deploymentStatus}" --output jsonc
}

create_and_wait() {
  local ref=$1
  local suffix=$2
  local remediation_name
  remediation_name="${policy_assignment_name}${suffix}-$(date +%Y%m%d%H%M%S)"

  echo "==> Creating remediation task: $remediation_name"
  if [[ -n "$ref" ]]; then
    az policy remediation create \
      --name "$remediation_name" \
      --policy-assignment "$assignment_id" \
      --definition-reference-id "$ref" \
      --subscription "$ARM_SUBSCRIPTION_ID" \
      --output none
  else
    az policy remediation create \
      --name "$remediation_name" \
      --policy-assignment "$assignment_id" \
      --subscription "$ARM_SUBSCRIPTION_ID" \
      --output none
  fi
  wait_for_remediation "$remediation_name"
}

echo "==> Triggering a compliance scan (not waiting — see below)..."
az policy state trigger-scan --subscription "$ARM_SUBSCRIPTION_ID" --no-wait

# --no-wait: a killed blocking scan keeps running server-side, and the next
# blocking call waits on it. Re-run once the scan has landed if needed.

policy_definition_id=$(az policy assignment show --name "$policy_assignment_name" --subscription "$ARM_SUBSCRIPTION_ID" --query policyDefinitionId --output tsv)

if [[ "$policy_definition_id" == *"/policySetDefinitions/"* ]]; then
  echo "==> Assignment targets a policy set definition — finding non-compliant reference IDs..."

  # Not mapfile: macOS ships bash 3.2.
  refs=()
  while IFS= read -r ref; do
    [[ -n "$ref" ]] && refs+=("$ref")
  done < <(az policy state list --subscription "$ARM_SUBSCRIPTION_ID" \
    --filter "PolicyAssignmentId eq '${assignment_id}' and ComplianceState eq 'NonCompliant'" \
    --query "[].policyDefinitionReferenceId" --output tsv | sort -u)

  if [[ ${#refs[@]} -eq 0 ]]; then
    echo "No non-compliant resources found. Nothing to remediate."
    exit 0
  fi

  echo "Non-compliant reference IDs: ${refs[*]}"
  for ref in "${refs[@]}"; do
    create_and_wait "$ref" "-${ref}"
  done
else
  create_and_wait "" ""
fi
