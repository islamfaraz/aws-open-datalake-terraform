# 🌿 AWS Open Environmental Data Lake

> **A serverless, real-time data lake for environmental monitoring — collecting air quality, temperature, humidity, and pollution data from IoT sensors worldwide to combat climate change and protect public health.**

[![Build Status](https://dev.azure.com/your-org/open-datalake/_apis/build/status/datalake-ci?branchName=main)](https://dev.azure.com/your-org/open-datalake/_build)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![IaC: Terraform](https://img.shields.io/badge/IaC-Terraform-purple.svg)](https://www.terraform.io/)
[![Cloud: AWS](https://img.shields.io/badge/Cloud-AWS-yellow.svg)](https://aws.amazon.com/)
[![State: Azure](https://img.shields.io/badge/State-Azure%20Storage-blue.svg)](https://azure.microsoft.com/)

---

## 🌍 Why This Project?

Air pollution causes **7 million premature deaths annually** (WHO). This open data lake enables:

- **IoT Sensor Ingestion** — MQTT-connected environmental sensors push data via AWS IoT Core
- **Real-Time Streaming** — Kinesis streams process millions of sensor readings per second
- **Automatic Schema Discovery** — Glue crawlers detect and catalog new data formats
- **Parquet Conversion** — Firehose converts raw JSON to columnar Parquet for efficient querying
- **Serverless SQL Analytics** — Athena queries enable ad-hoc environmental analysis
- **Pre-built Queries** — Pollution alerts, temperature anomalies, regional AQI trends
- **Open Data** — Researchers and governments can query the data lake directly

---

## 🏗️ Architecture

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                   AWS Environmental Monitoring Data Lake                      │
├──────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌───────────┐     ┌──────────────┐     ┌────────────────┐                   │
│  │  IoT      │────▶│  IoT Core    │────▶│  Kinesis       │                  │
│  │  Sensors  │     │  (MQTT)      │     │  Data Streams  │                  │
│  │  Devices  │     │  Topic Rules │     │  (Ingestion)   │                  │
│  └───────────┘     └──────────────┘     └───────┬────────┘                  │
│                                                  │                           │
│                                                  ▼                           │
│                                        ┌────────────────┐                    │
│                                        │  Kinesis       │                    │
│                                        │  Firehose      │                    │
│                                        │  (JSON→Parquet)│                    │
│                                        └───────┬────────┘                    │
│                                                │                             │
│                    ┌───────────────────────────┼──────────────┐              │
│                    │                           │              │              │
│                    ▼                           ▼              ▼              │
│           ┌──────────────┐          ┌──────────────┐  ┌──────────────┐      │
│           │  S3 Raw Zone │          │  S3 Curated  │  │  S3 Results  │      │
│           │  (Parquet)   │          │  (Processed) │  │  (Athena)    │      │
│           └──────┬───────┘          └──────────────┘  └──────┬───────┘      │
│                  │                                           │               │
│                  ▼                                           ▼               │
│           ┌──────────────┐                          ┌──────────────┐         │
│           │  Glue        │                          │  Athena      │         │
│           │  Catalog +   │ ◄────────────────────── │  Workgroup   │         │
│           │  Crawler     │    Schema Reference      │  (SQL)       │         │
│           └──────────────┘                          └──────────────┘         │
│                                                                              │
│           ┌──────────────────────────────────────────┐                       │
│           │  CloudWatch Dashboard + Alarms           │                       │
│           │  (Pipeline Monitoring)                   │                       │
│           └──────────────────────────────────────────┘                       │
│                                                                              │
└──────────────────────────────────────────────────────────────────────────────┘
                              │
                    Terraform State stored on
                    Azure Storage Account
```

### End-to-End Data Flow

```
Environmental Sensor (MQTT)
        │
        ▼
┌──────────────┐     IoT Rules SQL:
│  IoT Core    │     SELECT *, topic(2) as sensor_id
│  MQTT Broker │     FROM 'sensors/+/data'
└──────┬───────┘
       │
       ▼
┌──────────────┐     Encrypted KMS
│  Kinesis     │     DEV: 2 shards (provisioned)
│  Data Stream │     PROD: On-demand
└──────┬───────┘
       │
       ▼
┌──────────────┐     Converts JSON → Parquet (Snappy)
│  Firehose    │     Partitioned: year/month/day
│  Delivery    │     Buffer: 128MB / 60s (prod)
└──────┬───────┘
       │
       ▼
┌──────────────┐     Lifecycle: 90d → Glacier, 365d expire
│  S3 Raw Zone │     Versioned in prod
│  (Parquet)   │     Public access blocked
└──────┬───────┘
       │
       ▼
┌──────────────┐     Auto-crawl every 6h (prod)
│  Glue        │     Schema: sensor_id, temp, humidity,
│  Catalog     │     AQI, CO2, PM2.5, lat/lon, region
└──────┬───────┘
       │
       ▼
┌──────────────┐     Pre-built named queries:
│  Athena      │     - Avg AQI by region (last 24h)
│  Workgroup   │     - High pollution alerts
└──────────────┘     - Temperature anomalies
```

---

## 📁 Repository Structure

```
aws-open-datalake-terraform/
├── 📄 README.md
├── infra/
│   ├── providers.tf                     # AWS provider + Azure backend for state
│   ├── variables.tf                     # Input variables
│   ├── main.tf                          # Module orchestrator
│   ├── outputs.tf                       # Stack outputs
│   ├── environments/
│   │   ├── dev.tfvars
│   │   ├── staging.tfvars
│   │   └── prod.tfvars
│   └── modules/
│       ├── s3_datalake/main.tf          # 3 S3 buckets (raw, curated, results)
│       ├── kinesis/main.tf              # Kinesis Data Streams
│       ├── glue/main.tf                 # Glue Database, Crawler, Table
│       ├── athena/main.tf               # Athena Workgroup + Named Queries
│       ├── firehose/main.tf             # Kinesis Firehose (JSON→Parquet)
│       ├── iot/main.tf                  # IoT Core, Policy, Topic Rule
│       └── monitoring/main.tf           # CloudWatch Dashboard + Alarms
└── pipelines/
    ├── ci-build.yaml                    # CI: validate, upload to Azure Storage
    └── cd-release.yaml                  # CD: download, apply to AWS
```

---

## 🔧 Infrastructure Components (vs Project 3)

> This project uses **completely different AWS resources** from the CloudFormation Disaster Response project.

| Resource | This Project (Data Lake) | Project 3 (Disaster Response) |
|----------|--------------------------|-------------------------------|
| **Compute** | No compute | Lambda (Python 3.12) |
| **Database** | Glue Catalog | DynamoDB (3 tables) |
| **Streaming** | Kinesis Streams + Firehose | SNS + SQS |
| **Storage** | S3 Data Lake (3 zones) | S3 (media + reports) |
| **API** | IoT Core (MQTT) | API Gateway (REST) |
| **Analytics** | Athena (SQL) | N/A |
| **ETL** | Glue Crawler | N/A |
| **Monitoring** | CloudWatch Dashboard | N/A |
| **Networking** | N/A | VPC + Subnets |

### Sensor Data Schema

| Field | Type | Description |
|-------|------|-------------|
| `sensor_id` | string | Unique sensor identifier |
| `timestamp` | timestamp | Reading time |
| `temperature` | double | Temperature (°C) |
| `humidity` | double | Relative humidity (%) |
| `air_quality_index` | int | AQI (0-500) |
| `co2_ppm` | double | CO₂ concentration |
| `pm25` | double | PM2.5 particulate matter |
| `latitude` | double | GPS latitude |
| `longitude` | double | GPS longitude |
| `region` | string | Geographic region |

---

## 🗄️ Terraform State on Azure Storage

```
Azure Storage Account: stterraformstate
Container:             tfstate
State Files:
├── aws-open-datalake-dev.tfstate
├── aws-open-datalake-staging.tfstate
└── aws-open-datalake-prod.tfstate
```

This is a **cross-cloud** pattern: infrastructure deployed on AWS, state managed on Azure Storage.

---

## 🚀 CI/CD Pipeline

### Build on TFS → Artifact on Azure → Deploy to AWS

```
Azure DevOps (TFS)              Azure Storage              AWS
┌────────────────┐     ┌──────────────────┐     ┌──────────────────┐
│  CI Pipeline   │────▶│  Versioned       │────▶│  terraform apply │
│  tf fmt        │     │  Artifact        │     │  IoT Core        │
│  tf validate   │     │  (Azure Blob)    │     │  Kinesis          │
│  tf plan       │     │                  │     │  Firehose → S3    │
└────────────────┘     └──────────────────┘     │  Glue + Athena   │
                              │                  └──────────────────┘
                        TF State files                    │
                        also on Azure           DEV → STAGING → PROD
```

---

## 🛠️ Getting Started

### Prerequisites

- Terraform ≥ 1.5.0
- AWS CLI configured
- Azure CLI (for state backend)
- Azure DevOps organization

### Local Deployment

```bash
cd infra

# Initialize (Azure backend for state, AWS provider for resources)
terraform init

# Plan
terraform plan -var-file="environments/dev.tfvars"

# Apply
terraform apply -var-file="environments/dev.tfvars"

# Send test IoT data
aws iot-data publish \
  --topic "sensors/sensor-001/data" \
  --payload '{"temperature":22.5,"humidity":65,"air_quality_index":42,"co2_ppm":410,"pm25":12.3,"latitude":40.7128,"longitude":-74.0060,"region":"northeast"}'
```

---

## 🔐 Security

- **KMS encryption** on Kinesis streams
- **AES-256 encryption** on all S3 buckets
- **Public access blocked** on all S3 buckets
- **IoT least-privilege** — Devices can only connect and publish to their topic
- **IAM scoped policies** — Firehose, Glue, IoT roles have minimal permissions
- **Athena query limits** — Byte scan cutoff prevents runaway queries

---

## 📝 License

MIT License — see [LICENSE](LICENSE) for details.
