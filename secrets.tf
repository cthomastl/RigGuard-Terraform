resource "aws_ssm_parameter" "db_password" {
  name        = "/rig-guard/${terraform.workspace}/db_password"
  description = "Database password for ${terraform.workspace} environment"
  type        = "SecureString"
  value       = "1fixalot!!" # You can also use a variable here

  tags = {
    Environment = terraform.workspace
  }
}