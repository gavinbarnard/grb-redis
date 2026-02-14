#!/bin/bash

# Kubernetes deployment script for Redis Database

set -e

# Registry configuration - supports environment variable or defaults to localhost:32000
REGISTRY="${REGISTRY:-localhost:32000}"

# Namespace for deployment; must be provided via REDIS_K8S_NAMESPACE env var
# Namespace for deployment; can be provided via REDIS_K8S_NAMESPACE or fall back to existing NAMESPACE env var
NAMESPACE="${REDIS_K8S_NAMESPACE:-${NAMESPACE}}"
export NAMESPACE
if [ -z "$NAMESPACE" ]; then
  echo "Error: REDIS_K8S_NAMESPACE environment variable is not set and NAMESPACE is empty."
  exit 1
fi

echo "Deploying Redis Database to Kubernetes..."
echo "Using registry: $REGISTRY"

echo "Using namespace: $NAMESPACE"

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo "Error: kubectl is not installed or not in PATH"
    exit 1
fi

# Check if we're connected to a cluster
if ! kubectl cluster-info &> /dev/null; then
    echo "Error: Not connected to a Kubernetes cluster"
    exit 1
fi

# Check if namespace exists
if ! kubectl get namespace "$NAMESPACE" &> /dev/null; then
    echo "Error: Namespace '$NAMESPACE' does not exist. Please create the namespace before deploying."
    exit 1
fi

# Deploy database components in order
echo "Deploying Redis Database Master..."
sed "s|localhost:32000|$REGISTRY|g" k8s/redis-master.yaml | envsubst | kubectl apply -n "$NAMESPACE" -f -

echo "Waiting for Redis Database Master to be ready..."
kubectl wait --for=condition=available --timeout=300s deployment/redis-database-master -n "$NAMESPACE"

echo "Deploying Redis Database Replicas..."
sed "s|localhost:32000|$REGISTRY|g" k8s/redis-replica.yaml | envsubst | kubectl apply -f -

echo "Waiting for Redis Database Replicas to be ready..."
kubectl wait --for=condition=available --timeout=300s deployment/redis-database-replica -n "$NAMESPACE"

echo "Using default open network policy from ingester deployment..."
echo "Note: Network policies are managed centrally by the ingester deployment"
echo "Skipping deployment of restrictive database network policies to use open policy"

echo "Getting database service information..."
kubectl get services -n "$NAMESPACE" | grep redis-database

echo ""
echo "Database deployment completed successfully!"
echo ""
echo "To check the status:"
echo "  kubectl get pods -n $NAMESPACE -l tier=database"
echo ""
echo "To view master logs:"
echo "  kubectl logs -f deployment/redis-database-master -n $NAMESPACE"
echo ""
echo "To view replica logs:"
echo "  kubectl logs -f deployment/redis-database-replica -n $NAMESPACE"
echo ""
echo "To check HPA status:"
echo "  kubectl get hpa redis-database-replica-hpa -n $NAMESPACE"
echo ""
echo "To test master connection (from pickup service):"
echo "  kubectl run redis-test --rm -it --image=ubuntu:24.04 -n $NAMESPACE -- sh -c 'apt-get update && apt-get install -y redis-tools && redis-cli -h redis-database-master-service -p 6379 ping'"
echo ""
echo "To test replica connection (from frontend service):"
echo "  kubectl run redis-test --rm -it --image=ubuntu:24.04 -n $NAMESPACE -- sh -c 'apt-get update && apt-get install -y redis-tools && redis-cli -h redis-database-replica-service -p 6379 ping'"
echo ""
echo "Database Services:"
echo "  Master (read/write): redis-database-master-service:6379"
echo "  Replicas (read-only): redis-database-replica-service:6379"
