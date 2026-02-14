#!/bin/bash

# Test script for database build functionality

set -e

echo "Testing LogLift Database Build Process..."

# Test 1: Verify build script exists and is executable
if [ ! -x build.sh ]; then
    echo "❌ build.sh is not executable"
    exit 1
fi
echo "✅ build.sh is executable"

# Test 2: Verify Dockerfile exists
if [ ! -f Dockerfile ]; then
    echo "❌ Dockerfile not found"
    exit 1
fi
echo "✅ Dockerfile exists"

# Test 3: Check if docker is available
if ! command -v docker &> /dev/null; then
    echo "❌ Docker is not available"
    exit 1
fi
echo "✅ Docker is available"

# Test 4: Verify Kubernetes manifests have correct image references
echo "🔍 Checking Kubernetes manifest image references..."

# Check redis-master.yaml
if grep -q "localhost:32000/grb-redis/redis-ubuntu:8.2.1" k8s/redis-master.yaml; then
    echo "✅ redis-master.yaml has correct image reference"
else
    echo "❌ redis-master.yaml has incorrect image reference"
    exit 1
fi

# Check redis-replica.yaml
if grep -q "localhost:32000/grb-redis/redis-ubuntu:8.2.1" k8s/redis-replica.yaml; then
    echo "✅ redis-replica.yaml has correct image reference"
else
    echo "❌ redis-replica.yaml has incorrect image reference"
    exit 1
fi

# Test 5: Check ingester Redis manifest
if grep -q "localhost:32000/grb-redis/redis-ubuntu:8.2.1" ../ingester/k8s/redis.yaml; then
    echo "✅ ingester/k8s/redis.yaml has correct image reference"
else
    echo "❌ ingester/k8s/redis.yaml has incorrect image reference"
    exit 1
fi

# Test 6: Verify build script contains microk8s logic
if grep -q "microk8s" build.sh; then
    echo "✅ build.sh contains microk8s detection logic"
else
    echo "❌ build.sh missing microk8s detection logic"
    exit 1
fi

echo ""
echo "🎉 All tests passed! Build configuration is correct."
echo ""
echo "To build and deploy:"
echo "  1. Run ./build.sh to build the image"
echo "  2. For microk8s: Ensure 'microk8s enable registry' is run"
echo "  3. Deploy with ./deploy.sh or kubectl apply -f k8s/"