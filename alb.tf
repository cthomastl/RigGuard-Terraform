resource "aws_lb" "rig_guard_alb" {
  name               = "${local.env_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.rig_guard_sg.id]
  subnets            = data.aws_subnets.public.ids
}

resource "aws_lb_target_group" "api_tg" {
  name        = "${local.env_name}-api-tg"
  port        = 3001
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.selected.id
  target_type = "ip"

  health_check {
    path = "/" # Make sure this matches a valid route in your API!
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.rig_guard_alb.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.api_tg.arn
  }
}
resource "aws_lb_target_group" "prediction_tg" {
  name        = "${local.env_name}-prediction-tg"
  port        = 8000
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.selected.id
  target_type = "ip"

  health_check {
    path = "/health" # Ensure your Python app has a /health endpoint
    port = "8000"
  }
}
resource "aws_lb_listener" "prediction_http" {
  load_balancer_arn = aws_lb.rig_guard_alb.arn
  port              = "8000"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.prediction_tg.arn
  }
}