#!/bin/bash

# Build script for GRB-Redis Database Image

set -e

# Registry configuration - supports environment variable or defaults to localhost:32000
REGISTRY="${REGISTRY:-localhost:32000}"
echo "Detecting registry..."
HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://$REGISTRY/v2/_catalog" 2>/dev/null || echo "000")
HTTPS_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "https://$REGISTRY/v2/_catalog" 2>/dev/null || echo "000")
echo "----------"
echo "http:$HTTP_STATUS https:$HTTPS_STATUS"
echo "----------"

echo "Building GRB-Redis Database Image..."

# Build the custom Redis image
# Support optional cache control via NO_CACHE environment variable
if [ "${NO_CACHE:-false}" = "true" ]; then
    echo "Building database with --no-cache option..."
    docker buildx build --no-cache -t grb-redis/redis-ubuntu:8.2.1 -f docker/Dockerfile .
else
    echo "Building database with cache enabled for faster builds..."
    docker buildx build -t grb-redis/redis-ubuntu:8.2.1 -f docker/Dockerfile .
fi

echo "Database image built successfully!"
echo "Image: grb-redis/redis-ubuntu:8.2.1"

# Optionally tag as latest
docker tag grb-redis/redis-ubuntu:8.2.1 grb-redis/redis-ubuntu:latest

echo "Tagged as latest"

    if [ "$HTTP_STATUS" -eq 200 ]; then
	REGISTRY_URL="http://$REGISTRY"
    elif [ "$HTTPS_STATUS" -eq 200 ]; then
	REGISTRY_URL="https://$REGISTRY"
    else
        echo "⚠️  registry is not reachable."
        echo "   If you are using microk8s Enable it with: microk8s enable registry"
        echo "   Then re-run this script to push to local registry."
    fi
    if [ -n $REGISTRY_URL ]; then
	echo "Registry at ${REGISTRY_URL} is responding with a good status (200 OK)." 
        echo "registry is enabled, pushing to registry..."
        
        # Tag for registry 
        docker tag grb-redis/redis-ubuntu:8.2.1 $REGISTRY/grb-redis/redis-ubuntu:8.2.1
        docker tag grb-redis/redis-ubuntu:8.2.1 $REGISTRY/grb-redis/redis-ubuntu:latest
        
        # Push to registry
        echo "Pushing grb-redis/redis-ubuntu:8.2.1 to registry..."
        docker push $REGISTRY/grb-redis/redis-ubuntu:8.2.1
        
        echo "Pushing grb-redis/redis-ubuntu:latest to registry..."
        docker push $REGISTRY/grb-redis/redis-ubuntu:latest
        
        echo ""
        echo "✅ Images successfully pushed to registry!"
        echo "   - $REGISTRY/grb-redis/redis-ubuntu:8.2.1"
        echo "   - $REGISTRY/grb-redis/redis-ubuntu:latest"
        echo ""
        echo "Note: Kubernetes manifests should reference ${REGISTRY}/grb-redis/redis-ubuntu:8.2.1"

    fi
