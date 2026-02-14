#!/bin/bash

# Test Redis modules loading in database Redis
# This script tests all required Redis Stack modules are properly loaded

set -e
ROOTDIR=$(dirname "$BASH_SOURCE")
cd "$ROOTDIR"
cd ..
echo "Redis Modules Loading Test - Database Redis"
echo "==========================================="

# Build the database image
echo "Building database Redis image..."
./build.sh

# Run temporary Redis container to test module loading
echo "Starting test Redis container..."
CONTAINER_ID=$(docker run -d --rm grb-redis/redis-ubuntu:8.2.1)

# Wait for Redis to start
echo "Waiting for Redis to start..."
sleep 5

# Test module list
echo "Testing MODULE LIST command..."
docker exec $CONTAINER_ID redis-cli MODULE LIST > /tmp/redis_modules.txt

# Verify expected modules are loaded
echo "Verifying required modules..."

EXPECTED_MODULES=("timeseries" "ReJSON" "search" "bf")
MISSING_MODULES=()

for module in "${EXPECTED_MODULES[@]}"; do
    if ! grep -q "$module" /tmp/redis_modules.txt; then
        MISSING_MODULES+=("$module")
    else
        echo "✓ $module module loaded"
    fi
done

# Test JSON operations
echo "Testing JSON.SET command..."
if docker exec $CONTAINER_ID redis-cli JSON.SET test_key '$' '{"name":"test","value":123}' | grep -q "OK"; then
    echo "✓ JSON.SET working"
else
    echo "✗ JSON.SET failed"
    MISSING_MODULES+=("JSON.SET")
fi

echo "Testing JSON.GET command..."
if docker exec $CONTAINER_ID redis-cli JSON.GET test_key '$' | grep -q "test"; then
    echo "✓ JSON.GET working"
else
    echo "✗ JSON.GET failed"
    MISSING_MODULES+=("JSON.GET")
fi

# Test search operations
echo "Testing FT.CREATE command..."
if docker exec $CONTAINER_ID redis-cli FT.CREATE test_index ON JSON PREFIX 1 test: SCHEMA $.name AS name TEXT | grep -q "OK"; then
    echo "✓ FT.CREATE working"
else
    echo "✗ FT.CREATE failed"
    MISSING_MODULES+=("FT.CREATE")
fi

echo "Testing FT._LIST command..."
if docker exec $CONTAINER_ID redis-cli FT._LIST | grep -q "test_index"; then
    echo "✓ FT._LIST working"
else
    echo "✗ FT._LIST failed"
    MISSING_MODULES+=("FT._LIST")
fi

# Cleanup
echo "Cleaning up test container..."
docker stop $CONTAINER_ID

# Final results
echo ""
echo "Test Results:"
echo "============"

if [ ${#MISSING_MODULES[@]} -eq 0 ]; then
    echo "🎉 All Redis modules and operations working correctly!"
    echo ""
    echo "Loaded modules:"
    cat /tmp/redis_modules.txt
    exit 0
else
    echo "❌ Some modules or operations failed:"
    for missing in "${MISSING_MODULES[@]}"; do
        echo "  - $missing"
    done
    echo ""
    echo "Current module list:"
    cat /tmp/redis_modules.txt
    exit 1
fi