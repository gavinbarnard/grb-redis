# LogLift Database - Scalable Redis Search JSON Database

The LogLift Database component provides a scalable Redis Stack deployment with search and JSON functionality for processed events. It implements a master-replica architecture optimized for high availability and performance.

## Architecture

### Master-Replica Setup
- **Master Node**: Single writeable Redis Stack instance for pickup services
- **Read Replicas**: Auto-scaling read-only Redis Stack instances for frontend queries
- **Technology**: Redis Stack 8.2 with enhanced RediSearch and RedisJSON modules

### Network Access Control
- **Pickup Service**: Read/write access to master node only
- **Frontend Service**: Read-only access to replica nodes only
- **Network Policies**: Kubernetes NetworkPolicies enforce access restrictions

## Features

- **Redis Stack Modules**:
  - RediSearch: Full-text search capabilities
  - RedisJSON: Native JSON document storage and querying
- **Auto-scaling**: Read replicas scale 2-10 instances based on CPU/memory load
- **High Availability**: Master persistence with AOF and RDB snapshots
- **Security**: Network policies, non-root containers, security contexts
- **Monitoring**: Health checks and readiness probes

## Deployment Instructions

### Prerequisites

1. **Kubernetes Cluster**: Active cluster with kubectl configured
2. **Namespace**: LogLift namespace must exist (created by ingester deployment)
3. **Storage**: Default storage class for persistent volumes
4. **Resources**: Sufficient cluster resources for master and replicas
5. **Custom Redis Image**: Built and available in local registry (see Building section)

### Building the Custom Redis Image

Before deployment, you must build the custom Redis Ubuntu image:

```bash
# Navigate to database directory
cd database

# Build and push to microk8s local registry (if available)
./build.sh
```

**For microk8s environments:**
- Ensure the registry addon is enabled: `microk8s enable registry`
- The build script automatically detects microk8s and pushes to `localhost:32000`
- Kubernetes manifests reference `localhost:32000/grb-redis/redis-ubuntu:8.2.1`

**For other Kubernetes environments:**
- Build the image locally with `./build.sh`
- Manually tag and push to your registry:
  ```bash
  docker tag grb-redis/redis-ubuntu:8.2.1 your-registry.com/grb-redis/redis-ubuntu:8.2.1
  docker push your-registry.com/grb-redis/redis-ubuntu:8.2.1
  ```
- Update the image references in `k8s/redis-master.yaml` and `k8s/redis-replica.yaml`

### Quick Deployment

```bash
# Navigate to database directory
cd database

# Deploy the complete database stack
./deploy.sh

# Cleanup database components
./cleanup.sh
```

### Manual Deployment

```bash
# Ensure namespace exists
kubectl get namespace grb-redis

# Deploy master Redis Stack instance
kubectl apply -f k8s/redis-master.yaml

# Wait for master to be ready
kubectl wait --for=condition=available --timeout=300s deployment/redis-database-master -n grb-redis

# Deploy replica Redis Stack instances
kubectl apply -f k8s/redis-replica.yaml

# Wait for replicas to be ready
kubectl wait --for=condition=available --timeout=300s deployment/redis-database-replica -n grb-redis

# Apply network access policies
kubectl apply -f k8s/network-policies.yaml
```

### Verification

```bash
# Check deployment status
kubectl get pods -n grb-redis -l tier=database

# Verify services
kubectl get services -n grb-redis | grep redis-database

# Check auto-scaling status
kubectl get hpa redis-database-replica-hpa -n grb-redis

# Test master connectivity (for pickup services)
kubectl run redis-test --rm -it --image=ubuntu:24.04 -n grb-redis -- \
  sh -c 'apt-get update && apt-get install -y redis-tools && redis-cli -h redis-database-master-service -p 6379 ping'

# Test replica connectivity (for frontend services)
kubectl run redis-test --rm -it --image=ubuntu:24.04 -n grb-redis -- \
  sh -c 'apt-get update && apt-get install -y redis-tools && redis-cli -h redis-database-replica-service -p 6379 ping'
```

## Configuration

### Environment Variables for Services

#### Pickup Service Configuration
```yaml
env:
- name: DATABASE_MASTER_HOST
  value: "redis-database-master-service"
- name: DATABASE_MASTER_PORT
  value: "6379"
```

#### Frontend Service Configuration
```yaml
env:
- name: DATABASE_REPLICA_HOST
  value: "redis-database-replica-service"
- name: DATABASE_REPLICA_PORT
  value: "6379"
```

### Resource Requirements

#### Master Node
- **CPU**: 250m request, 1000m limit
- **Memory**: 512Mi request, 2Gi limit
- **Storage**: 50Gi persistent volume

#### Replica Nodes
- **CPU**: 150m request, 500m limit
- **Memory**: 256Mi request, 1Gi limit
- **Auto-scaling**: 2-10 replicas based on 60% CPU, 70% memory

### Scaling Behavior

#### Horizontal Pod Autoscaler (HPA)
- **Scale Up**: 50% increase every 30 seconds (max 2 pods per cycle)
- **Scale Down**: 25% decrease every 60 seconds with 5-minute stabilization
- **Metrics**: CPU utilization (60%) and memory utilization (70%)

## Network Architecture

### Service Endpoints

| Service | Endpoint | Access | Purpose |
|---------|----------|--------|---------|
| Master | `redis-database-master-service:6379` | Pickup (R/W) | Write operations, data ingestion |
| Replicas | `redis-database-replica-service:6379` | Frontend (R) | Read queries, search operations |

### Network Policies

1. **Master Access**: Only pickup services can read/write to master
2. **Replica Access**: Only frontend services can read from replicas
3. **Replication**: Replicas can connect to master for data synchronization
4. **DNS**: All services can resolve DNS for service discovery

## Monitoring and Maintenance

### Health Checks
- **Liveness Probe**: Redis PING command every 10 seconds
- **Readiness Probe**: Redis PING command every 5 seconds

### Logging
```bash
# View master logs
kubectl logs -f deployment/redis-database-master -n grb-redis

# View replica logs
kubectl logs -f deployment/redis-database-replica -n grb-redis
```

### Scaling Operations
```bash
# Manual scaling of replicas
kubectl scale deployment redis-database-replica --replicas=5 -n grb-redis

# View current scaling status
kubectl describe hpa redis-database-replica-hpa -n grb-redis
```

## Troubleshooting

### Common Issues

1. **Master Not Ready**
   ```bash
   kubectl describe pod -l app=redis-database-master -n grb-redis
   kubectl logs -l app=redis-database-master -n grb-redis
   ```

2. **Replica Sync Issues**
   ```bash
   kubectl exec -it deployment/redis-database-replica -n grb-redis -- redis-cli info replication
   ```

3. **Network Policy Issues**
   ```bash
   kubectl describe networkpolicy -n grb-redis
   ```

4. **Storage Issues**
   ```bash
   kubectl describe pvc redis-master-pvc -n grb-redis
   ```

### Performance Tuning

1. **Memory Settings**: Adjust `maxmemory-policy` in ConfigMaps
2. **Persistence**: Modify save intervals for performance vs. durability
3. **Replication**: Configure `replica-lazy-flush` for large datasets

## Integration with Other Components

### Pickup Service Integration
- Connect to master service for write operations
- Use RedisJSON for structured data storage
- Create RediSearch indexes for searchable fields

### Frontend Service Integration
- Connect to replica service for read operations
- Use RediSearch for full-text search queries
- Leverage read replicas for load distribution

## Security

- **Non-root containers**: All Redis instances run as user 999
- **Network isolation**: Kubernetes NetworkPolicies enforce access control
- **Security contexts**: Dropped capabilities and privilege escalation prevention
- **Data encryption**: Configure TLS for production deployments (optional)
