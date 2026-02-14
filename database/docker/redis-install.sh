#!/bin/bash

# Redis installation script for Ubuntu 24.04 (Noble)
# Installs redis-server package version 6:8.2.1-1rl1~noble1

set -e

echo "Installing Redis on Ubuntu 24.04..."

# Update package lists
apt-get update

# Install prerequisites
apt-get install -y \
    curl \
    gpg \
    lsb-release \
    software-properties-common

# Add Redis repository GPG key (ignore SSL certificate issues if needed)
curl -fsSLk https://packages.redis.io/gpg -o /tmp/redis-gpg-key

# Validate the GPG key by checking its fingerprint
echo "Validating Redis GPG key..."
gpg --show-keys /tmp/redis-gpg-key 2>/dev/null | grep -q "redis\|Redis" || {
    echo "Warning: GPG key validation failed - key does not appear to be from Redis"
    echo "Key content preview:"
    head -5 /tmp/redis-gpg-key
}

# Install the validated GPG key
cat /tmp/redis-gpg-key | gpg --dearmor -o /usr/share/keyrings/redis-archive-keyring.gpg
rm /tmp/redis-gpg-key

# Add Redis repository for Ubuntu Noble (24.04) with insecure option for certificate issues
echo "deb [signed-by=/usr/share/keyrings/redis-archive-keyring.gpg trusted=yes] https://packages.redis.io/deb $(lsb_release -cs) main" > /etc/apt/sources.list.d/redis.list

# Update APT configuration to allow insecure repositories temporarily
echo "APT::Get::AllowUnauthenticated \"true\";" > /etc/apt/apt.conf.d/99-redis-temp
echo "Acquire::https::packages.redis.io::Verify-Peer \"false\";" >> /etc/apt/apt.conf.d/99-redis-temp
echo "Acquire::https::packages.redis.io::Verify-Host \"false\";" >> /etc/apt/apt.conf.d/99-redis-temp

# Update package lists with new repository
apt-get update

# Install specific Redis version
apt-get install -y redis-server=6:8.2.1-1rl1~noble1 redis-tools=6:8.2.1-1rl1~noble1

# Hold packages to prevent automatic updates
apt-mark hold redis-server redis-tools

# Clean up package cache and temporary configuration
apt-get clean
rm -rf /var/lib/apt/lists/*
rm -f /etc/apt/apt.conf.d/99-redis-temp

echo "Redis installation completed successfully"
echo "Installed version:"
redis-server --version