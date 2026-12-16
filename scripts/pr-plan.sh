#!/usr/bin/env bash
set -euo pipefail
umask 077

export TF_IN_AUTOMATION=1 TF_INPUT=0 TF_CLI_ARGS_init="-lockfile=readonly"
vars=$(mktemp --suffix=.tfvars.json "$RUNNER_TEMP/plan.XXXXXXXX")
trap 'rm -f "$vars"' EXIT

plan_environment() {
  local env=$1
  local input="TFVARS_${env^^}"
  # Reject missing inputs and absent state instead of planning a new environment.
  jq -se 'select(length == 1) | .[0] | select(type == "object")' <<< "${!input}" > "$vars" || return 1
  aws s3api head-object --bucket "$TF_STATE_BUCKET" --key "$env/terraform.tfstate" >/dev/null || return 1
  bash terraform/init-backend.sh "$env" "$TF_STATE_BUCKET" "$AWS_REGION" >/dev/null || return 1

  # Compare with stored state only. A read-only PR role cannot write S3 lock files.
  terraform -chdir="terraform/environments/$env" plan -json -refresh=false -lock=false \
    -var-file="$vars" -var="environment=$env" |
    jq -enr '
      [inputs | select(.type == "change_summary" and .changes.operation == "plan") | .changes]
      | select(length == 1) | .[0] | [.add, .change, .remove]
      | select(all(.[]; type == "number" and . >= 0 and floor == .)) | join(":")'
}

status=0
for environment in dev staging prod; do
  if counts=$(plan_environment "$environment" 2>/dev/null); then
    echo "$environment=$counts" >> "$GITHUB_OUTPUT"
  else
    echo "::error::Terraform plan failed for $environment"
    status=1
  fi
done
exit "$status"
