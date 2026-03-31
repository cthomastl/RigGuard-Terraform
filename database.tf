resource "aws_db_instance" "default" {
  allocated_storage      = 10
  db_name                = "rigguard_test_db" # Pro-tip: Avoid hyphens in MySQL DB names
  engine                 = "mysql"
  engine_version         = "8.0"
  instance_class         = "db.t3.micro"
  username               = "admin_user" 
  password               = "1fixalot!!" # Change this!
  parameter_group_name   = "default.mysql8.0"
  skip_final_snapshot    = true

  # ADD THESE THREE LINES:
  db_subnet_group_name   = aws_db_subnet_group.rig_guard_db_group.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  publicly_accessible    = true 
}
resource "aws_db_subnet_group" "rig_guard_db_group" {
  name       = "${local.env_name}-db-subnet-group"
  subnet_ids = data.aws_subnets.public.ids # This puts it in the subnets from your screenshot

  tags = {
    Name = "RigGuard DB Subnet Group"
  }
}
resource "aws_security_group" "db_sg" {
  name   = "${local.env_name}-db-subnet-group"
  vpc_id = data.aws_vpc.selected.id

  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    # ONLY allow the API security group to connect
    security_groups = [aws_security_group.rig_guard_sg.id]
  }
}