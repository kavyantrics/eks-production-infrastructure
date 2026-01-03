terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

module "eks_infrastructure" {
  source = "../../"

  environment = var.environment
  aws_region  = var.aws_region
  vpc_cidr    = var.vpc_cidr

  kubernetes_version         = var.kubernetes_version
  node_groups                = var.node_groups
  enable_cluster_autoscaler  = var.enable_cluster_autoscaler
  enabled_cluster_log_types  = var.enabled_cluster_log_types
}

