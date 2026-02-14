# Redis Permission Fix - Deployment Guide

## Problem Summary

The Redis pod was experiencing `CrashLoopBackOff` in microk8s with the error:
```
Can't open or create append-only dir appendonlydir: Permission denied
```

## Root Cause

1. **UID Mismatch**: Kubernetes `securityContext` used `runAsUser: 999` but Docker image created redis user with UID 101
2. **Missing Directory Configuration**: Redis wasn't explicitly told to use `/data` directory for AOF files
3. **Incorrect fsGroup**: Volume permissions weren't properly set for the redis group

## Fixes Applied

### 1. Docker Image Changes (`database/Dockerfile`)
- Pre-create `/data/appendonlydir` with correct ownership
- Add `WORKDIR /data` to set proper working directory
- Add `--dir /data` parameter to Redis command to ensure AOF files go to correct location

### 2. Kubernetes Security Context Updates
**Files**: `database/k8s/redis-master.yaml`, `database/k8s/redis-replica.yaml`, `ingester/k8s/redis.yaml`
- Changed `runAsUser` from 999 to 101 (actual Redis user ID)
- Changed `runAsGroup` from 999 to 102 (actual Redis group ID)
- Changed `fsGroup` from 999 to 102 for proper volume permissions

### 3. Redis Command Parameters
**All Kubernetes manifests now include**:
```yaml
command:
  - redis-server
  - --appendonly
  - "yes"
  - --dir
  - "/data"
  # ... other parameters
```

### 4. Build Script Enhancement (`database/build.sh`)
- Support `REGISTRY` environment variable for custom registry endpoints
- Maintains backward compatibility with `localhost:32000` default

## Deployment Instructions

### For microk8s environments:

1. **Enable required addons**:
   ```bash
   microk8s enable registry host-storage
   ```

2. **Build and push the image**:
   ```bash
   cd database
   ./build.sh
   ```

3. **Deploy the database components**:
   ```bash
   kubectl apply -f k8s/
   ```

4. **Verify deployment**:
   ```bash
   # Check pod status
   kubectl get pods -n grb-redis
   
   # Check Redis master logs (should not show permission errors)
   kubectl logs -l app=redis-database-master -n grb-redis
   ```

### For custom registry environments:

1. **Set registry endpoint**:
   ```bash
   export REGISTRY=your-registry.com:5000
   ```

2. **Build and push**:
   ```bash
   cd database
   ./build.sh
   ```

3. **Update image references in manifests** (if not using localhost:32000):
   ```bash
   # Update image references in k8s/*.yaml files
   sed -i 's|localhost:32000|your-registry.com:5000|g' k8s/*.yaml
   ```

## Validation

Run the test script to verify all fixes:
```bash
cd database
./test-permissions.sh
```

## Expected Results

After applying these fixes:
- ✅ Redis pods should start successfully
- ✅ No "Permission denied" errors in logs
- ✅ AOF files created in `/data` directory
- ✅ Persistent volume properly mounted and accessible

## Security Context Summary

| Component | runAsUser | runAsGroup | fsGroup |
|-----------|-----------|------------|---------|
| Redis Master | 101 | 102 | 102 |
| Redis Replica | 101 | 102 | 102 |
| Ingester Redis | 101 | 102 | 102 |

These values match the actual Redis user created by the Redis installation script in the Docker image.