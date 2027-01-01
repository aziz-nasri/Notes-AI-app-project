output "edge" {
  description = "Values needed to reach and test the app, null without the full stack"
  value       = one(module.edge[*])
}

output "artifacts_bucket" {
  description = "Artifact bucket, null without the full stack"
  value       = one(module.data[*].artifacts_bucket)
}