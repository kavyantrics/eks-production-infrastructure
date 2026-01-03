#!/bin/bash

# Deploy application to Kubernetes
# Usage: ./deploy-app.sh <environment> <image-tag>

set -e

ENVIRONMENT=$1
IMAGE_TAG=$2

if [ -z "$ENVIRONMENT" ] || [ -z "$IMAGE_TAG" ]; then
    echo "Usage: $0 <environment> <image-tag>"
    echo "Example: $0 dev v1.2.3"
    exit 1
fi

KUBECTL_CONTEXT="${ENVIRONMENT}-eks-cluster"
NAMESPACE=${ENVIRONMENT}
MANIFEST_DIR="kubernetes/${ENVIRONMENT}"

echo "Deploying to ${ENVIRONMENT} environment..."
echo "Image tag: ${IMAGE_TAG}"
echo "Context: ${KUBECTL_CONTEXT}"

# Switch context
kubectl config use-context ${KUBECTL_CONTEXT}

# Apply namespace
kubectl apply -f ${MANIFEST_DIR}/namespace.yaml

# Update image in deployment
if [ -f "${MANIFEST_DIR}/deployment.yaml" ]; then
    # Replace image placeholder
    sed "s|<ECR_REPO_URL>:.*|<ECR_REPO_URL>:${IMAGE_TAG}|g" \
        ${MANIFEST_DIR}/deployment.yaml | kubectl apply -f -
fi

# Apply other manifests
for file in service.yaml ingress.yaml configmap.yaml serviceaccount.yaml; do
    if [ -f "${MANIFEST_DIR}/${file}" ]; then
        kubectl apply -f ${MANIFEST_DIR}/${file}
    fi
done

# Wait for rollout
echo "Waiting for deployment to complete..."
kubectl rollout status deployment/sample-app -n ${NAMESPACE} --timeout=5m

# Verify deployment
echo "Verifying deployment..."
kubectl get pods -n ${NAMESPACE} -l app=sample-app

echo "Deployment complete!"

