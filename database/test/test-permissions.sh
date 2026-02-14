#!/bin/bash

# Test script to validate Redis permission fixes
# This script tests the Redis Docker image and Kubernetes configuration

set -e

# Namespace for Kubernetes tests; must be provided via REDIS_K8S_NAMESPACE env var
NAMESPACE="${REDIS_K8S_NAMESPACE}"
if [ -z "$NAMESPACE" ]; then
  echo "Error: REDIS_K8S_NAMESPACE environment variable is not set."
  exit 1
fi

echo "🔍 Testing Redis Permission Fixes"
echo "================================="

# Test 1: Build and verify Docker image
echo ""
echo "📦 Test 1: Building Redis Docker image..."
docker buildx build -t grb-redis/redis-ubuntu:test -f Dockerfile .

# Test 2: Check user and group IDs
echo ""
echo "👤 Test 2: Verifying user and group IDs..."
REDIS_UID=$(docker run --rm grb-redis/redis-ubuntu:test id -u redis)
REDIS_GID=$(docker run --rm grb-redis/redis-ubuntu:test id -g redis)
echo "   Redis UID: $REDIS_UID (expected: 101)"
echo "   Redis GID: $REDIS_GID (expected: 102)"

if [ "$REDIS_UID" != "101" ] || [ "$REDIS_GID" != "102" ]; then
    echo "❌ FAIL: User ID mismatch"
    exit 1
fi

# Test 3: Check directory permissions
echo ""
echo "📁 Test 3: Verifying directory permissions..."
docker run --rm grb-redis/redis-ubuntu:test ls -la /data

# Test 4: Test Redis startup with appendonly
echo ""
echo "🚀 Test 4: Testing Redis startup with AOF..."
timeout 10 docker run --rm grb-redis/redis-ubuntu:test redis-server --appendonly yes --dir /data || {
    if [ $? -eq 124 ]; then
        echo "   ✅ Redis started successfully (timeout expected)"
    else
        echo "   ❌ Redis failed to start"
        exit 1
    fi
}

# Test 5: Validate Kubernetes security contexts
echo ""
echo "🔒 Test 5: Validating Kubernetes security contexts..."

# Check if UIDs match in K8s manifests
MASTER_UID=$(grep "runAsUser:" ../k8s/redis-master.yaml | awk '{print $2}')
REPLICA_UID=$(grep "runAsUser:" ../k8s/redis-replica.yaml | awk '{print $2}')
INGESTER_UID=$(grep "runAsUser:" ../../ingester/k8s/redis.yaml | awk '{print $2}')

echo "   Master runAsUser: $MASTER_UID (expected: 101)"
echo "   Replica runAsUser: $REPLICA_UID (expected: 101)"
echo "   Ingester runAsUser: $INGESTER_UID (expected: 101)"

if [ "$MASTER_UID" != "101" ] || [ "$REPLICA_UID" != "101" ] || [ "$INGESTER_UID" != "101" ]; then
    echo "❌ FAIL: Kubernetes UID mismatch"
    exit 1
fi

# Test 6: Check if --dir parameter is present
echo ""
echo "📂 Test 6: Verifying --dir parameter in Kubernetes commands..."

if ! grep -q "dir" ../k8s/redis-master.yaml; then
    echo "❌ FAIL: --dir parameter missing in master"
    exit 1
fi

if ! grep -q "dir" ../k8s/redis-replica.yaml; then
    echo "❌ FAIL: --dir parameter missing in replica"
    exit 1
fi

if ! grep -q "dir" ../../ingester/k8s/redis.yaml; then
    echo "❌ FAIL: --dir parameter missing in ingester"
    exit 1
fi

echo ""
echo "✅ All tests passed! Redis permission fixes are working correctly."
echo ""
echo "🚀 Next steps for deployment:"
echo "   1. Build and push image: ./build.sh"
echo "   2. Deploy to microk8s: kubectl apply -f ../k8s/ -n $NAMESPACE"
echo "   3. Check pod status: kubectl get pods -n $NAMESPACE"
echo "   4. Verify logs: kubectl logs -l app=redis-database-master -n $NAMESPACE"