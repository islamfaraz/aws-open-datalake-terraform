# =============================================
# AWS IoT Core — Sensor device management & ingestion
# MQTT → IoT Rules → Kinesis Data Streams
# =============================================

variable "name_prefix"        { type = string }
variable "environment"        { type = string }
variable "kinesis_stream_arn" { type = string }

data "aws_iot_endpoint" "main" {
  endpoint_type = "iot:Data-ATS"
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

# ── IoT Policy — Device permissions ──
resource "aws_iot_policy" "sensor_policy" {
  name = "${var.name_prefix}-sensor-policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["iot:Connect"]
        Resource = ["arn:aws:iot:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:client/$${iot:Connection.Thing.ThingName}"]
      },
      {
        Effect   = "Allow"
        Action   = ["iot:Publish"]
        Resource = ["arn:aws:iot:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:topic/sensors/+/data"]
      }
    ]
  })
}

# ── IoT Thing Type ──
resource "aws_iot_thing_type" "env_sensor" {
  name = "${var.name_prefix}-env-sensor"

  properties {
    description           = "Environmental monitoring sensor (air, temperature, humidity)"
    searchable_attributes = ["region", "sensor_type", "firmware_version"]
  }
}

# ── IoT Topic Rule — Route to Kinesis ──
resource "aws_iam_role" "iot_kinesis_role" {
  name = "${var.name_prefix}-iot-kinesis-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "iot.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "iot_kinesis_policy" {
  name = "${var.name_prefix}-iot-kinesis-policy"
  role = aws_iam_role.iot_kinesis_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["kinesis:PutRecord", "kinesis:PutRecords"]
      Resource = var.kinesis_stream_arn
    },
    {
      Effect   = "Allow"
      Action   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
      Resource = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/iot/*"
    }]
  })
}

resource "aws_iot_topic_rule" "sensor_to_kinesis" {
  name        = replace("${var.name_prefix}_sensor_to_kinesis", "-", "_")
  enabled     = true
  sql         = "SELECT *, topic(2) as sensor_id, timestamp() as ingestion_time FROM 'sensors/+/data'"
  sql_version = "2016-03-23"

  kinesis {
    stream_name = split("/", var.kinesis_stream_arn)[1]
    role_arn    = aws_iam_role.iot_kinesis_role.arn
    partition_key = "$${topic(2)}"
  }

  error_action {
    cloudwatch_logs {
      log_group_name = "/aws/iot/${var.name_prefix}-errors"
      role_arn       = aws_iam_role.iot_kinesis_role.arn
    }
  }

  tags = {
    Name = "${var.name_prefix}-sensor-to-kinesis"
  }
}

output "iot_endpoint"   { value = data.aws_iot_endpoint.main.endpoint_address }
output "thing_type"     { value = aws_iot_thing_type.env_sensor.name }
output "topic_rule"     { value = aws_iot_topic_rule.sensor_to_kinesis.name }
