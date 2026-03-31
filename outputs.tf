
output "detected_vpc_id" {
  description = "The ID of the VPC found by the data source"
  value       = data.aws_vpc.selected.id
}

output "detected_public_subnets" {
  description = "The IDs of the subnets found by the data source"
  value       = data.aws_subnets.public.ids
}
# --- OUTPUTS ---

output "db_instance_endpoint" {
  description = "The connection endpoint for the RigGuard MySQL database"
  value       = aws_db_instance.default.endpoint
}

output "db_instance_username" {
  description = "The master username for the database"
  value       = aws_db_instance.default.username
}

output "ecs_api_public_ip" {
  description = "Note: To get the public IP of a Fargate task, you must use the AWS CLI or Console, as it is assigned at runtime."
  value       = "Check the ECS Console under 'Tasks' for the running IP."
}
output "db_instance_address" {
  description = "The hostname of the RDS instance"
  value       = aws_db_instance.default.address
}
output "api_url" {
  value = "http://${aws_lb.rig_guard_alb.dns_name}"
}