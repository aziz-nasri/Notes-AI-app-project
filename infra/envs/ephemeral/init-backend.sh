#!/usr/bin/env bash
set -euo pipefail

export TF_VAR_state_bucket_name="state-notes-ai-$(aws sts get-caller-identity --query Account --output text)"

cd infra/envs/ephemeral
terraform fmt -recursive ../..
terraform init -backend-config="bucket=${TF_VAR_state_bucket_name}"