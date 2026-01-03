# Kubernetes Multi-Stage EKS Infrastructure with Terraform, Jenkins, and Code Analysis

This project provides a production-grade Kubernetes infrastructure setup using:
- **Terraform** for Infrastructure as Code
- **AWS EKS** for managed Kubernetes clusters
- **Jenkins** for CI/CD pipelines
- **Code Analysis Tools** for quality assurance
- **Multi-stage environments** (Development, Staging, Production)

## Project Structure

```
k8s/
├── terraform/              # Terraform infrastructure code
│   ├── environments/       # Environment-specific configurations
│   ├── modules/            # Reusable Terraform modules
│   └── main.tf            # Main Terraform configuration
├── jenkins/               # Jenkins pipeline configurations
│   ├── pipelines/         # Multi-stage pipeline definitions
│   └── jenkinsfile        # Main Jenkinsfile
├── kubernetes/            # Kubernetes manifests
│   ├── dev/               # Development environment manifests
│   ├── staging/           # Staging environment manifests
│   └── prod/              # Production environment manifests
├── scripts/               # Utility scripts
└── docs/                  # Detailed documentation
    ├── terraform-setup.md
    ├── eks-setup.md
    ├── jenkins-setup.md
    ├── code-analysis.md
    └── multi-stage-deployment.md
```

## Quick Start

1. **Architecture Overview**: See `docs/architecture-overview.md` for complete system overview
2. **Infrastructure Setup**: See `docs/terraform-setup.md`
3. **EKS Configuration**: See `docs/eks-setup.md`
4. **Jenkins Setup**: See `docs/jenkins-setup.md`
5. **Code Analysis**: See `docs/code-analysis.md`
6. **Deployment**: See `docs/multi-stage-deployment.md`
7. **Production Setup**: See `docs/production-grade-setup.md`
8. **Security**: See `docs/security.md`
9. **Monitoring**: See `docs/monitoring-logging.md`

## Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.0
- kubectl installed
- Jenkins instance (or use provided Docker setup)
- Docker installed
- Make (optional, for using Makefile commands)

## Quick Setup

1. **Clone the repository**
   ```bash
   git clone https://github.com/your-username/k8s.git
   cd k8s
   ```

2. **Configure Terraform variables**
   ```bash
   # Copy example files and update with your values
   cp terraform/environments/dev/terraform.tfvars.example terraform/environments/dev/terraform.tfvars
   # Edit terraform.tfvars with your configuration
   ```

3. **Initialize and validate**
   ```bash
   make terraform-init
   make terraform-validate
   ```

4. **Setup development environment**
   ```bash
   make dev-setup
   ```

## Available Commands

Use the `Makefile` for common tasks:

```bash
make help                 # Show all available commands
make terraform-init        # Initialize Terraform for all environments
make terraform-validate    # Validate Terraform configurations
make terraform-plan       # Plan changes (requires ENV=dev|staging|prod)
make terraform-apply      # Apply changes (requires ENV=dev|staging|prod)
make kubectl-validate     # Validate Kubernetes manifests
make deploy               # Deploy application (requires ENV and TAG)
make security-scan        # Run security scans
make clean                # Clean temporary files
```

## CI/CD

This repository includes GitHub Actions workflows for:

- **Terraform Validation**: Validates and lints Terraform code
- **Kubernetes Validation**: Validates Kubernetes manifests
- **Linting**: Checks code quality and detects secrets
- **Security Scanning**: Automated security checks

Workflows run automatically on push and pull requests.

## Documentation

Each component has detailed documentation explaining:
- **How** it works
- **Why** it's configured this way
- **Best practices** and production considerations

### Available Documentation

0. **[Architecture Overview](docs/architecture-overview.md)** - Complete System Architecture
   - System components and how they work together
   - Data flow and deployment processes
   - Technology stack summary
   - Getting started guide

1. **[Terraform Setup](docs/terraform-setup.md)** - Infrastructure as Code with Terraform
   - Why Terraform for IaC
   - Architecture and modules
   - Multi-environment setup
   - Security and cost optimization

2. **[EKS Setup](docs/eks-setup.md)** - Amazon Elastic Kubernetes Service
   - Why EKS for managed Kubernetes
   - Cluster configuration
   - Node groups and networking
   - Security and monitoring

3. **[Jenkins Setup](docs/jenkins-setup.md)** - CI/CD Pipeline Configuration
   - Why Jenkins for automation
   - Pipeline stages and workflows
   - Multi-stage deployments
   - Security considerations

4. **[Code Analysis](docs/code-analysis.md)** - Quality and Security Scanning
   - SonarQube for code quality
   - Trivy for vulnerability scanning
   - OWASP Dependency Check
   - Pre-commit hooks

5. **[Multi-Stage Deployment](docs/multi-stage-deployment.md)** - Environment Strategy
   - Development, Staging, Production
   - Deployment strategies
   - Quality gates
   - Rollback procedures

6. **[Production-Grade Setup](docs/production-grade-setup.md)** - Production Best Practices
   - High availability
   - Security hardening
   - Monitoring and observability
   - Disaster recovery

7. **[Monitoring & Logging](docs/monitoring-logging.md)** - Observability Stack
   - Prometheus and Grafana
   - CloudWatch integration
   - Logging with Fluent Bit
   - Alerting and dashboards

8. **[Security](docs/security.md)** - Security Architecture
   - Defense in depth
   - Network security
   - Secrets management
   - Compliance and auditing

## Contributing

We welcome contributions! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## Security

If you discover a security vulnerability, please see [SECURITY.md](SECURITY.md) for reporting instructions.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Features

✅ **Infrastructure as Code** - Complete Terraform setup for multi-environment deployments  
✅ **Production-Ready** - Security best practices, high availability, monitoring  
✅ **CI/CD Pipelines** - Jenkins pipelines with automated testing and deployment  
✅ **Security Scanning** - Trivy, OWASP Dependency Check, SonarQube integration  
✅ **Multi-Environment** - Separate configurations for dev, staging, and production  
✅ **Automated Validation** - GitHub Actions for continuous validation  
✅ **Comprehensive Documentation** - Detailed guides for all components  
✅ **Pre-commit Hooks** - Automated code quality checks  
✅ **Makefile** - Easy-to-use commands for common tasks  

