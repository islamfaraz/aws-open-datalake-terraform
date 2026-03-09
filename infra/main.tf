# =============================================
# Main — AWS Environmental Monitoring Data Lake
# IoT sensor data → Kinesis → S3 → Glue → Athena
# =============================================

locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

module "data_lake_storage" {
  source      = "./modules/s3_datalake"
  name_prefix = local.name_prefix
  environment = var.environment
}

module "kinesis_stream" {
  source      = "./modules/kinesis"
  name_prefix = local.name_prefix
  environment = var.environment
}

module "glue_catalog" {
  source          = "./modules/glue"
  name_prefix     = local.name_prefix
  environment     = var.environment
  raw_bucket_name = module.data_lake_storage.raw_bucket_name
  raw_bucket_arn  = module.data_lake_storage.raw_bucket_arn
}

module "athena_query" {
  source               = "./modules/athena"
  name_prefix          = local.name_prefix
  environment          = var.environment
  results_bucket_name  = module.data_lake_storage.results_bucket_name
  results_bucket_arn   = module.data_lake_storage.results_bucket_arn
  glue_database_name   = module.glue_catalog.database_name
}

module "kinesis_firehose" {
  source             = "./modules/firehose"
  name_prefix        = local.name_prefix
  environment        = var.environment
  kinesis_stream_arn = module.kinesis_stream.stream_arn
  raw_bucket_arn     = module.data_lake_storage.raw_bucket_arn
  raw_bucket_name    = module.data_lake_storage.raw_bucket_name
  glue_database_name = module.glue_catalog.database_name
  glue_table_name    = module.glue_catalog.sensor_table_name
}

module "iot_core" {
  source             = "./modules/iot"
  name_prefix        = local.name_prefix
  environment        = var.environment
  kinesis_stream_arn = module.kinesis_stream.stream_arn
}

module "cloudwatch_dashboard" {
  source             = "./modules/monitoring"
  name_prefix        = local.name_prefix
  environment        = var.environment
  kinesis_stream_name = module.kinesis_stream.stream_name
  firehose_name       = module.kinesis_firehose.delivery_stream_name
}
