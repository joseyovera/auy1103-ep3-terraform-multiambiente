locals {
  # Umbral de CPU: los ambientes criticos avisan antes
  umbral_cpu = local.es_critico ? 70 : 85

  # Un elemento por backend, con nombre fijo: backend-01, backend-02, ...
  backends_monitoreados = {
    for i, id in module.backends.instance_ids : format("backend-%02d", i + 1) => id
  }
}

# Tema SNS donde llegan las alertas
resource "aws_sns_topic" "alertas" {
  name = format("%s-alertas", local.prefijo)
}

# Una alarma de CPU por cada backend
resource "aws_cloudwatch_metric_alarm" "cpu_backend" {
  for_each = local.backends_monitoreados

  alarm_name          = format("%s-%s-cpu-alta", local.prefijo, each.key)
  alarm_description   = format("CPU sobre %d%% en %s (%s)", local.umbral_cpu, each.key, upper(var.environment))
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = local.umbral_cpu
  alarm_actions       = [aws_sns_topic.alertas.arn]

  dimensions = {
    InstanceId = each.value
  }
}
