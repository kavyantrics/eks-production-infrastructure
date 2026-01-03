#!/bin/bash

# Setup kubectl for EKS cluster
# Usage: ./setup-kubectl.sh <cluster-name> <region> <environment>

set -e

CLUSTER_NAME=$1
REGION=${2:-us-west-2}
ENVIRONMENT=$3

if [ -z "$CLUSTER_NAME" ]; then
    echo "Usage: $0 <cluster-name> <region> <environment>"
    echo "Example: $0 dev-eks-cluster us-west-2 dev"
    exit 1
fi

echo "Setting up kubectl for cluster: ${CLUSTER_NAME}"

# Update kubeconfig
aws eks update-kubeconfig \
    --region ${REGION} \
    --name ${CLUSTER_NAME}

# Verify access
echo "Verifying cluster access..."
kubectl cluster-info

# Set context name
kubectl config rename-context $(kubectl config current-context) ${ENVIRONMENT}-eks-cluster

echo "kubectl configured successfully!"
echo "Current context: ${ENVIRONMENT}-eks-cluster"

