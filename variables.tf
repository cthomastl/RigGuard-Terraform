locals {
  # This creates a prefix like "rig-guard-test" or "rig-guard-default"
  env_name = "rig-guard-${terraform.workspace}"
}
variable "environment" {
  description = "The deployment environment (prod, test, dev)"
  type        = string
  default     = "test"
}