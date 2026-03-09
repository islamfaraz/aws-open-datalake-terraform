# =============================================
# Outputs — AWS Environmental Monitoring Data Lake
# =============================================

output "raw_data_bucket" {
  value = module.data_lake_storage.raw_bucket_name
}

output "curated_data_bucket" {
  value = module.data_lake_storage.curated_bucket_name
}

output "kinesis_stream_name" {
  value = module.kinesis_stream.stream_name
}

output "glue_database" {
  value = module.glue_catalog.database_name
}

output "athena_workgroup" {
  value = module.athena_query.workgroup_name
}

output "firehose_delivery_stream" {
  value = module.kinesis_firehose.delivery_stream_name
}

output "iot_endpoint" {
  value = module.iot_core.iot_endpoint
}
