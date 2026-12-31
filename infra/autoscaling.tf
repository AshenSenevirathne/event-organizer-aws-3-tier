# ---------------------------------------------------------------------------
# Auto scaling keeps the average CPU use of each service close to cpu_target. When it's
# higher, AWS adds tasks. When a service has been quiet for a while, AWS removes them
# again. The number of tasks always stays between min_capacity and max_capacity.
#
# Each service needs two resources:
#   target -> what can be scaled, and the limits
#   policy -> when to scale
# Docs: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-autoscaling-targettracking.html
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Backend
# ---------------------------------------------------------------------------
resource "aws_appautoscaling_target" "backend" {
  service_namespace  = "ecs"
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.backend.name}"
  scalable_dimension = "ecs:service:DesiredCount" # what changes: the number of tasks
  min_capacity       = var.min_capacity
  max_capacity       = var.max_capacity
}

# AWS creates the CloudWatch alarms that this policy needs, and deletes them with it.
resource "aws_appautoscaling_policy" "backend_cpu" {
  name               = "${local.name}-backend-cpu"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.backend.service_namespace
  resource_id        = aws_appautoscaling_target.backend.resource_id
  scalable_dimension = aws_appautoscaling_target.backend.scalable_dimension

  target_tracking_scaling_policy_configuration {
    target_value = var.cpu_target # in percent
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization" # the average of all its tasks
    }
    scale_in_cooldown  = 60 # seconds to wait after removing tasks, before removing more
    scale_out_cooldown = 60 # seconds to wait after adding tasks, before adding more
  }
}

# ---------------------------------------------------------------------------
# Frontend: the same rules. Each service is scaled on its own, so a busy backend doesn't
# start extra frontend tasks.
# ---------------------------------------------------------------------------
resource "aws_appautoscaling_target" "frontend" {
  service_namespace  = "ecs"
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.frontend.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  min_capacity       = var.min_capacity
  max_capacity       = var.max_capacity
}

resource "aws_appautoscaling_policy" "frontend_cpu" {
  name               = "${local.name}-frontend-cpu"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.frontend.service_namespace
  resource_id        = aws_appautoscaling_target.frontend.resource_id
  scalable_dimension = aws_appautoscaling_target.frontend.scalable_dimension

  target_tracking_scaling_policy_configuration {
    target_value = var.cpu_target
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    scale_in_cooldown  = 60
    scale_out_cooldown = 60
  }
}
