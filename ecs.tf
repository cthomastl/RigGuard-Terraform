data "aws_vpc" "selected" {
  filter {
    name   = "tag:Name"
    values = ["my-vpc-01"]
  }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.selected.id]
  }
  filter {
    name   = "tag:Name"
    values = ["public-subnet-*"] 
  }
}


# --- SECURITY GROUP ---
resource "aws_security_group" "rig_guard_sg" {
  name   = "${local.env_name}-ecs-sg"
  vpc_id = data.aws_vpc.selected.id

  # 1. Allow the WORLD to hit the ALB on the API port (80)
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # 2. Allow the WORLD to hit the ALB on the Prediction port (8000)
  # This fixes the "Request timed out" error for the prediction service
  ingress {
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # 3. Allow the ALB to talk to the containers on their internal ports
  # Since the ALB and Tasks share this SG, 'self = true' covers 3001 and 8000
  ingress {
    from_port = 3001
    to_port   = 3001
    protocol  = "tcp"
    self      = true 
  }

  ingress {
    from_port = 8000
    to_port   = 8000
    protocol  = "tcp"
    self      = true
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_ecs_cluster" "rig_guard_cluster" {
  name = "${local.env_name}-cluster"
}

# --- ECS SERVICE (Fixed Network Config) ---
resource "aws_ecs_service" "rig_guard_service" {
  name            = "${local.env_name}-service"
  cluster         = aws_ecs_cluster.rig_guard_cluster.id
  task_definition = aws_ecs_task_definition.rig-guard.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  # 1. This registers the Node.js API
  load_balancer {
    target_group_arn = aws_lb_target_group.api_tg.arn
    container_name   = "rig-guard-api" 
    container_port   = 3001
  }

  # 2. THIS IS WHAT YOU ARE LIKELY MISSING:
  load_balancer {
    target_group_arn = aws_lb_target_group.prediction_tg.arn
    container_name   = "rig-guard-prediction" 
    container_port   = 8000
  }

  network_configuration {
    subnets          = data.aws_subnets.public.ids 
    security_groups  = [aws_security_group.rig_guard_sg.id]
    assign_public_ip = true
  }

  force_new_deployment = true 
}
resource "aws_ecs_task_definition" "rig-guard" {
  family                   = "${local.env_name}-task"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 512
  memory                   = 1024

 execution_role_arn  = aws_iam_role.ecs_task_execution_role.arn

  container_definitions = jsonencode([
    {
      name      = "rig-guard-api"
      image     = "985109047533.dkr.ecr.us-east-2.amazonaws.com/rig-guard-api:latest"
      essential = true
      portMappings = [
        {
          containerPort = 3001  # Updated to match your API
          hostPort      = 3001
        }
      ]
      secrets = [
  {
    # MUST be DB_PASSWORD to match your Sequelize config
    name      = "DB_PASSWORD" 
    valueFrom = aws_ssm_parameter.db_password.arn
  }
]

environment = [
  { name = "DB_NAME", value = "rigguard_test_db" }, # Ensure this matches HeidiSQL exactly
  { name = "DB_HOST", value = aws_db_instance.default.address },
  # ... other variables
]
      healthCheck = {
       command     = ["CMD-SHELL", "nc -z localhost 3001 || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60 
      }
      logConfiguration = {
  logDriver = "awslogs"
  options = {
    "awslogs-group"         = "/ecs/${local.env_name}"
    "awslogs-region"        = "us-east-2"
    "awslogs-stream-prefix" = "ecs"
  }
}
    },
    {
      name      = "rig-guard-prediction"
      image     = "985109047533.dkr.ecr.us-east-2.amazonaws.com/rig-guard-prediction:latest"
      essential = true
      portMappings = [
        {
          containerPort = 8000  # Updated to match your Prediction service
          hostPort      = 8000
        }
      ]
      healthCheck = {
        command     = ["CMD-SHELL", "nc -z localhost 8000 || exit 1"]
        interval    = 30
        timeout     = 10
        retries     = 5
        startPeriod = 90
      }
      logConfiguration = {
  logDriver = "awslogs"
  options = {
    "awslogs-group"         = "/ecs/${local.env_name}"
    "awslogs-region"        = "us-east-2"
    "awslogs-stream-prefix" = "ecs"
  }
}
    }
  ])
}
# 1. Create the IAM Role
resource "aws_iam_role" "ecs_task_execution_role" {
  name = "${local.env_name}-task-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
}

# 2. Attach the Managed Policy that allows pulling from ECR and logging to CloudWatch
resource "aws_iam_role_policy_attachment" "ecs_execution_role_policy" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}
resource "aws_cloudwatch_log_group" "ecs_log_group" {
  name              = "/ecs/${local.env_name}"
  retention_in_days = 7
}
# 3. Add permission to read the SSM Parameter
resource "aws_iam_role_policy" "ecs_ssm_policy" {
  name = "${local.env_name}-ssm-policy"
  role = aws_iam_role.ecs_task_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameters"]
        Resource = [aws_ssm_parameter.db_password.arn]
      }
    ]
  })
  
}