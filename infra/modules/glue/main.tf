# =============================================
# AWS Glue — Data Catalog & ETL for sensor data
# =============================================

variable "name_prefix"     { type = string }
variable "environment"     { type = string }
variable "raw_bucket_name" { type = string }
variable "raw_bucket_arn"  { type = string }

# ── Glue Database ──
resource "aws_glue_catalog_database" "env_data" {
  name = replace("${var.name_prefix}-env-data", "-", "_")
}

# ── Glue Crawler IAM Role ──
resource "aws_iam_role" "glue_role" {
  name = "${var.name_prefix}-glue-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "glue.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "glue_service" {
  role       = aws_iam_role.glue_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole"
}

resource "aws_iam_role_policy" "glue_s3_access" {
  name = "${var.name_prefix}-glue-s3"
  role = aws_iam_role.glue_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = ["s3:GetObject", "s3:PutObject", "s3:ListBucket"]
      Resource = [var.raw_bucket_arn, "${var.raw_bucket_arn}/*"]
    }]
  })
}

# ── Glue Crawler — Auto-discover schema ──
resource "aws_glue_crawler" "sensor_crawler" {
  name          = "${var.name_prefix}-sensor-crawler"
  database_name = aws_glue_catalog_database.env_data.name
  role          = aws_iam_role.glue_role.arn
  schedule      = var.environment == "prod" ? "cron(0 */6 * * ? *)" : null

  s3_target {
    path = "s3://${var.raw_bucket_name}/sensor-data/"
  }

  schema_change_policy {
    delete_behavior = "LOG"
    update_behavior = "UPDATE_IN_DATABASE"
  }
}

# ── Glue Table — Pre-defined sensor schema ──
resource "aws_glue_catalog_table" "sensor_readings" {
  name          = "sensor_readings"
  database_name = aws_glue_catalog_database.env_data.name

  table_type = "EXTERNAL_TABLE"

  parameters = {
    "classification" = "parquet"
    EXTERNAL         = "TRUE"
  }

  storage_descriptor {
    location      = "s3://${var.raw_bucket_name}/sensor-data/"
    input_format  = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat"

    ser_de_info {
      serialization_library = "org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe"
    }

    columns {
      name = "sensor_id"
      type = "string"
    }
    columns {
      name = "timestamp"
      type = "timestamp"
    }
    columns {
      name = "temperature"
      type = "double"
    }
    columns {
      name = "humidity"
      type = "double"
    }
    columns {
      name = "air_quality_index"
      type = "int"
    }
    columns {
      name = "co2_ppm"
      type = "double"
    }
    columns {
      name = "pm25"
      type = "double"
    }
    columns {
      name = "latitude"
      type = "double"
    }
    columns {
      name = "longitude"
      type = "double"
    }
    columns {
      name = "region"
      type = "string"
    }
  }
}

output "database_name"    { value = aws_glue_catalog_database.env_data.name }
output "sensor_table_name" { value = aws_glue_catalog_table.sensor_readings.name }
output "crawler_name"     { value = aws_glue_crawler.sensor_crawler.name }
