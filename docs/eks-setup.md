# EKS Setup Documentation

## Overview

Amazon Elastic Kubernetes Service (EKS) is a managed Kubernetes service that makes it easy to run Kubernetes on AWS. This document explains how our EKS clusters are configured, why specific choices were made, and how to manage them.

## Why EKS?

### 1. **Managed Control Plane**
- AWS manages the Kubernetes control plane (API server, etcd, scheduler, controller manager)
- High availability built-in (multi-AZ deployment)
- Automatic updates and patching
- No need to manage control plane infrastructure

### 2. **AWS Integration**
- Native integration with AWS services (IAM, VPC, ELB, ECR)
- IAM Roles for Service Accounts (IRSA) for fine-grained access control
- AWS Load Balancer Controller for ALB/NLB integration
- CloudWatch integration for logging and monitoring

### 3. **Security**
- Network isolation through VPC
- Encryption at rest for etcd
- Encryption in transit for API communication
- Compliance certifications (SOC, PCI, HIPAA)

### 4. **Scalability**
- Auto-scaling node groups
- Support for thousands of nodes
- Horizontal Pod Autoscaling (HPA)
- Cluster Autoscaler integration

## Architecture

```
┌─────────────────────────────────────────────────┐
│              EKS Control Plane                  │
│  (Managed by AWS - Multi-AZ, High Availability)│
└─────────────────────────────────────────────────┘
                      │
                      │ API Server
                      │
┌─────────────────────────────────────────────────┐
│              VPC (10.0.0.0/16)                  │
│                                                 │
│  ┌──────────────┐      ┌──────────────┐        │
│  │ Public Subnet│      │ Public Subnet│        │
│  │ (AZ-1)       │      │ (AZ-2)       │        │
│  │              │      │              │        │
│  │  NAT Gateway │      │  NAT Gateway │        │
│  │  Load Balancer│     │              │        │
│  └──────────────┘      └──────────────┘        │
│         │                      │                │
│  ┌──────────────┐      ┌──────────────┐        │
│  │Private Subnet│      │Private Subnet│        │
│  │ (AZ-1)       │      │ (AZ-2)       │        │
│  │              │      │              │        │
│  │ EKS Nodes    │      │ EKS Nodes    │        │
│  │ (Worker)     │      │ (Worker)     │        │
│  └──────────────┘      └──────────────┘        │
└─────────────────────────────────────────────────┘
```

## Key Components

### 1. Cluster Configuration

#### Kubernetes Version
- **Current**: 1.28
- **Why**: Latest stable version with security patches
- **Upgrade Strategy**: Test in dev → staging → prod

#### Endpoint Access
- **Public Access**: Enabled (with CIDR restrictions)
- **Private Access**: Enabled
- **Why**: 
  - Public for CI/CD and external tools
  - Private for internal applications
  - CIDR restrictions limit public access

#### Logging
- **Enabled Types**: API, Audit, Authenticator, Controller Manager, Scheduler
- **Why**: 
  - **API**: All API calls for debugging
  - **Audit**: Compliance and security auditing
  - **Authenticator**: Authentication events
  - **Controller Manager**: Control loop events
  - **Scheduler**: Pod scheduling decisions

#### Encryption
- **Secrets Encryption**: Enabled using KMS
- **Why**: 
  - Protects sensitive data (passwords, tokens, certificates)
  - Required for compliance (PCI-DSS, HIPAA)
  - Encryption at rest for etcd

### 2. Node Groups

#### Node Group Types

**ON_DEMAND Node Group**:
- **Purpose**: Critical workloads, stateful applications
- **Characteristics**: 
  - Guaranteed availability
  - No interruption risk
  - Higher cost
- **Use Cases**: Databases, critical services

**SPOT Node Group**:
- **Purpose**: Fault-tolerant, stateless workloads
- **Characteristics**:
  - Up to 90% cost savings
  - Can be interrupted (2-minute notice)
  - Tainted to prevent critical workloads
- **Use Cases**: Batch jobs, CI/CD runners, stateless APIs

#### Node Configuration

**Instance Types**:
- **Dev**: t3.medium (2 vCPU, 4GB RAM)
- **Staging**: t3.medium (2 vCPU, 4GB RAM)
- **Prod**: t3.large (2 vCPU, 8GB RAM) + SPOT mix

**Scaling**:
- **Min Size**: Minimum nodes always running
- **Desired Size**: Target number of nodes
- **Max Size**: Maximum nodes for auto-scaling
- **Auto-Scaling**: Enabled via Cluster Autoscaler

**Disk Size**:
- **Dev**: 20GB
- **Staging**: 30GB
- **Prod**: 50GB (ON_DEMAND), 30GB (SPOT)

### 3. IAM Roles and Permissions

#### Cluster Role
- **Purpose**: Permissions for EKS control plane
- **Policies**:
  - `AmazonEKSClusterPolicy`: Basic cluster operations
  - `AmazonEKSVPCResourceController`: VPC resource management

#### Node Group Role
- **Purpose**: Permissions for worker nodes
- **Policies**:
  - `AmazonEKSWorkerNodePolicy`: Node operations
  - `AmazonEKS_CNI_Policy`: Pod networking
  - `AmazonEC2ContainerRegistryReadOnly`: Pull images from ECR
  - Custom policy for Cluster Autoscaler

#### IRSA (IAM Roles for Service Accounts)
- **Purpose**: Grant AWS permissions to pods
- **How**: OIDC provider + ServiceAccount annotations
- **Benefits**:
  - No need for access keys
  - Fine-grained permissions
  - Automatic credential rotation

### 4. Networking

#### VPC Configuration
- **CIDR**: Environment-specific (10.0.0.0/16, 10.1.0.0/16, 10.2.0.0/16)
- **Subnets**: 
  - Public: For load balancers, NAT gateways
  - Private: For EKS nodes (no direct internet)

#### Security Groups
- **Cluster Security Group**: Controls API server access
- **Node Security Group**: Controls node-to-node communication
- **Rules**: Least privilege principle

#### CNI (Container Network Interface)
- **Plugin**: AWS VPC CNI
- **Features**:
  - Native VPC integration
  - Pods get VPC IP addresses
  - No overlay network overhead

## How It Works

### 1. Cluster Creation Flow

```
1. Terraform creates IAM roles
   ↓
2. VPC and networking resources created
   ↓
3. EKS cluster API server provisioned
   ↓
4. OIDC provider created for IRSA
   ↓
5. Node groups created and joined to cluster
   ↓
6. Cluster ready for workloads
```

### 2. Node Group Lifecycle

```
1. Node group created with desired capacity
   ↓
2. EC2 instances launched in private subnets
   ↓
3. Nodes register with cluster
   ↓
4. kubelet starts and joins cluster
   ↓
5. Nodes become ready for scheduling
   ↓
6. Cluster Autoscaler monitors and adjusts
```

### 3. Pod Scheduling

```
1. Pod created via Deployment/StatefulSet
   ↓
2. Scheduler evaluates node availability
   ↓
3. Considers:
   - Resource requests/limits
   - Node labels/taints
   - Affinity/anti-affinity rules
   ↓
4. Pod assigned to node
   ↓
5. kubelet pulls image and starts container
```

## Security Features

### 1. Network Security
- **Private Subnets**: Nodes not directly accessible from internet
- **Security Groups**: Restrict traffic to necessary ports
- **Network Policies**: Kubernetes network policies (if enabled)

### 2. Access Control
- **IAM Integration**: AWS IAM for authentication
- **RBAC**: Kubernetes Role-Based Access Control
- **IRSA**: Pod-level AWS permissions

### 3. Encryption
- **In Transit**: TLS for API communication
- **At Rest**: KMS encryption for secrets
- **Container Images**: ECR encryption

### 4. Compliance
- **Audit Logging**: All API calls logged
- **CloudTrail**: AWS API calls tracked
- **Compliance**: SOC, PCI, HIPAA certified

## Monitoring and Observability

### 1. CloudWatch Logs
- Control plane logs automatically sent to CloudWatch
- Log groups: `/aws/eks/<cluster-name>/cluster`
- Retention: Configurable (7-365 days)

### 2. Metrics
- Node metrics: CPU, memory, disk, network
- Pod metrics: Resource usage, restarts
- Cluster metrics: Node count, pod count

### 3. Alarms
- Node health: Unhealthy nodes
- Pod status: Crash loops, restarts
- Resource usage: CPU, memory thresholds

## Cost Optimization

### 1. Instance Selection
- **Right-sizing**: Match instance to workload needs
- **SPOT Instances**: Use for fault-tolerant workloads
- **Reserved Instances**: For predictable workloads

### 2. Auto-Scaling
- **Cluster Autoscaler**: Adjusts node count
- **HPA**: Adjusts pod replicas
- **VPA**: Adjusts resource requests (experimental)

### 3. Resource Management
- **Resource Requests/Limits**: Prevent over-provisioning
- **Namespace Quotas**: Limit resource usage per namespace
- **Pod Disruption Budgets**: Control rolling updates

## Troubleshooting

### Common Issues

1. **Nodes Not Joining Cluster**
   - Check IAM role permissions
   - Verify security group rules
   - Check node group status in AWS console

2. **Pods Stuck in Pending**
   - Check resource availability
   - Verify node taints/tolerations
   - Check affinity rules

3. **Image Pull Errors**
   - Verify ECR permissions
   - Check image exists and is accessible
   - Verify network connectivity

4. **API Server Timeouts**
   - Check security group rules
   - Verify endpoint access configuration
   - Check CloudWatch logs

## Best Practices

1. **Use Multiple Node Groups**: Separate workloads by type
2. **Enable Cluster Autoscaler**: Automatic scaling
3. **Use IRSA**: Avoid access keys in pods
4. **Enable All Logging**: For debugging and compliance
5. **Use Resource Quotas**: Prevent resource exhaustion
6. **Regular Updates**: Keep Kubernetes version current
7. **Monitor Costs**: Use Cost Explorer and tags
8. **Backup etcd**: For disaster recovery (AWS handles this)

## Upgrading

### Cluster Version Upgrade
1. Review release notes and breaking changes
2. Test upgrade in dev environment
3. Backup critical workloads
4. Upgrade control plane (AWS managed)
5. Upgrade node groups (rolling update)
6. Verify cluster health

### Node Group Updates
1. Create new node group with updated AMI
2. Drain old nodes (move pods)
3. Delete old node group
4. Verify all pods running on new nodes

## Next Steps

After EKS cluster is ready:
1. Configure `kubectl` access
2. Install add-ons (AWS Load Balancer Controller, Cluster Autoscaler)
3. Create namespaces for environments
4. Deploy applications
5. Set up monitoring and alerting
6. Configure backup and disaster recovery

## References

- [AWS EKS Documentation](https://docs.aws.amazon.com/eks/)
- [EKS Best Practices Guide](https://aws.github.io/aws-eks-best-practices/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [EKS Workshop](https://www.eksworkshop.com/)

