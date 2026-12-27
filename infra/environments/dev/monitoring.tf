locals {
  monitor_topic   = "arn:aws:sns:us-east-1:${local.monitor_account}:${local.monitor}"
  monitor         = "nexora-commerce-dev-inspector"
  monitor_account = data.aws_caller_identity.current.account_id
  monitor_repos   = [for r in ["payment-service", "order-service", "reconciliation-worker", "security-validation"] : "nexora-commerce/${r}"]
  monitor_arns    = [for r in local.monitor_repos : "arn:aws:ecr:us-east-1:${local.monitor_account}:repository/${r}"]
  scope           = { account = [local.monitor_account], region = ["us-east-1"] }
  findings = merge(local.scope, {
    source      = ["aws.inspector2"]
    detail-type = ["Inspector2 Finding"]
  })
  image = { resources = { type = ["AWS_ECR_CONTAINER_IMAGE"], details = { awsEcrContainerImage = { repositoryName = local.monitor_repos } } } }
  patterns = {
    urgent   = jsonencode(merge(local.findings, { detail = merge(local.image, { status = ["ACTIVE"], severity = [{ "anything-but" = ["MEDIUM", "LOW", "INFORMATIONAL"] }, { exists = false }] }) }))
    routine  = jsonencode(merge(local.findings, { detail = merge(local.image, { status = ["ACTIVE"], severity = ["MEDIUM", "LOW", "INFORMATIONAL"] }) }))
    closed   = jsonencode(merge(local.findings, { detail = merge(local.image, { status = ["CLOSED"] }) }))
    scan     = jsonencode(merge(local.scope, { source = ["aws.inspector2"], detail-type = ["Inspector2 Scan"], resources = local.monitor_arns }))
    coverage = jsonencode(merge(local.scope, { source = ["aws.ecr"], detail-type = ["ECR Scan Resource Change"], detail = { repositories = { repository-name = local.monitor_repos } } }))
  }
}

resource "aws_inspector2_enabler" "ecr" {
  account_ids    = [local.monitor_account]
  resource_types = ["ECR"]
  depends_on     = [aws_cloudwatch_event_target.inspector, aws_cloudwatch_metric_alarm.delivery, aws_cloudwatch_metric_alarm.dlq]
  lifecycle { prevent_destroy = true }
}

# AWS provider 6.75 has no Inspector UpdateConfiguration resource.
# No destroy hook. Verify the regional setting before completing activation.
resource "terraform_data" "rescan" {
  triggers_replace = [aws_inspector2_enabler.ecr.id, "LIFETIME"]
  provisioner "local-exec" {
    command = <<-CMD
      set -eu
      account=$(aws sts get-caller-identity --region us-east-1 --query Account --output text)
      test "$account" = "416716458292"

      remaining=12
      updated=false
      while :; do
        config=$(aws inspector2 get-configuration --region us-east-1 --output json)
        state=$(printf '%s' "$config" | jq -ser '
          select(length == 1) | .[0].ecrConfiguration.rescanDurationState |
          .rescanDuration as $d |
          select(($d | type) == "string") |
          select(["LIFETIME","DAYS_3","DAYS_7","DAYS_14","DAYS_30","DAYS_60","DAYS_90","DAYS_180"] | index($d)) |
          if .status == "PENDING" then "wait"
          elif .status != "SUCCESS" then error("Invalid Inspector rescan status")
          elif $d == "LIFETIME" then "ready"
          else "update" end')
        case "$state" in
          ready) exit 0 ;;
          wait) ;;
          update)
            test "$updated" = false
            test "$remaining" -gt 0
            aws inspector2 update-configuration --region us-east-1 --ecr-configuration rescanDuration=LIFETIME >/dev/null
            updated=true
            ;;
          *) exit 1 ;;
        esac
        test "$remaining" -gt 0
        remaining=$((remaining - 1))
        sleep 5
      done
    CMD
  }
}

resource "aws_ecr_registry_scanning_configuration" "monitoring" {
  scan_type  = "ENHANCED"
  depends_on = [terraform_data.rescan]
  rule {
    scan_frequency = "CONTINUOUS_SCAN"
    dynamic "repository_filter" {
      for_each = toset(local.monitor_repos)
      content {
        filter      = repository_filter.value
        filter_type = "WILDCARD"
      }
    }
  }
  rule {
    scan_frequency = "SCAN_ON_PUSH"
    repository_filter {
      filter      = "*"
      filter_type = "WILDCARD"
    }
  }
  lifecycle { prevent_destroy = true }
}

resource "aws_sqs_queue" "failed" {
  name                      = "${local.monitor}-failed"
  message_retention_seconds = 1209600
  sqs_managed_sse_enabled   = true
}

resource "aws_cloudwatch_event_rule" "inspector" {
  for_each      = local.patterns
  name          = "${local.monitor}-${each.key}"
  event_pattern = each.value
}

resource "aws_sqs_queue_policy" "failed" {
  queue_url = aws_sqs_queue.failed.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow", Principal = { Service = "events.amazonaws.com" }, Action = "sqs:SendMessage", Resource = aws_sqs_queue.failed.arn
      Condition = { ArnEquals = { "aws:SourceArn" = [for rule in aws_cloudwatch_event_rule.inspector : rule.arn] } }
    }]
  })
}

resource "aws_cloudwatch_event_target" "inspector" {
  for_each  = aws_cloudwatch_event_rule.inspector
  rule      = each.value.name
  target_id = "operations"
  arn       = local.monitor_topic
  role_arn  = "arn:aws:iam::${local.monitor_account}:role/${local.monitor}"
  input_transformer {
    input_template = <<-JSON
      {"route":"${each.key}","event":<aws.events.event.json>}
    JSON
  }
  retry_policy {
    maximum_event_age_in_seconds = 86400
    maximum_retry_attempts       = 185
  }
  dead_letter_config { arn = aws_sqs_queue.failed.arn }
  depends_on = [aws_sqs_queue_policy.failed]
}

resource "aws_cloudwatch_metric_alarm" "delivery" {
  for_each            = aws_cloudwatch_event_rule.inspector
  alarm_name          = each.value.name
  namespace           = "AWS/Events"
  metric_name         = "FailedInvocations"
  dimensions          = { RuleName = each.value.name }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [local.monitor_topic]
}

resource "aws_cloudwatch_metric_alarm" "dlq" {
  alarm_name          = "${local.monitor}-dlq"
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = aws_sqs_queue.failed.name }
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [local.monitor_topic]
}
