# Notes AI: ADRs 001–003

Aziz · 22 December 2026 · Status of all three: Proposed

## ADR-001: Terraform state backend

### Context

Local runs and CI both change infrastructure, so state must be shared, locked and recoverable. State can contain sensitive values. The budget is small and there is one AWS account.

### Decision

- Store state in an S3 bucket in eu-west-1, using native locking (`use_lockfile = true`, Terraform 1.11 or later).
- Use separate state keys for `bootstrap`, `dev` and `ephemeral`.
- Enable versioning, encryption, Block Public Access and a TLS-only bucket policy.
- Create the bucket with `scripts/create-state-bucket.sh`, which is safe to re-run. `bootstrap` only reads it, and stores its own state there from the first run.
- Let RDS manage its master password in Secrets Manager, so the password stays out of state.

### Alternatives

- **S3 with a DynamoDB lock table:** rejected, because it adds a resource and Terraform has deprecated this locking method.
- **HCP Terraform:** rejected, because the project should show the AWS setup itself.
- **Local state:** rejected, because CI can’t share it and it is easy to lose.
- **Bucket managed by Terraform in `bootstrap`:** rejected, because the first run would need local state and a later migration.

### Consequences

One bucket covers storage and locking. Environments share it, so IAM must limit each role to its own keys. Terraform doesn’t manage the bucket, so `plan` and Checkov won’t catch changes to its settings. Re-run the script to restore them.

### Verification

Start two applies on the same key. The second must fail to get the lock.

## ADR-002: GitHub Actions OIDC scope

### Context

CI needs AWS access without long-lived keys. A pull request runs code that hasn’t been reviewed, so it must not be able to change infrastructure.

### Decision

| Role | Who can assume it | Permissions |
| --- | --- | --- |
| `plan` | Pull request and `main` branch jobs from this repo | Read only, plus create and delete lock files |
| `apply-ephemeral` | Jobs in the GitHub environment `ephemeral` | Manage project resources, limited by a permissions boundary |

- Match both the audience (`sts.amazonaws.com`) and the exact subject claim with `StringEquals`. No wildcards.
- Allow the `ephemeral` environment to deploy only from `main`.
- The scheduled drift job uses the `plan` role.
- Before writing the trust policy, check the real subject format for this repo. Newer repositories may include numeric owner and repository IDs.

### Alternatives

- **IAM user access keys in GitHub secrets:** rejected, because they don’t expire.
- **One role for plan and apply:** rejected, because any pull request job would get write access.

### Consequences

The `plan` role can read state, so only trusted people should be able to push branches. All environments share one account, so this separation is weaker than separate accounts.

### Verification

A pull request job trying to assume `apply-ephemeral` must be denied.

## ADR-003: VPC endpoints instead of NAT

### Context

The app must reach Bedrock and a few other AWS services. The requirement is no internet egress from app subnets.

### Decision

Use no NAT gateway. Use interface endpoints in two Availability Zones for `bedrock-runtime`, `secretsmanager`, `logs`, `ssm` and `ssmmessages`, plus a free S3 gateway endpoint. Restrict endpoint policies where the service supports it. Bake dependencies into the machine image.

### Estimated monthly cost

Based on 730 hours, without data processing charges. Prices are unverified estimates, to be checked against the AWS pricing page.

| Option | Calculation | Cost |
| --- | --- | --- |
| 5 interface endpoints, 2 AZs | 5 × 2 × $0.011 × 730 | $80 |
| 1 NAT gateway and its public IPv4 | ($0.048 + $0.005) × 730 | $39 |
| 2 NAT gateways and their public IPv4s | 2 × ($0.048 + $0.005) × 730 | $77 |

### Alternatives

- **NAT gateway:** cheaper with one gateway, but it opens a path to the internet for anything on the instance.
- **Endpoints in one AZ:** about $40, but losing that zone cuts off the app.
- **NAT instance:** rejected, because it needs patching and still allows egress.

### Consequences

This is chosen for security, not savings. No package can be downloaded at boot, and each new AWS service may need another endpoint. The `ephemeral` environment is destroyed after use to limit cost.

### Verification

From an app instance, a request to a public website must fail and a Bedrock call must succeed.
