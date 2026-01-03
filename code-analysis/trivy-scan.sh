#!/bin/bash

# Trivy Security Scanning Script
# Scans container images for vulnerabilities

set -e

IMAGE_NAME=$1
IMAGE_TAG=${2:-latest}
SEVERITY=${3:-HIGH,CRITICAL}
EXIT_CODE=${4:-0}

if [ -z "$IMAGE_NAME" ]; then
    echo "Usage: $0 <image-name> [tag] [severity] [exit-code]"
    echo "Example: $0 myapp latest HIGH,CRITICAL 1"
    exit 1
fi

FULL_IMAGE="${IMAGE_NAME}:${IMAGE_TAG}"

echo "Scanning image: ${FULL_IMAGE}"
echo "Severity level: ${SEVERITY}"
echo "Exit code on findings: ${EXIT_CODE}"

# Run Trivy scan
trivy image \
    --exit-code ${EXIT_CODE} \
    --severity ${SEVERITY} \
    --format json \
    --output trivy-report.json \
    ${FULL_IMAGE}

# Generate HTML report
trivy image \
    --format template \
    --template "@contrib/html.tpl" \
    --output trivy-report.html \
    ${FULL_IMAGE}

# Display summary
trivy image \
    --severity ${SEVERITY} \
    ${FULL_IMAGE}

echo "Scan complete. Reports generated:"
echo "  - trivy-report.json"
echo "  - trivy-report.html"

