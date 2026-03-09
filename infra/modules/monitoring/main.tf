# =============================================
# CloudWatch — Dashboard & Alarms for Data Pipeline
# =============================================

variable "name_prefix"         { type = string }
variable "environment"         { type = string }
variable "kinesis_stream_name" { type = string }
variable "firehose_name"       { type = string }

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.name_prefix}-pipeline"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "Kinesis Stream — Incoming Records"
          metrics = [["AWS/Kinesis", "IncomingRecords", "StreamName", var.kinesis_stream_name, { stat = "Sum", period = 300 }]]
          view    = "timeSeries"
          region  = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "Firehose — Delivery to S3"
          metrics = [["AWS/Firehose", "DeliveryToS3.Records", "DeliveryStreamName", var.firehose_name, { stat = "Sum", period = 300 }]]
          view    = "timeSeries"
          region  = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "Kinesis — Read/Write Throughput"
          metrics = [
            ["AWS/Kinesis", "GetRecords.Bytes", "StreamName", var.kinesis_stream_name, { stat = "Sum" }],
            ["AWS/Kinesis", "PutRecord.Bytes", "StreamName", var.kinesis_stream_name, { stat = "Sum" }]
          ]
          view   = "timeSeries"
          region = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          title   = "Firehose — Delivery Errors"
          metrics = [["AWS/Firehose", "DeliveryToS3.DataFreshness", "DeliveryStreamName", var.firehose_name, { stat = "Maximum" }]]
          view    = "timeSeries"
          region  = "us-east-1"
        }
      }
    ]
  })
}

# ── Alarm: High iterator age (consumer falling behind) ──
resource "aws_cloudwatch_metric_alarm" "iterator_age" {
  count               = var.environment == "prod" ? 1 : 0
  alarm_name          = "${var.name_prefix}-high-iterator-age"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "GetRecords.IteratorAgeMilliseconds"
  namespace           = "AWS/Kinesis"
  period              = 300
  statistic           = "Maximum"
  threshold           = 3600000  # 1 hour
  alarm_description   = "Kinesis consumer is more than 1 hour behind"

  dimensions = {
    StreamName = var.kinesis_stream_name
  }

  tags = {
    Name = "${var.name_prefix}-iterator-age-alarm"
  }
}
