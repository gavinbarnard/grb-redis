# Database Architecture Overview

## Network Flow Diagram

```
┌─────────────────┐    Write/Read     ┌──────────────────────┐
│  Pickup Service │ ───────────────▶ │ Redis Master         │
│ (Future)        │                   │ (redis-stack 8.2)    │
└─────────────────┘                   │ + Enhanced RediSearch │
                                      │ + Enhanced RedisJSON  │
                                      └──────────────────────┘
                                               │ Replication
                                               ▼
┌─────────────────┐    Read Only      ┌──────────────────────┐
│Frontend Service │ ───────────────▶ │ Redis Replicas       │
│ (Future)        │                   │ (2-10 instances)     │
└─────────────────┘                   │ + Enhanced RediSearch │
                                      │ + Enhanced RedisJSON  │
                                      │ Auto-scaling HPA     │
                                      └──────────────────────┘
```

## Services and Access

| Component | Service Endpoint | Access Type | Purpose |
|-----------|------------------|-------------|---------|
| **Pickup** | `redis-database-master-service:6379` | Read/Write | Data ingestion and processing |
| **Frontend** | `redis-database-replica-service:6379` | Read-Only | Search queries and visualization |

## Auto-Scaling Configuration

### Read Replicas (HPA)
- **Min Replicas**: 2
- **Max Replicas**: 10  
- **Scale Up**: 50% increase on 60% CPU or 70% memory
- **Scale Down**: 25% decrease with 5-minute stabilization

## Security & Network Policies

- ✅ **Network Isolation**: Kubernetes NetworkPolicies enforce access restrictions
- ✅ **Master Protection**: Only pickup services can access master for writes
- ✅ **Replica Access**: Only frontend services can access replicas for reads
- ✅ **Non-root Containers**: All Redis instances run as user 999
- ✅ **Security Contexts**: Dropped capabilities and privilege escalation prevention

## Storage & Persistence

- **Master Storage**: 50Gi persistent volume with AOF + RDB snapshots
- **Replicas**: No persistent storage (data synced from master)
- **Modules**: RediSearch and RedisJSON loaded for advanced functionality

## Deployment Validation

All Kubernetes manifests have been validated for:
- ✅ YAML syntax correctness
- ✅ Namespace consistency (`grb-redis`)
- ✅ Service naming patterns
- ✅ Network policy label references
- ✅ Resource allocation and limits
- ✅ Health check configurations