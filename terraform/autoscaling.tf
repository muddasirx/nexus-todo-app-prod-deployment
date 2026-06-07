##############################################################################
# autoscaling.tf — ECS Application Auto Scaling
#
# Policy:  desired=1, min=1, max=3
# Trigger: CPU >= 50%  → add 2 tasks  (1 → 3)
# Cooldown: scale-out 60s, scale-in 300s
##############################################################################

# ── Scalable Target ───────────────────────────────────────────────────────────
resource "aws_appautoscaling_target" "ecs" {
  service_namespace  = "ecs"
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.app.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  min_capacity       = var.ecs_min_count   # 1
  max_capacity       = var.ecs_max_count   # 3
}

# ── Scale-Out Policy (CPU >= 50% → add 2 tasks) ───────────────────────────────
resource "aws_appautoscaling_policy" "scale_out" {
  name               = "${var.project_name}-scale-out"
  policy_type        = "StepScaling"
  resource_id        = aws_appautoscaling_target.ecs.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs.service_namespace

  step_scaling_policy_configuration {
    adjustment_type          = "ChangeInCapacity"  # add/remove N tasks
    cooldown                 = 60                   # seconds before next scale-out
    metric_aggregation_type  = "Average"

    # When CPU is 0–50% above the threshold (i.e. 50–100%), add 2 tasks
    step_adjustment {
      metric_interval_lower_bound = 0
      scaling_adjustment          = 2
    }
  }
}

# ── Scale-In Policy (CPU <= 25% → remove 1 task) ─────────────────────────────
resource "aws_appautoscaling_policy" "scale_in" {
  name               = "${var.project_name}-scale-in"
  policy_type        = "StepScaling"
  resource_id        = aws_appautoscaling_target.ecs.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs.service_namespace

  step_scaling_policy_configuration {
    adjustment_type          = "ChangeInCapacity"
    cooldown                 = 300   # wait 5 min before scaling in
    metric_aggregation_type  = "Average"

    step_adjustment {
      metric_interval_upper_bound = 0   # when metric is below threshold
      scaling_adjustment          = -1  # remove 1 task at a time
    }
  }
}

# ── CloudWatch Alarm: CPU High (triggers scale-out) ───────────────────────────
resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.project_name}-cpu-high"
  alarm_description   = "ECS CPU usage >= ${var.scale_out_cpu_threshold}% — scale out"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2         # must breach 2 consecutive periods
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 60        # seconds
  statistic           = "Average"
  threshold           = var.scale_out_cpu_threshold   # 50

  dimensions = {
    ClusterName = aws_ecs_cluster.main.name
    ServiceName = aws_ecs_service.app.name
  }

  alarm_actions = [aws_appautoscaling_policy.scale_out.arn]

  tags = { Name = "${var.project_name}-cpu-high-alarm" }
}

# ── CloudWatch Alarm: CPU Low (triggers scale-in) ─────────────────────────────
resource "aws_cloudwatch_metric_alarm" "cpu_low" {
  alarm_name          = "${var.project_name}-cpu-low"
  alarm_description   = "ECS CPU usage <= 25% — scale in"
  comparison_operator = "LessThanOrEqualToThreshold"
  evaluation_periods  = 5         # 5 consecutive periods before scaling in
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 25

  dimensions = {
    ClusterName = aws_ecs_cluster.main.name
    ServiceName = aws_ecs_service.app.name
  }

  alarm_actions = [aws_appautoscaling_policy.scale_in.arn]

  tags = { Name = "${var.project_name}-cpu-low-alarm" }
}
