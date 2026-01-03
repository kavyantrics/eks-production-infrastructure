# Terraform Setup Documentation

## Overview

This document explains the Terraform infrastructure setup for provisioning AWS EKS clusters across multiple environments (dev, staging, production). Terraform is used as Infrastructure as Code (IaC) to manage, version, and automate the creation of cloud resources.

## Why Terraform?

### 1. **Infrastructure as Code (IaC)**
- **Version Control**: All infrastructure changes are tracked in Git, providing a complete audit trail
- **Reproducibility**: Identical environments can be created consistently across different stages
- **Collaboration**: Team members can review infrastructure changes through pull requests
- **Documentation**: The code itself serves as living documentation of the infrastructure

### 2. **State Management**
- Terraform maintains a state file that tracks the current state of infrastructure
- Enables incremental updates (only changed resources are modified)
- Prevents accidental resource deletion
- Supports remote state storage (S3 + DynamoDB) for team collaboration

### 3. **Multi-Environment Support**
- Same codebase can be used for dev, staging, and production
- Environment-specific values are managed through `.tfvars` files
- Reduces duplication and ensures consistency

### 4. **Cost Optimization**
- Can preview changes before applying (`terraform plan`)
- Supports resource tagging for cost allocation
- Enables infrastructure cleanup when not needed

## Architecture

```
terraform/
├── main.tf                    # Root module configuration
├── variables.tf               # Variable definitions
├── modules/
│   ├── vpc/                   # VPC module
│   │   ├── main.tf
│   │   └── variables.tf
│   └── eks/                   # EKS cluster module
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
└── environments/
    ├── dev/
    │   ├── main.tf
    │   ├── terraform.tfvars
    │   └── backend.tf
    ├── staging/
    │   ├── main.tf
    │   ├── terraform.tfvars
    │   └── backend.tf
    └── prod/
        ├── main.tf
        ├── terraform.tfvars
        └── backend.tf
```

## Key Components

### 1. VPC Module (`modules/vpc/`)

**Purpose**: Creates a secure, isolated network environment for the EKS cluster.

**Components**:
- **VPC**: Main virtual network with configurable CIDR block
- **Public Subnets**: For load balancers and NAT gateways (internet-facing)
- **Private Subnets**: For EKS nodes (no direct internet access)
- **Internet Gateway**: Enables internet access for public subnets
- **NAT Gateways**: Allows private subnets to access internet (outbound only)
- **Route Tables**: Routes traffic between subnets and gateways

**Why This Design?**
- **Security**: Nodes in private subnets are not directly accessible from the internet
- **High Availability**: Resources spread across multiple availability zones
- **Cost Optimization**: Single NAT gateway for non-prod environments
- **Scalability**: Subnet design supports future growth

### 2. EKS Module (`modules/eks/`)

**Purpose**: Provisions and configures the EKS cluster with all necessary components.

**Components**:

#### EKS Cluster
- Managed Kubernetes control plane by AWS
- Encrypted using KMS (for secrets)
- Comprehensive logging enabled (API, audit, authenticator, etc.)
- Public and private endpoint access

#### IAM Roles
- **Cluster Role**: Permissions for EKS control plane
- **Node Group Role**: Permissions for worker nodes
- **IRSA (IAM Roles for Service Accounts)**: OIDC provider for pod-level permissions

#### Node Groups
- Configurable instance types and sizes
- Support for both ON_DEMAND and SPOT instances
- Auto-scaling capabilities
- Custom labels and taints for workload scheduling

**Why These Features?**
- **Security**: Least privilege IAM roles, encrypted secrets
- **Observability**: Full audit logging for compliance
- **Cost**: SPOT instances for fault-tolerant workloads
- **Flexibility**: Multiple node groups for different workload types

### 3. Environment Configurations

Each environment (dev, staging, prod) has its own configuration:

#### Development (`environments/dev/`)
- **Smaller resources**: Cost-optimized for development
- **Single NAT gateway**: Reduces costs
- **Minimal logging**: Only essential logs
- **Smaller node groups**: 1-3 nodes

#### Staging (`environments/staging/`)
- **Medium resources**: Closer to production
- **Enhanced logging**: More comprehensive monitoring
- **Medium node groups**: 2-5 nodes

#### Production (`environments/prod/`)
- **Larger resources**: High availability and performance
- **Full logging**: Complete audit trail
- **Multiple node groups**: ON_DEMAND + SPOT for cost optimization
- **Higher node counts**: 3-10 nodes with auto-scaling

## How It Works

### 1. **Initialization**
```bash
cd terraform/environments/dev
terraform init
```
- Downloads required providers (AWS, Kubernetes, Helm)
- Initializes backend (S3 for state storage)
- Sets up modules

### 2. **Planning**
```bash
terraform plan
```
- Analyzes current state vs desired state
- Shows what will be created, modified, or destroyed
- Validates configuration syntax
- **No changes are made** - safe to run anytime

### 3. **Application**
```bash
terraform apply
```
- Creates/modifies infrastructure according to plan
- Requires confirmation (can be automated with `-auto-approve`)
- Updates state file upon success

### 4. **State Management**
- **Local State**: Default, stored in `terraform.tfstate`
- **Remote State (Recommended)**: Stored in S3 with DynamoDB locking
  - Prevents concurrent modifications
  - Enables team collaboration
  - Provides backup and versioning

## Security Best Practices

### 1. **Encryption**
- EKS secrets encrypted at rest using KMS
- ECR images encrypted
- VPC traffic can be encrypted (VPN/Direct Connect)

### 2. **Network Security**
- Private subnets for worker nodes
- Security groups with least privilege
- No direct internet access to nodes

### 3. **Access Control**
- IAM roles with minimal required permissions
- Separate roles for cluster and nodes
- IRSA for pod-level permissions

### 4. **Secrets Management**
- Never commit secrets to Git
- Use AWS Secrets Manager or Parameter Store
- Use Terraform variables with sensitive flag

## Cost Optimization

### 1. **Environment-Specific Sizing**
- Dev: Minimal resources
- Staging: Medium resources
- Prod: Full resources

### 2. **SPOT Instances**
- Use SPOT for fault-tolerant workloads
- Can save up to 90% compared to ON_DEMAND
- Configured with appropriate taints

### 3. **Auto-Scaling**
- Cluster autoscaler adjusts node count based on demand
- Prevents over-provisioning
- Scales down during low usage

### 4. **NAT Gateway Optimization**
- Single NAT gateway for dev/staging
- Multiple NAT gateways for production (HA)

## Troubleshooting

### Common Issues

1. **State Lock**
   - **Problem**: Another process is modifying infrastructure
   - **Solution**: Wait or force unlock (use with caution)

2. **Provider Version Mismatch**
   - **Problem**: Provider version incompatible
   - **Solution**: Update `required_providers` block

3. **Resource Already Exists**
   - **Problem**: Resource created outside Terraform
   - **Solution**: Import existing resource or remove from state

4. **Dependency Errors**
   - **Problem**: Resources created in wrong order
   - **Solution**: Check `depends_on` blocks

## Maintenance

### Regular Tasks
1. **Update Provider Versions**: Keep AWS provider updated
2. **Review State File**: Ensure it matches actual infrastructure
3. **Cost Review**: Monitor and optimize resource usage
4. **Security Audits**: Review IAM roles and security groups

### Upgrading Kubernetes Version
1. Update `kubernetes_version` in `.tfvars`
2. Run `terraform plan` to review changes
3. Apply during maintenance window
4. Verify cluster health after upgrade

## Best Practices

1. **Always use `terraform plan` before `apply`**
2. **Use remote state for production**
3. **Tag all resources for cost tracking**
4. **Review changes in pull requests**
5. **Test changes in dev first**
6. **Keep Terraform state files secure**
7. **Use workspaces for multiple environments (alternative approach)**
8. **Document all variables and outputs**

## Next Steps

After infrastructure is provisioned:
1. Configure `kubectl` to access the cluster
2. Install required add-ons (AWS Load Balancer Controller, Cluster Autoscaler)
3. Deploy applications using Kubernetes manifests
4. Set up monitoring and logging
5. Configure CI/CD pipelines

## References

- [Terraform AWS Provider Documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [Terraform Best Practices](https://www.terraform.io/docs/cloud/guides/recommended-practices/index.html)

