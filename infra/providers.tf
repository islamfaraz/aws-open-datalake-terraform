# =============================================
# AWS Environmental Monitoring Data Lake — Providers
# TF State on Azure Storage Account
# =============================================

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.30"
    }
  }

  # State file stored on Azure Storage Account
  backend "azurerm" {
    resource_group_name  = "rg-terraform-state"
    storage_account_name = "stterraformstate"
    container_name       = "tfstate"
    key                  = "aws-open-datalake.tfstate"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "OpenDataLake"
      ManagedBy   = "Terraform"
      Environment = var.environment
    }
  }
}
