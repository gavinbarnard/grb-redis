# Custom Redis Database Image with Ubuntu 24.04
FROM ubuntu:24.04

# Copy and run Redis installation script
COPY docker/redis-install.sh /tmp/redis-install.sh
RUN /tmp/redis-install.sh && rm /tmp/redis-install.sh

# Create data directory and ensure proper permissions for redis user
RUN mkdir -p /data && \
    mkdir -p /data/appendonlydir && \
    chown -R redis:redis /data

# Copy test suite into image (non-volume path) and set ownership
RUN mkdir -p /app/test
COPY test/ /app/test/
RUN chown -R redis:redis /app

# Switch to redis user
USER redis

# Set working directory to data directory
WORKDIR /data

# Expose Redis port
EXPOSE 6379

# Set data directory
VOLUME ["/data"]

# Default Redis configuration with persistence and Redis Stack modules
CMD ["redis-server", "--appendonly", "yes", "--dir", "/data", "--save", "900", "1", "--save", "300", "10", "--save", "60", "10000", "--protected-mode", "no", "--bind", "0.0.0.0", "--loadmodule", "/usr/lib/redis/modules/redisearch.so", "--loadmodule", "/usr/lib/redis/modules/rejson.so", "--loadmodule", "/usr/lib/redis/modules/redisbloom.so", "--loadmodule", "/usr/lib/redis/modules/redistimeseries.so"]