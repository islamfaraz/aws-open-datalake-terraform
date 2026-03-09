# =============================================
# Kinesis Data Firehose — Stream to S3 delivery
# Converts sensor data to Parquet and lands in S3
# =============================================

variable "name_prefix"        { type = string }
variable "environment"        { type = string }
variable "kinesis_stream_arn" { type = string }
variable "raw_bucket_arn"     { type = string }
variable "raw_bucket_name"    { type = string }
variable "glue_database_name" { type = string }
variable "glue_table_name"    { type = string }

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ── IAM Role for Firehose ──
resource "aws_iam_role" "firehose" {
  name = "${var.name_prefix}-firehose-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "firehose.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "firehose_policy" {
  name = "${var.name_prefix}-firehose-policy"
  role = aws_iam_role.firehose.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:AbortMultipartUpload",
          "s3:GetBucketLocation",
          "s3:GetObject",
          "s3:ListBucket",
          "s3:PutObject"
        ]
        Resource = [var.raw_bucket_arn, "${var.raw_bucket_arn}/*"]
      },
      {
        Effect   = "Allow"
        Action   = ["kinesis:DescribeStream", "kinesis:GetShardIterator", "kinesis:GetRecords", "kinesis:ListShards"]
        Resource = var.kinesis_stream_arn
      },
      {
        Effect = "Allow"
        Action = [
          "glue:GetTable",
          "glue:GetTableVersion",
          "glue:GetTableVersions"
        ]
        Resource = [
          "arn:aws:glue:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:catalog",
          "arn:aws:glue:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:database/*",
          "arn:aws:glue:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:table/*/*"
        ]
      },
      {
        Effect   = "Allow"
        Action   = ["logs:PutLogEvents"]
        Resource = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/firehose/*"
      }
    ]
  })
}

# ── Firehose Delivery Stream ──
resource "aws_kinesis_firehose_delivery_stream" "sensor_delivery" {
  name        = "${var.name_prefix}-sensor-delivery"
  destination = "extended_s3"

  kinesis_source_configuration {
    kinesis_stream_arn = var.kinesis_stream_arn
    role_arn           = aws_iam_role.firehose.arn
  }

  extended_s3_configuration {
    role_arn   = aws_iam_role.firehose.arn
    bucket_arn = var.raw_bucket_arn
    prefix     = "sensor-data/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/"

    error_output_prefix = "errors/year=!{timestamp:yyyy}/month=!{timestamp:MM}/!{firehose:error-output-type}/"

    buffering_size     = var.environment == "prod" ? 128 : 64
    buffering_interval = var.environment == "prod" ? 60 : 300

    compression_format = "UNCOMPRESSED"

    data_format_conversion_configuration {
      enabled = true

      input_format_configuration {
        deserializer {
          open_x_json_ser_de {}
        }
      }

      output_format_configuration {
        serializer {
          parquet_ser_de {
            compression = "SNAPPY"
          }
        }
      }

      schema_configuration {
        database_name = var.glue_database_name
        table_name    = var.glue_table_name
        role_arn      = aws_iam_role.firehose.arn
      }
    }

    cloudwatch_logging_options {
      enabled         = true
      log_group_name  = "/aws/firehose/${var.name_prefix}-sensor-delivery"
      log_stream_name = "S3Delivery"
    }
  }

  tags = {
    Name = "${var.name_prefix}-sensor-delivery"
  }
}

output "delivery_stream_name" { value = aws_kinesis_firehose_delivery_stream.sensor_delivery.name }
output "delivery_stream_arn"  { value = aws_kinesis_firehose_delivery_stream.sensor_delivery.arn }
