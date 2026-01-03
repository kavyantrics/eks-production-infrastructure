#!/bin/bash

# Apply Terraform configuration for an environment
# Usage: ./terraform-apply.sh <environment>

set -e

ENVIRONMENT=$1

if [ -z "$ENVIRONMENT" ]; then
    echo "Usage: $0 <environment>"
    echo "Environments: dev, staging, prod"
    exit 1
fi

if [[ ! "$ENVIRONMENT" =~ ^(dev|staging|prod)$ ]]; then
    echo "Error: Environment must be one of: dev, staging, prod"
    exit 1
fi

TERRAFORM_DIR="terraform/environments/${ENVIRONMENT}"

echo "Applying Terraform configuration for ${ENVIRONMENT} environment..."
echo "Directory: ${TERRAFORM_DIR}"

cd ${TERRAFORM_DIR}

# Initialize Terraform
echo "Initializing Terraform..."
terraform init

# Validate configuration
echo "Validating configuration..."
terraform validate

# Plan changes
echo "Planning changes..."
terraform plan -out=tfplan

# Ask for confirmation
read -p "Do you want to apply these changes? (yes/no): " confirm
if [ "$confirm" != "yes" ]; then
    echo "Aborted."
    exit 1
fi

# Apply changes
echo "Applying changes..."
terraform apply tfplan

# Clean up plan file
rm -f tfplan

echo "Terraform apply complete!"

