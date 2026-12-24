variable "region" {
  type    = string
  default = "eu-west-1"
}

variable "project" {
  type    = string
  default = "notes-ai"
}

variable "github_subject_prefix" {
  type        = string
  description = "Exact OIDC subject prefix: repo:OWNER/REPO or repo:OWNER@ID/REPO@ID"

  validation {
    condition     = startswith(var.github_subject_prefix, "repo:") && !strcontains(var.github_subject_prefix, "*")
    error_message = "Must start with repo: and contain no wildcard."
  }
}

variable "state_bucket_name" {
  type        = string
  description = "Existing state bucket, created by scripts/create-state-bucket.sh"
}