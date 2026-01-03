#!/bin/bash

# OWASP Dependency Check Script
# Scans project dependencies for known vulnerabilities

set -e

PROJECT_DIR=${1:-.}
REPORT_FORMAT=${2:-HTML}
OUTPUT_DIR=${3:-./reports}

echo "Running OWASP Dependency Check..."
echo "Project directory: ${PROJECT_DIR}"
echo "Report format: ${REPORT_FORMAT}"
echo "Output directory: ${OUTPUT_DIR}"

# Create output directory
mkdir -p ${OUTPUT_DIR}

# Run dependency check
dependency-check.sh \
    --project "K8s EKS Multi-Stage" \
    --scan ${PROJECT_DIR} \
    --format ${REPORT_FORMAT} \
    --out ${OUTPUT_DIR} \
    --enableExperimental \
    --failOnCVSS 7

echo "Dependency check complete. Report saved to: ${OUTPUT_DIR}"

