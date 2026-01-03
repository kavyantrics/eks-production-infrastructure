# Security Documentation

## Overview

This document explains the comprehensive security strategy for the production Kubernetes environment. It covers defense in depth, compliance, access control, encryption, and security best practices.

## Why Security is Critical

### 1. **Protect Data**
- Customer data protection
- Regulatory compliance (GDPR, HIPAA, PCI-DSS)
- Intellectual property protection
- Business reputation

### 2. **Prevent Breaches**
- Reduce attack surface
- Detect and respond to threats
- Minimize impact of incidents
- Maintain service availability

### 3. **Compliance**
- Meet regulatory requirements
- Pass security audits
- Maintain certifications
- Legal obligations

### 4. **Trust**
- Customer confidence
- Business continuity
- Partner relationships
- Market reputation

## Security Architecture

```
┌─────────────────────────────────────────────────────────────┐
│              Defense in Depth Layers                        │
│                                                             │
│  Layer 1: Network Security                                  │
│  ├─ VPC Isolation                                           │
│  ├─ Security Groups                                         │
│  ├─ Network Policies                                        │
│  └─ WAF (Web Application Firewall)                          │
│                                                             │
│  Layer 2: Cluster Security                                  │
│  ├─ Pod Security Standards                                  │
│  ├─ RBAC (Role-Based Access Control)                        │
│  ├─ Admission Controllers                                   │
│  └─ Secrets Encryption (KMS)                               │
│                                                             │
│  Layer 3: Application Security                              │
│  ├─ Image Scanning                                          │
│  ├─ Runtime Security                                        │
│  ├─ Secrets Management                                      │
│  └─ Security Contexts                                       │
│                                                             │
│  Layer 4: Monitoring & Detection                             │
│  ├─ Audit Logging                                           │
│  ├─ Security Scanning                                       │
│  ├─ Threat Detection                                        │
│  └─ Incident Response                                       │
└─────────────────────────────────────────────────────────────┘
```

## Network Security

### 1. VPC Configuration

**Why**: Isolate workloads from public internet

**Implementation**:
- Private subnets for worker nodes
- Public subnets only for load balancers
- NAT gateways for outbound internet
- No direct internet access to nodes

**Benefits**:
- Reduced attack surface
- Network isolation
- Compliance requirements
- Cost optimization

### 2. Security Groups

**Why**: Control traffic at instance level

**Best Practices**:
- Least privilege principle
- Specific port and protocol rules
- Source IP restrictions
- Regular reviews and audits

**Example**:
```hcl
# EKS Cluster Security Group
resource "aws_security_group" "cluster" {
  name        = "${var.cluster_name}-cluster-sg"
  description = "Security group for EKS cluster"
  vpc_id      = var.vpc_id

  # Allow HTTPS from specific CIDR
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.public_access_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
```

### 3. Network Policies

**Why**: Zero-trust networking within cluster

**Implementation**:
- Default deny all traffic
- Explicit allow rules
- Namespace isolation
- Pod-to-pod communication control

**Example**:
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: deny-all
  namespace: prod
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress

---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-app-to-db
  namespace: prod
spec:
  podSelector:
    matchLabels:
      app: sample-app
  policyTypes:
  - Egress
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: database
    ports:
    - protocol: TCP
      port: 5432
```

**Why Network Policies?**
- Micro-segmentation
- Defense in depth
- Compliance requirements
- Zero-trust architecture

### 4. Web Application Firewall (WAF)

**Why**: Protect against web attacks

**Protection Against**:
- SQL injection
- Cross-site scripting (XSS)
- Rate limiting
- Geographic restrictions

**Implementation**:
- AWS WAF on Application Load Balancer
- Managed rule sets
- Custom rules
- Logging and monitoring

## Cluster Security

### 1. Pod Security Standards

**Why**: Enforce security policies at pod level

**Standards**:
- **Privileged**: No restrictions (not recommended)
- **Baseline**: Minimal restrictions
- **Restricted**: Maximum restrictions (recommended for prod)

**Restricted Policy Requirements**:
```yaml
# Enforced at namespace level
apiVersion: v1
kind: Namespace
metadata:
  name: prod
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
```

**Restricted Policy Rules**:
- ✅ Run as non-root user
- ✅ No privilege escalation
- ✅ Read-only root filesystem
- ✅ Drop all capabilities
- ✅ No host namespaces
- ✅ No host volumes

### 2. Security Contexts

**Why**: Apply security settings to pods and containers

**Example**:
```yaml
securityContext:
  # Pod-level
  runAsNonRoot: true
  runAsUser: 1000
  fsGroup: 2000
  seccompProfile:
    type: RuntimeDefault
  
  # Container-level
  containers:
  - name: app
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      capabilities:
        drop:
        - ALL
```

### 3. RBAC (Role-Based Access Control)

**Why**: Least privilege access to Kubernetes resources

**Best Practices**:
- Use ServiceAccounts for pods
- Create roles with minimal permissions
- Use RoleBindings (namespace-scoped) when possible
- Regular audits of permissions
- Principle of least privilege

**Example**:
```yaml
# ServiceAccount
apiVersion: v1
kind: ServiceAccount
metadata:
  name: app-service-account
  namespace: prod

---
# Role (namespace-scoped)
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: app-role
  namespace: prod
rules:
- apiGroups: [""]
  resources: ["pods", "configmaps"]
  verbs: ["get", "list"]
- apiGroups: ["apps"]
  resources: ["deployments"]
  verbs: ["get", "list", "watch"]

---
# RoleBinding
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: app-role-binding
  namespace: prod
subjects:
- kind: ServiceAccount
  name: app-service-account
  namespace: prod
roleRef:
  kind: Role
  name: app-role
  apiGroup: rbac.authorization.k8s.io
```

### 4. IRSA (IAM Roles for Service Accounts)

**Why**: Grant AWS permissions to pods without access keys

**How It Works**:
1. OIDC provider created for EKS cluster
2. IAM role with required permissions
3. ServiceAccount annotated with IAM role ARN
4. Pod uses ServiceAccount
5. Pod automatically gets AWS credentials

**Example**:
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: app-service-account
  namespace: prod
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::ACCOUNT:role/app-role
```

**Benefits**:
- No access keys in pods
- Fine-grained permissions
- Automatic credential rotation
- Audit trail via CloudTrail

### 5. Admission Controllers

**Why**: Validate and mutate resources before creation

**Key Controllers**:
- **PodSecurityPolicy** (deprecated, use Pod Security Standards)
- **ValidatingAdmissionWebhook**: Custom validation
- **MutatingAdmissionWebhook**: Custom mutation
- **ResourceQuota**: Enforce resource limits
- **LimitRange**: Set default resource constraints

**Use Cases**:
- Enforce security policies
- Validate resource requests
- Inject sidecars
- Add labels/annotations

## Secrets Management

### 1. Kubernetes Secrets

**Why**: Store sensitive data

**Best Practices**:
- Encrypt at rest (KMS)
- Use ServiceAccounts
- Rotate regularly
- Never commit to Git

**Limitations**:
- Base64 encoded (not encrypted)
- Visible to users with access
- No automatic rotation
- Limited integration

### 2. AWS Secrets Manager

**Why**: Centralized secrets management

**Features**:
- Automatic rotation
- Encryption at rest (KMS)
- Fine-grained access control
- Audit logging
- Integration with applications

**Integration**:
- Use IRSA for pod access
- Secrets Manager CSI driver
- SDK integration in applications

**Example**:
```yaml
# Secrets Manager CSI Driver
apiVersion: secrets-store.csi.x-k8s.io/v1
kind: SecretProviderClass
metadata:
  name: app-secrets
  namespace: prod
spec:
  provider: aws
  parameters:
    objects: |
      - objectName: "app/database/password"
        objectType: "secretsmanager"
```

### 3. AWS Systems Manager Parameter Store

**Why**: Store configuration and secrets

**Use Cases**:
- Application configuration
- Database connection strings
- API keys
- Feature flags

**Benefits**:
- Hierarchical organization
- Versioning
- Encryption support
- Cost-effective

## Image Security

### 1. Image Scanning

**Why**: Detect vulnerabilities in container images

**Tools**:
- **Trivy**: Open-source scanner
- **Aqua Security**: Commercial scanner
- **AWS ECR Scanning**: Native AWS scanning
- **Snyk**: Dependency scanning

**Process**:
1. Scan during build (CI/CD)
2. Scan before deployment
3. Regular scans of production images
4. Block deployment on critical vulnerabilities

**Configuration**:
```yaml
# ECR Image Scanning
resource "aws_ecr_repository" "app" {
  name                 = "sample-app"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}
```

### 2. Base Image Security

**Best Practices**:
- Use minimal base images (Alpine, Distroless)
- Regularly update base images
- Use official images from trusted sources
- Scan base images before use
- Pin image versions

**Example**:
```dockerfile
# Good: Minimal, official, pinned version
FROM alpine:3.18

# Bad: Large, unofficial, latest tag
FROM some-random-image:latest
```

### 3. Image Signing

**Why**: Verify image integrity and authenticity

**Tools**:
- **Notary**: Docker content trust
- **Cosign**: Sigstore signing
- **AWS Signer**: AWS-native signing

**Process**:
1. Sign images during build
2. Verify signatures before deployment
3. Reject unsigned images
4. Maintain signing keys securely

## Runtime Security

### 1. Falco

**Purpose**: Runtime threat detection

**What It Does**:
- Monitors system calls
- Detects anomalous behavior
- Alerts on security events
- Compliance monitoring

**Detection Examples**:
- Shell execution in containers
- Unauthorized file access
- Network anomalies
- Privilege escalation attempts

**Why Falco?**
- CNCF project
- Real-time detection
- Extensive rule set
- Kubernetes-native

### 2. AppArmor / SELinux

**Purpose**: Mandatory access control

**What It Does**:
- Restricts container capabilities
- Limits system calls
- Enforces security policies
- Defense in depth

**Use Cases**:
- Restrict file access
- Limit network access
- Prevent privilege escalation
- Compliance requirements

## Compliance

### 1. Audit Logging

**Why**: Track all access and changes

**What to Log**:
- All API calls
- Authentication attempts
- Authorization decisions
- Configuration changes
- Resource access

**Configuration**:
```hcl
# EKS Cluster Logging
enabled_cluster_log_types = [
  "api",              # API server logs
  "audit",            # Audit logs
  "authenticator",    # Authentication logs
  "controllerManager", # Controller logs
  "scheduler"         # Scheduler logs
]
```

**Retention**:
- Configurable (1 day to never expire)
- Compliance requirements (1-7 years)
- Cost considerations
- Legal obligations

### 2. Compliance Standards

#### SOC 2
- Security controls
- Availability controls
- Processing integrity
- Confidentiality
- Privacy

#### PCI-DSS
- Payment card data protection
- Network segmentation
- Access controls
- Encryption requirements
- Regular audits

#### HIPAA
- Healthcare data protection
- Access controls
- Audit logging
- Encryption requirements
- Business associate agreements

#### GDPR
- Data privacy
- Right to be forgotten
- Data portability
- Consent management
- Breach notification

## Security Best Practices

### 1. Defense in Depth

**Layers**:
1. Network security (VPC, Security Groups)
2. Cluster security (RBAC, Pod Security)
3. Application security (Image scanning, Runtime)
4. Monitoring (Audit logs, Threat detection)

### 2. Least Privilege

**Principles**:
- Grant minimum required permissions
- Regular access reviews
- Use ServiceAccounts
- Separate roles for different functions

### 3. Regular Updates

**What to Update**:
- Kubernetes version
- Base images
- Dependencies
- Security patches
- Tools and plugins

**Process**:
- Test updates in dev first
- Staged rollout (dev → staging → prod)
- Monitor after updates
- Rollback plan ready

### 4. Security Scanning

**When to Scan**:
- During development (pre-commit)
- During CI/CD (build)
- Before deployment
- Regularly in production
- After updates

### 5. Incident Response

**Process**:
1. **Detection**: Identify security event
2. **Containment**: Isolate affected systems
3. **Eradication**: Remove threat
4. **Recovery**: Restore services
5. **Lessons Learned**: Post-incident review

**Preparation**:
- Incident response plan
- Runbooks
- Contact information
- Communication plan
- Regular drills

## Security Checklist

### Infrastructure
- [ ] VPC with private subnets
- [ ] Security groups configured
- [ ] Network policies enabled
- [ ] WAF configured (if applicable)
- [ ] Encryption at rest (KMS)
- [ ] Encryption in transit (TLS)

### Cluster
- [ ] Pod Security Standards enforced
- [ ] RBAC configured
- [ ] IRSA for AWS access
- [ ] Admission controllers enabled
- [ ] Audit logging enabled
- [ ] Secrets encrypted

### Applications
- [ ] Images scanned
- [ ] Security contexts configured
- [ ] Non-root user
- [ ] Read-only filesystem
- [ ] Capabilities dropped
- [ ] Secrets managed securely

### Monitoring
- [ ] Audit logs enabled
- [ ] Security scanning automated
- [ ] Threat detection configured
- [ ] Alerts configured
- [ ] Incident response plan

## Next Steps

1. **Security Audit**: Review current setup
2. **Implement Missing Controls**: Add network policies, etc.
3. **Enable Monitoring**: Set up security scanning
4. **Create Runbooks**: Document security procedures
5. **Train Team**: Security awareness training
6. **Regular Reviews**: Quarterly security reviews

## References

- [Kubernetes Security Best Practices](https://kubernetes.io/docs/concepts/security/)
- [CNCF Security Whitepaper](https://github.com/cncf/tag-security)
- [AWS EKS Security Best Practices](https://aws.github.io/aws-eks-best-practices/security/)
- [CIS Kubernetes Benchmark](https://www.cisecurity.org/benchmark/kubernetes)
- [OWASP Kubernetes Security](https://owasp.org/www-project-kubernetes-top-ten/)

