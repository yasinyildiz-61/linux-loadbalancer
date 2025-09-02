# Linux Load Balancer Dockerfile
# This Dockerfile creates a containerized version of the load balancer for testing

FROM ubuntu:22.04

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies and HAProxy/Keepalived
RUN apt-get update && apt-get install -y \
    haproxy \
    keepalived \
    rsyslog \
    curl \
    wget \
    net-tools \
    iputils-ping \
    telnet \
    socat \
    vim \
    nano \
    htop \
    iptables \
    iproute2 \
    procps \
    && rm -rf /var/lib/apt/lists/*

# Create necessary directories
RUN mkdir -p \
    /etc/haproxy \
    /etc/haproxy/ssl \
    /etc/haproxy/backups \
    /var/log/haproxy \
    /var/lib/haproxy \
    /etc/keepalived \
    /run/haproxy \
    /var/run/keepalived

# Create haproxy user and group (if they don't exist)
RUN groupadd -r haproxy 2>/dev/null || true && \
    useradd -r -g haproxy -s /bin/false haproxy 2>/dev/null || true

# Copy project files
COPY . /opt/loadbalancer/

# Set proper permissions
RUN chown -R haproxy:haproxy /var/log/haproxy /var/lib/haproxy /etc/haproxy/ssl \
    && chmod +x /opt/loadbalancer/setup_loadbalancer.sh \
    && chmod +x /opt/loadbalancer/scripts/*.sh

# Copy configuration files
COPY config/haproxy.cfg /etc/haproxy/haproxy.cfg
COPY config/keepalived.conf /etc/keepalived/keepalived.conf

# Configure rsyslog for HAProxy
RUN echo "local0.* /var/log/haproxy.log" >> /etc/rsyslog.d/99-haproxy.conf \
    && echo "local1.* /var/log/haproxy.log" >> /etc/rsyslog.d/99-haproxy.conf

# Configure log rotation
RUN echo "/var/log/haproxy.log {\n    daily\n    rotate 7\n    missingok\n    notifempty\n    compress\n    delaycompress\n    create 644 haproxy haproxy\n    postrotate\n        kill -HUP \$(cat /var/run/haproxy.pid)\n    endscript\n}" > /etc/logrotate.d/haproxy

# Create startup script
RUN echo '#!/bin/bash\n\n# Start rsyslog\nrsyslogd\n\n# Start HAProxy\nhaproxy -f /etc/haproxy/haproxy.cfg -p /var/run/haproxy.pid -D\n\n# Start Keepalived\nkeepalived -D\n\n# Keep container running\nwhile true; do\n    sleep 30\n    # Check if HAProxy is running\n    if [ -f /var/run/haproxy.pid ]; then\n        if ! kill -0 $(cat /var/run/haproxy.pid) 2>/dev/null; then\n            echo "HAProxy stopped, restarting..."\n            haproxy -f /etc/haproxy/haproxy.cfg -p /var/run/haproxy.pid -D\n        fi\n    else\n        echo "HAProxy pid file not found, starting..."\n        haproxy -f /etc/haproxy/haproxy.cfg -p /var/run/haproxy.pid -D\n    fi\n    \n    # Check if Keepalived is running\n    if [ -f /var/run/keepalived.pid ]; then\n        if ! kill -0 $(cat /var/run/keepalived.pid) 2>/dev/null; then\n            echo "Keepalived stopped, restarting..."\n            keepalived -D\n        fi\n    else\n        echo "Keepalived pid file not found, starting..."\n        keepalived -D\n    fi\ndone' > /opt/start-services.sh \
    && chmod +x /opt/start-services.sh

# Create health check script
RUN echo '#!/bin/bash\n\n# Check if HAProxy is running\nif [ -f /var/run/haproxy.pid ]; then\n    if ! kill -0 $(cat /var/run/haproxy.pid) 2>/dev/null; then\n        exit 1\n    fi\nelse\n    exit 1\nfi\n\n# Check if Keepalived is running\nif [ -f /var/run/keepalived.pid ]; then\n    if ! kill -0 $(cat /var/run/keepalived.pid) 2>/dev/null; then\n        exit 1\n    fi\nelse\n    exit 1\nfi\n\n# Check if HAProxy socket exists\nif [ ! -S /run/haproxy/admin.sock ]; then\n    exit 1\nfi\n\n# Check if we can connect to HAProxy stats\nif ! echo "show stat" | socat /run/haproxy/admin.sock stdio >/dev/null 2>&1; then\n    exit 1\nfi\n\nexit 0' > /opt/health-check.sh \
    && chmod +x /opt/health-check.sh

# Expose ports
EXPOSE 80 443 8080 8081

# Set working directory
WORKDIR /opt/loadbalancer

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD /opt/health-check.sh

# Default command
CMD ["/opt/start-services.sh"] 