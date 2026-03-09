# =============================================
# Amazon Athena — Serverless SQL queries on S3 data
# =============================================

variable "name_prefix"          { type = string }
variable "environment"          { type = string }
variable "results_bucket_name"  { type = string }
variable "results_bucket_arn"   { type = string }
variable "glue_database_name"   { type = string }

resource "aws_athena_workgroup" "main" {
  name  = "${var.name_prefix}-workgroup"
  state = "ENABLED"

  configuration {
    enforce_workgroup_configuration    = true
    publish_cloudwatch_metrics_enabled = true
    bytes_scanned_cutoff_per_query     = var.environment == "prod" ? 10737418240 : 1073741824  # 10GB vs 1GB

    result_configuration {
      output_location = "s3://${var.results_bucket_name}/athena-results/"

      encryption_configuration {
        encryption_option = "SSE_S3"
      }
    }
  }

  tags = {
    Name = "${var.name_prefix}-workgroup"
  }
}

# ── Named Queries (saved queries for common analysis) ──
resource "aws_athena_named_query" "avg_aqi_by_region" {
  name      = "avg-aqi-by-region"
  workgroup = aws_athena_workgroup.main.name
  database  = var.glue_database_name
  query     = <<-SQL
    SELECT region,
           AVG(air_quality_index) as avg_aqi,
           MAX(air_quality_index) as max_aqi,
           MIN(air_quality_index) as min_aqi,
           COUNT(*) as reading_count
    FROM sensor_readings
    WHERE timestamp > current_timestamp - interval '24' hour
    GROUP BY region
    ORDER BY avg_aqi DESC
  SQL
}

resource "aws_athena_named_query" "high_pollution_alerts" {
  name      = "high-pollution-alerts"
  workgroup = aws_athena_workgroup.main.name
  database  = var.glue_database_name
  query     = <<-SQL
    SELECT sensor_id, region, latitude, longitude,
           air_quality_index, pm25, co2_ppm, timestamp
    FROM sensor_readings
    WHERE air_quality_index > 150
      AND timestamp > current_timestamp - interval '1' hour
    ORDER BY air_quality_index DESC
    LIMIT 100
  SQL
}

resource "aws_athena_named_query" "temperature_anomalies" {
  name      = "temperature-anomalies"
  workgroup = aws_athena_workgroup.main.name
  database  = var.glue_database_name
  query     = <<-SQL
    SELECT sensor_id, region, temperature, humidity,
           timestamp
    FROM sensor_readings
    WHERE temperature > 45 OR temperature < -20
    ORDER BY timestamp DESC
    LIMIT 50
  SQL
}

output "workgroup_name" { value = aws_athena_workgroup.main.name }
