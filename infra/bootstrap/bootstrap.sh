#!/usr/bin/env bash
set -euo pipefail

export TF_VAR_state_bucket_name="state-notes-ai-$(aws sts get-caller-identity --query Account --output text)"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

"$SCRIPT_DIR/create-state-bucket.sh" "$TF_VAR_state_bucket_name"

cd infra/bootstrap
terraform init -backend-config="bucket=${TF_VAR_state_bucket_name}"
terraform validate
terraform plan -out=tfplan
terraform apply tfplan