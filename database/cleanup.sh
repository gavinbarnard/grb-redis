#!/bin/bash

# Kubernetes cleanup script for Redis Database

set -e

# Registry configuration - supports environment variable or defaults to localhost:32000
REGISTRY="${REGISTRY:-localhost:32000}"
# Namespace for cleanup; can be provided via REDIS_K8S_NAMESPACE or fall back to existing NAMESPACE env var
NAMESPACE="${REDIS_K8S_NAMESPACE:-${NAMESPACE}}"
export NAMESPACE
if [ -z "$NAMESPACE" ]; then
  echo "Error: REDIS_K8S_NAMESPACE environment variable is not set and NAMESPACE is empty."
  exit 1
fi

echo "Cleaning up Redis Database from Kubernetes..."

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
    echo "Warning: Namespace '$NAMESPACE' does not exist. Nothing to clean up."
    exit 0
fi

# Function to safely delete resources
safe_delete() {
    local resource_type="$1"
    local resource_name="$2"
    local namespace="$3"
    
    if kubectl get "$resource_type" "$resource_name" -n "$namespace" &> /dev/null; then
        echo "Deleting $resource_type/$resource_name..."
        kubectl delete "$resource_type" "$resource_name" -n "$namespace"
    else
        echo "Resource $resource_type/$resource_name not found, skipping..."
    fi
}

echo "Removing Redis Database components..."

# Delete HPAs first to avoid scaling conflicts
safe_delete "hpa" "redis-database-replica-hpa" "$NAMESPACE"

# Delete Network Policies
echo "Removing network policies..."
safe_delete "networkpolicy" "redis-database-master-policy" "$NAMESPACE"
safe_delete "networkpolicy" "redis-database-replica-policy" "$NAMESPACE" 
safe_delete "networkpolicy" "pickup-database-access-policy" "$NAMESPACE"

# Delete Deployments (this will also delete pods)
safe_delete "deployment" "redis-database-replica" "$NAMESPACE"
safe_delete "deployment" "redis-database-master" "$NAMESPACE"

# Delete Services
safe_delete "service" "redis-database-replica-service" "$NAMESPACE"
safe_delete "service" "redis-database-master-service" "$NAMESPACE"

# Delete ConfigMaps
safe_delete "configmap" "redis-database-config" "$NAMESPACE"
safe_delete "configmap" "redis-replica-config" "$NAMESPACE"
safe_delete "configmap" "redis-master-config" "$NAMESPACE"

# Delete PVCs (this will delete persistent data)
echo ""
echo "WARNING: The following operation will delete persistent database data!"
read -p "Do you want to delete persistent volumes (PVCs)? [y/N]: " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    safe_delete "pvc" "redis-master-pvc" "$NAMESPACE"
    echo "Persistent volumes deleted."
else
    echo "Persistent volumes preserved."
fi

echo ""
echo "Redis Database cleanup completed!"
echo ""
echo "Remaining resources in $NAMESPACE namespace:"
kubectl get all -n "$NAMESPACE" 2>/dev/null || echo "No resources found or namespace empty"
echo ""
echo "To remove the entire namespace (if empty), run:"
echo "  kubectl delete namespace $NAMESPACE"