# =============================================
# Kinesis Data Streams — Real-time sensor ingestion
# =============================================

variable "name_prefix" { type = string }
variable "environment" { type = string }

resource "aws_kinesis_stream" "sensor_data" {
  name             = "${var.name_prefix}-sensor-stream"
  retention_period = var.environment == "prod" ? 168 : 24  # hours

  stream_mode_details {
    stream_mode = var.environment == "prod" ? "ON_DEMAND" : "PROVISIONED"
  }

  shard_count = var.environment == "prod" ? null : 2

  encryption_type = "KMS"
  kms_key_id      = "alias/aws/kinesis"

  tags = {
    Name = "${var.name_prefix}-sensor-stream"
  }
}

output "stream_name" { value = aws_kinesis_stream.sensor_data.name }
output "stream_arn"  { value = aws_kinesis_stream.sensor_data.arn }
