##############################################################################
# alb.tf — Application Load Balancer, Target Group, Listener
##############################################################################

# ── Application Load Balancer ─────────────────────────────────────────────────
resource "aws_lb" "main" {
  name               = "${var.project_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id

  enable_deletion_protection = false   # set to true in production
  enable_http2               = true

  tags = { Name = "${var.project_name}-alb" }
}

# ── Target Group ──────────────────────────────────────────────────────────────
resource "aws_lb_target_group" "app" {
  name        = "${var.project_name}-tg"
  port        = var.app_port
  protocol    = "HTTP"
  target_type = "ip"          # required for Fargate awsvpc network mode
  vpc_id      = aws_vpc.main.id

  health_check {
    enabled             = true
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 10
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  deregistration_delay = 30   # faster rolling updates

  tags = { Name = "${var.project_name}-tg" }
}

# ── HTTP Listener (port 80) ───────────────────────────────────────────────────
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }

  # ── HTTPS Tip ───────────────────────────────────────────────────────────────
  # To add HTTPS, add a second listener on port 443 with an ACM certificate,
  # and change the HTTP listener's default_action to a redirect to HTTPS.
}
