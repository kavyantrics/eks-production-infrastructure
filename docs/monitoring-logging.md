# Monitoring and Logging Documentation

## Overview

This document explains the monitoring and logging architecture for the production Kubernetes environment. It covers metrics collection, log aggregation, alerting, and observability best practices.

## Why Monitoring and Logging?

### 1. **Visibility**
- Understand system behavior
- Identify performance bottlenecks
- Track resource utilization
- Monitor business metrics

### 2. **Reliability**
- Detect issues before they impact users
- Automatic alerting on anomalies
- Proactive problem resolution
- Service level objective (SLO) tracking

### 3. **Debugging**
- Root cause analysis
- Request tracing across services
- Historical data for investigation
- Performance profiling

### 4. **Compliance**
- Audit trails
- Security event logging
- Compliance reporting
- Data retention requirements

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│              Kubernetes Cluster (EKS)                       │
│                                                             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │   Pods       │  │   Pods       │  │   Pods       │     │
│  │  (Apps)      │  │  (Apps)      │  │  (Apps)      │     │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘     │
│         │                 │                 │              │
│         └─────────────────┼─────────────────┘              │
│                           │                                │
│  ┌─────────────────────────────────────────────────────┐  │
│  │         Fluent Bit (DaemonSet)                       │  │
│  │         - Collects logs from all pods                 │  │
│  │         - Parses and enriches logs                   │  │
│  └───────────────────────┬─────────────────────────────┘  │
│                          │                                  │
│  ┌─────────────────────────────────────────────────────┐  │
│  │         Prometheus (StatefulSet)                    │  │
│  │         - Scrapes metrics from pods                 │  │
│  │         - Stores time-series data                   │  │
│  └───────────────────────┬─────────────────────────────┘  │
│                          │                                  │
│  ┌─────────────────────────────────────────────────────┐  │
│  │         Metrics Server                              │  │
│  │         - Kubernetes resource metrics                │  │
│  └─────────────────────────────────────────────────────┘  │
└───────────────────────────┬───────────────────────────────┘
                            │
        ┌───────────────────┼───────────────────┐
        │                   │                   │
   ┌────▼────┐        ┌─────▼─────┐      ┌─────▼─────┐
   │CloudWatch│        │Prometheus │      │ Grafana   │
   │  Logs    │        │  Server   │      │Dashboard  │
   └─────────┘        └───────────┘      └───────────┘
        │                   │                   │
   ┌────▼────┐        ┌─────▼─────┐      ┌─────▼─────┐
   │CloudWatch│        │ Alertmanager│    │  X-Ray    │
   │  Metrics │        │  (Alerts)  │    │ (Tracing) │
   └─────────┘        └───────────┘      └───────────┘
```

## Metrics Collection

### 1. Prometheus

**Purpose**: Metrics collection and storage

**What It Does**:
- Scrapes metrics from applications and infrastructure
- Stores time-series data
- Provides query language (PromQL)
- Integrates with Alertmanager

**Key Metrics Collected**:

#### Application Metrics
- **Request Rate**: Requests per second
- **Error Rate**: Percentage of failed requests
- **Latency**: P50, P95, P99 response times
- **Throughput**: Bytes per second

#### Infrastructure Metrics
- **CPU Usage**: Per pod, node, namespace
- **Memory Usage**: Per pod, node, namespace
- **Disk I/O**: Read/write operations
- **Network I/O**: Bytes in/out

#### Kubernetes Metrics
- **Pod Status**: Running, pending, failed
- **Node Status**: Ready, not ready
- **Deployment Status**: Available, unavailable replicas
- **Resource Quotas**: Usage vs limits

**Installation**:
```bash
# Using Helm
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm install prometheus prometheus-community/kube-prometheus-stack
```

**Configuration**:
```yaml
# ServiceMonitor for custom metrics
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: app-metrics
  namespace: prod
spec:
  selector:
    matchLabels:
      app: sample-app
  endpoints:
  - port: metrics
    path: /metrics
    interval: 30s
```

**Why Prometheus?**
- Industry standard
- Powerful query language
- Long-term storage options
- Extensive ecosystem
- CNCF graduated project

### 2. Metrics Server

**Purpose**: Kubernetes resource metrics API

**What It Does**:
- Collects CPU and memory usage from nodes
- Provides metrics for HPA and VPA
- Lightweight and efficient
- Required for auto-scaling

**Installation**:
```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

**Why Metrics Server?**
- Required for HPA
- Lightweight
- Official Kubernetes component
- Low overhead

### 3. CloudWatch Metrics

**Purpose**: AWS-native metrics

**What It Does**:
- Collects AWS service metrics
- EKS cluster metrics
- Node group metrics
- Custom application metrics

**Key Metrics**:
- EKS cluster health
- Node group capacity
- Load balancer metrics
- ECR image pull metrics

**Integration**:
- CloudWatch Container Insights
- CloudWatch Logs Insights
- CloudWatch Alarms

**Why CloudWatch?**
- Native AWS integration
- No additional infrastructure
- Integrated billing
- AWS service metrics

## Logging

### 1. Fluent Bit

**Purpose**: Log collection and forwarding

**What It Does**:
- Collects logs from all pods
- Parses and enriches logs
- Forwards to CloudWatch Logs
- Lightweight and efficient

**Architecture**:
- Deployed as DaemonSet (one per node)
- Reads logs from `/var/log/containers`
- Parses JSON logs
- Adds Kubernetes metadata

**Configuration**:
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: fluent-bit-config
  namespace: kube-system
data:
  fluent-bit.conf: |
    [SERVICE]
        Flush         1
        Log_Level     info
        Daemon        off

    [INPUT]
        Name              tail
        Path              /var/log/containers/*.log
        Parser            docker
        Tag               kube.*
        Refresh_Interval  5

    [FILTER]
        Name                kubernetes
        Match               kube.*
        Kube_URL            https://kubernetes.default.svc:443
        Kube_CA_File        /var/run/secrets/kubernetes.io/serviceaccount/ca.crt
        Kube_Token_File     /var/run/secrets/kubernetes.io/serviceaccount/token
        Kube_Tag_Prefix     kube.var.log.containers.
        Merge_Log           On
        Keep_Log            Off
        K8S-Logging.Parser  On
        K8S-Logging.Exclude Off

    [OUTPUT]
        Name                cloudwatch_logs
        Match               *
        region              us-west-2
        log_group_name      /aws/eks/cluster-name
        log_stream_prefix    fluent-bit-
        auto_create_group   On
```

**Why Fluent Bit?**
- Lightweight (low resource usage)
- Fast and efficient
- CloudWatch integration
- CNCF project

### 2. CloudWatch Logs

**Purpose**: Centralized log storage

**What It Does**:
- Stores logs from all sources
- Provides search and analysis
- Log retention policies
- Integration with other AWS services

**Log Groups**:
- `/aws/eks/<cluster-name>/cluster`: Control plane logs
- `/aws/eks/<cluster-name>/application`: Application logs
- `/aws/eks/<cluster-name>/system`: System logs

**Features**:
- Log Insights (query language)
- Metric filters
- Subscription filters
- Export to S3

**Retention**:
- Configurable (1 day to never expire)
- Cost optimization: Delete old logs
- Compliance: Retain as required

**Why CloudWatch Logs?**
- Native AWS integration
- Scalable
- Integrated with other AWS services
- Cost-effective

### 3. Structured Logging

**Best Practices**:

**JSON Format**:
```json
{
  "timestamp": "2024-01-15T10:30:00Z",
  "level": "INFO",
  "service": "sample-app",
  "trace_id": "abc123",
  "message": "Request processed",
  "method": "GET",
  "path": "/api/users",
  "status": 200,
  "duration_ms": 45
}
```

**Benefits**:
- Easy parsing
- Searchable fields
- Correlation IDs
- Rich metadata

**Implementation**:
- Use structured logging libraries
- Include correlation IDs
- Standardize log format
- Mask sensitive data

## Alerting

### 1. Alertmanager

**Purpose**: Alert routing and management

**What It Does**:
- Receives alerts from Prometheus
- Groups and deduplicates alerts
- Routes to different channels
- Implements silence and inhibition

**Alert Channels**:
- **PagerDuty**: Critical alerts (on-call)
- **Slack**: Team notifications
- **Email**: Non-urgent alerts
- **SMS**: Critical only

**Configuration**:
```yaml
# Alertmanager config
route:
  receiver: 'default'
  group_by: ['alertname', 'cluster', 'service']
  group_wait: 10s
  group_interval: 10s
  repeat_interval: 12h
  routes:
  - match:
      severity: critical
    receiver: 'pagerduty'
  - match:
      severity: warning
    receiver: 'slack'
```

**Why Alertmanager?**
- Industry standard
- Flexible routing
- Alert grouping
- Integration with Prometheus

### 2. CloudWatch Alarms

**Purpose**: AWS-native alerting

**What It Does**:
- Monitors CloudWatch metrics
- Triggers actions on thresholds
- Sends SNS notifications
- Integrates with Auto Scaling

**Key Alarms**:
- Node health
- Pod crash loops
- High error rates
- Resource exhaustion

**Configuration**:
```yaml
# CloudWatch Alarm example
- alarm_name: HighErrorRate
  metric_name: ErrorRate
  namespace: Kubernetes/Application
  statistic: Average
  period: 300
  evaluation_periods: 2
  threshold: 5.0
  comparison_operator: GreaterThanThreshold
```

**Why CloudWatch Alarms?**
- Native AWS integration
- No additional infrastructure
- Integrated with SNS
- Cost-effective

## Distributed Tracing

### 1. AWS X-Ray

**Purpose**: Request tracing across services

**What It Does**:
- Traces requests end-to-end
- Identifies performance bottlenecks
- Maps service dependencies
- Analyzes error patterns

**Integration**:
- X-Ray SDK in applications
- X-Ray daemon in cluster
- Service map visualization
- Trace analysis

**Why X-Ray?**
- Native AWS integration
- No additional infrastructure
- Service map visualization
- Integrated with other AWS services

### 2. Jaeger (Alternative)

**Purpose**: Open-source distributed tracing

**What It Does**:
- Similar to X-Ray
- Open-source alternative
- Self-hosted or managed
- Extensive features

**Why Jaeger?**
- Open-source
- Vendor-agnostic
- Extensive features
- CNCF project

## Dashboards

### 1. Grafana

**Purpose**: Metrics visualization

**What It Does**:
- Connects to Prometheus
- Creates custom dashboards
- Real-time visualization
- Alerting integration

**Key Dashboards**:
- **Cluster Overview**: Node health, pod status
- **Application Metrics**: Request rate, latency, errors
- **Infrastructure**: CPU, memory, disk, network
- **Business Metrics**: User actions, conversions

**Why Grafana?**
- Industry standard
- Extensive plugin ecosystem
- Beautiful visualizations
- Alerting support

### 2. CloudWatch Dashboards

**Purpose**: AWS-native dashboards

**What It Does**:
- Visualizes CloudWatch metrics
- Custom widgets
- Automated dashboards
- Cost-effective

**Why CloudWatch Dashboards?**
- Native AWS integration
- No additional infrastructure
- Integrated billing
- Easy setup

## Best Practices

### 1. Metrics

**DO**:
- ✅ Use standard metrics (Prometheus format)
- ✅ Include labels for filtering
- ✅ Set appropriate scrape intervals
- ✅ Monitor cardinality
- ✅ Use histograms for latency

**DON'T**:
- ❌ High cardinality labels
- ❌ Too frequent scraping
- ❌ Missing labels
- ❌ Inconsistent naming

### 2. Logging

**DO**:
- ✅ Structured logging (JSON)
- ✅ Include correlation IDs
- ✅ Appropriate log levels
- ✅ Mask sensitive data
- ✅ Consistent format

**DON'T**:
- ❌ Log sensitive information
- ❌ Excessive logging
- ❌ Inconsistent formats
- ❌ Missing context

### 3. Alerting

**DO**:
- ✅ Alert on symptoms, not causes
- ✅ Set appropriate thresholds
- ✅ Group related alerts
- ✅ Include runbook links
- ✅ Regular alert reviews

**DON'T**:
- ❌ Alert fatigue
- ❌ Too sensitive thresholds
- ❌ Missing context
- ❌ No runbooks

### 4. Performance

**DO**:
- ✅ Optimize scrape intervals
- ✅ Use sampling for high-volume
- ✅ Compress logs
- ✅ Set retention policies
- ✅ Monitor resource usage

**DON'T**:
- ❌ Too frequent scraping
- ❌ Unlimited retention
- ❌ High cardinality
- ❌ Missing resource limits

## Cost Optimization

### 1. Log Retention

**Strategies**:
- Short retention for dev (7 days)
- Medium for staging (30 days)
- Long for production (90-365 days)
- Archive to S3 for long-term

### 2. Metrics Storage

**Strategies**:
- Use remote storage for long-term
- Downsample old metrics
- Delete unused metrics
- Set retention policies

### 3. Sampling

**Strategies**:
- Sample high-volume traces
- Sample non-critical logs
- Full sampling for errors
- Adaptive sampling

## Troubleshooting

### Common Issues

1. **Missing Metrics**
   - Check ServiceMonitor configuration
   - Verify metrics endpoint
   - Check Prometheus targets
   - Review scrape config

2. **Missing Logs**
   - Check Fluent Bit pods
   - Verify log paths
   - Check CloudWatch permissions
   - Review log group configuration

3. **High Costs**
   - Review retention policies
   - Optimize log volume
   - Use sampling
   - Archive old data

4. **Alert Fatigue**
   - Review alert thresholds
   - Group related alerts
   - Use alert inhibition
   - Regular alert reviews

## Next Steps

1. **Install Components**: Prometheus, Grafana, Fluent Bit
2. **Configure Dashboards**: Create key dashboards
3. **Set Up Alerts**: Configure critical alerts
4. **Instrument Applications**: Add metrics and tracing
5. **Document Runbooks**: Create troubleshooting guides
6. **Regular Reviews**: Review metrics and alerts

## References

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [Fluent Bit Documentation](https://docs.fluentbit.io/)
- [AWS X-Ray Documentation](https://docs.aws.amazon.com/xray/)
- [CloudWatch Documentation](https://docs.aws.amazon.com/cloudwatch/)

