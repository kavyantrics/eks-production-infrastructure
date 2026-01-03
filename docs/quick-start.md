# Quick Start Guide

## Overview

This guide provides a step-by-step process to set up and deploy the complete Kubernetes infrastructure with Terraform, EKS, Jenkins, and code analysis tools.

## Prerequisites

Before starting, ensure you have:

- AWS CLI configured with appropriate credentials
- Terraform >= 1.0 installed
- kubectl installed
- Docker installed
- Jenkins instance (or use provided Docker Compose setup)
- Git installed

## Step 1: Infrastructure Setup (Terraform)

### 1.1 Configure Backend (Optional but Recommended)

Edit `terraform/environments/<env>/backend.tf`:
```hcl
terraform {
  backend "s3" {
    bucket         = "your-terraform-state-bucket"
    key            = "<env>/terraform.tfstate"
    region         = "us-west-2"
    encrypt        = true
    dynamodb_table = "terraform-state-lock"
  }
}
```

### 1.2 Deploy Infrastructure

For each environment (dev, staging, prod):

```bash
# Navigate to environment directory
cd terraform/environments/dev

# Initialize Terraform
terraform init

# Review changes
terraform plan

# Apply changes
terraform apply
```

Or use the helper script:
```bash
./scripts/terraform-apply.sh dev
```

### 1.3 Get Cluster Information

After deployment, note the outputs:
- Cluster endpoint
- Cluster name
- ECR repository URL

## Step 2: Configure kubectl

### 2.1 Set up kubectl for each cluster

```bash
./scripts/setup-kubectl.sh <cluster-name> <region> <environment>
```

Example:
```bash
./scripts/setup-kubectl.sh dev-eks-cluster us-west-2 dev
```

### 2.2 Verify Access

```bash
kubectl get nodes
kubectl get namespaces
```

## Step 3: Install Kubernetes Add-ons

### 3.1 AWS Load Balancer Controller

```bash
# Install using Helm
helm repo add eks https://aws.github.io/eks-charts
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=<cluster-name> \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller
```

### 3.2 Cluster Autoscaler

```bash
# Apply Cluster Autoscaler manifest
kubectl apply -f https://raw.githubusercontent.com/kubernetes/autoscaler/master/cluster-autoscaler/cloudprovider/aws/examples/cluster-autoscaler-autodiscover.yaml

# Edit deployment to set cluster name
kubectl edit deployment cluster-autoscaler -n kube-system
```

## Step 4: Set up Jenkins

### 4.1 Start Jenkins with Docker Compose

```bash
cd jenkins
docker-compose up -d
```

### 4.2 Initial Jenkins Setup

1. Access Jenkins at `http://localhost:8080`
2. Get initial admin password:
   ```bash
   docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
   ```
3. Install suggested plugins
4. Create admin user

### 4.3 Configure Jenkins

1. **Install Required Plugins**:
   - Go to Manage Jenkins → Manage Plugins
   - Install plugins from `jenkins/plugins.txt`

2. **Configure Credentials**:
   - AWS Credentials (for ECR access)
   - Kubernetes Config (for cluster access)
   - SonarQube Token
   - Git Credentials

3. **Configure Tools**:
   - SonarQube Scanner
   - Docker
   - kubectl

4. **Set up SonarQube**:
   - SonarQube should be running (from docker-compose)
   - Access at `http://localhost:9000`
   - Default credentials: admin/admin
   - Configure in Jenkins: Manage Jenkins → Configure System → SonarQube servers

### 4.4 Create Pipeline Job

1. New Item → Pipeline
2. Name: `multi-stage-deployment`
3. Pipeline → Definition: Pipeline script from SCM
4. SCM: Git
5. Repository URL: Your repository
6. Script Path: `jenkins/Jenkinsfile`

## Step 5: Configure Code Analysis

### 5.1 SonarQube

1. Access SonarQube at `http://localhost:9000`
2. Create a new project
3. Generate a token
4. Add token to Jenkins credentials

### 5.2 Trivy

Trivy is used via Docker in the pipeline. No separate setup needed.

### 5.3 Pre-commit Hooks (Optional)

```bash
pip install pre-commit
pre-commit install
```

## Step 6: Deploy Application

### 6.1 Build and Push Image

```bash
# Build Docker image
docker build -t <ecr-repo-url>:<tag> .

# Login to ECR
aws ecr get-login-password --region us-west-2 | \
  docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-west-2.amazonaws.com

# Push image
docker push <ecr-repo-url>:<tag>
```

### 6.2 Deploy to Kubernetes

Update image URL in Kubernetes manifests, then:

```bash
# Deploy to dev
kubectl apply -f kubernetes/dev/

# Deploy to staging
kubectl apply -f kubernetes/staging/

# Deploy to prod
kubectl apply -f kubernetes/prod/
```

Or use the helper script:
```bash
./scripts/deploy-app.sh dev v1.0.0
```

## Step 7: Verify Deployment

### 7.1 Check Pods

```bash
kubectl get pods -n dev
kubectl get pods -n staging
kubectl get pods -n prod
```

### 7.2 Check Services

```bash
kubectl get svc -n dev
kubectl get svc -n staging
kubectl get svc -n prod
```

### 7.3 Check Ingress

```bash
kubectl get ingress -n dev
kubectl get ingress -n staging
kubectl get ingress -n prod
```

## Step 8: Set up CI/CD Pipeline

### 8.1 Configure Webhooks

1. In your Git repository, add webhook:
   - URL: `http://<jenkins-url>/github-webhook/`
   - Events: Push, Pull Request

### 8.2 Test Pipeline

1. Push code to `develop` branch
2. Pipeline should trigger automatically
3. Monitor build progress in Jenkins
4. Verify deployment in dev environment

## Troubleshooting

### Terraform Issues

- **State Lock**: Wait or force unlock (careful!)
- **Provider Errors**: Update provider versions
- **Permission Errors**: Check IAM roles and policies

### Kubernetes Issues

- **Nodes Not Ready**: Check node group status in AWS console
- **Pods Pending**: Check resource quotas and node capacity
- **Image Pull Errors**: Verify ECR permissions

### Jenkins Issues

- **Build Failures**: Check console output
- **Plugin Errors**: Update plugins
- **Connection Issues**: Verify credentials and network

### Deployment Issues

- **Rollout Stuck**: Check pod events and logs
- **Health Check Failures**: Verify health endpoints
- **Service Not Accessible**: Check ingress and security groups

## Next Steps

1. Review detailed documentation:
   - [Terraform Setup](terraform-setup.md)
   - [EKS Setup](eks-setup.md)
   - [Jenkins Setup](jenkins-setup.md)
   - [Code Analysis](code-analysis.md)
   - [Multi-Stage Deployment](multi-stage-deployment.md)

2. Customize configurations for your needs

3. Set up monitoring and alerting

4. Configure backup and disaster recovery

5. Train team on processes and tools

## Support

For issues or questions:
- Check documentation in `docs/` directory
- Review logs and error messages
- Consult AWS and tool documentation
- Reach out to team for assistance

