# HAProxy Configuration Guide

This guide provides comprehensive information about configuring and managing HAProxy for load balancing on Linux systems.

## Table of Contents

1. [Overview](#overview)
2. [Configuration Structure](#configuration-structure)
3. [Global Section](#global-section)
4. [Defaults Section](#defaults-section)
5. [Frontend Configuration](#frontend-configuration)
6. [Backend Configuration](#backend-configuration)
7. [Load Balancing Algorithms](#load-balancing-algorithms)
8. [Health Checks](#health-checks)
9. [SSL/TLS Configuration](#ssltls-configuration)
10. [Statistics and Monitoring](#statistics-and-monitoring)
11. [Logging](#logging)
12. [Performance Tuning](#performance-tuning)
13. [Security Considerations](#security-considerations)
14. [Troubleshooting](#troubleshooting)

## Overview

HAProxy (High Availability Proxy) is a free, very fast and reliable solution offering high availability, load balancing, and proxying for TCP and HTTP-based applications. It is particularly suited for web sites suffering under very high load while needing persistence or Layer7 processing.

## Configuration Structure

HAProxy configuration files are organized into several main sections:

```
global           # Global settings
defaults         # Default settings for all sections
frontend         # Client-facing configurations
backend          # Server pool configurations
listen           # Combined frontend/backend configurations
```

## Global Section

The global section contains process-wide settings that apply to all instances.

```haproxy
global
    # Logging configuration
    log /dev/log local0
    log /dev/log local1 notice
    
    # Security and performance settings
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin expose-fd listeners
    stats timeout 30s
    
    # User and group
    user haproxy
    group haproxy
    
    # Process settings
    daemon
    maxconn 4096
    
    # SSL settings
    ssl-default-bind-ciphers ECDHE-RSA-AES128-GCM-SHA256:ECDHE-RSA-AES256-GCM-SHA384
    ssl-default-bind-options no-sslv3 no-tlsv10 no-tlsv11
```

### Key Global Parameters

- **log**: Configure logging destinations and levels
- **chroot**: Change root directory for security
- **stats socket**: Unix socket for statistics and administration
- **user/group**: Run HAProxy as specific user/group
- **maxconn**: Maximum number of concurrent connections
- **ssl-default-bind-ciphers**: Default SSL cipher suites
- **ssl-default-bind-options**: Default SSL options

## Defaults Section

The defaults section defines default values for all subsequent sections.

```haproxy
defaults
    # Global defaults for all sections
    log     global
    mode    http
    option  httplog
    option  dontlognull
    option  forwardfor
    option  http-server-close
    
    # Timeout settings
    timeout connect 5000
    timeout client  50000
    timeout server  50000
    timeout http-request 10s
    timeout http-keep-alive 10s
    
    # Health check settings
    option redispatch
    retries 3
```

### Key Default Parameters

- **mode**: Protocol mode (http, tcp, health)
- **option httplog**: Enable HTTP request logging
- **option forwardfor**: Add X-Forwarded-For header
- **timeout connect**: Connection timeout to backend
- **timeout client**: Client inactivity timeout
- **timeout server**: Server inactivity timeout
- **retries**: Number of connection retries

## Frontend Configuration

Frontends define how HAProxy receives client connections.

```haproxy
frontend http_front
    bind *:80
    mode http
    
    # ACLs for routing
    acl is_api path_beg /api
    acl is_static path_end .jpg .jpeg .gif .png .css .js .ico .svg
    
    # Routing rules
    use_backend api_backend if is_api
    use_backend static_backend if is_static
    default_backend web_backend
```

### Frontend Components

- **bind**: IP and port to listen on
- **mode**: Protocol mode
- **acl**: Access Control Lists for routing decisions
- **use_backend**: Backend selection based on ACLs
- **default_backend**: Default backend if no ACLs match

### ACL Examples

```haproxy
# Path-based routing
acl is_admin path_beg /admin
acl is_api path_beg /api/v1
acl is_static path_end .css .js .png .jpg

# Host-based routing
acl is_mobile hdr(User-Agent) -i mobile
acl is_desktop hdr(User-Agent) -i -m sub desktop

# IP-based routing
acl is_internal src 192.168.0.0/16
acl is_external src 0.0.0.0/0
```

## Backend Configuration

Backends define server pools and load balancing behavior.

```haproxy
backend web_backend
    mode http
    balance roundrobin
    option httpchk GET /health
    http-check expect status 200
    http-check expect ! rstatus ^5
    
    # Cookie-based session persistence
    cookie SERVERID insert indirect nocache
    
    # Backend servers
    server web1 192.168.1.10:80 check cookie web1 weight 100
    server web2 192.168.1.11:80 check cookie web2 weight 100
    server web3 192.168.1.12:80 check cookie web3 weight 100
```

### Backend Components

- **mode**: Protocol mode
- **balance**: Load balancing algorithm
- **option httpchk**: Health check method
- **cookie**: Session persistence configuration
- **server**: Backend server definitions

## Load Balancing Algorithms

HAProxy supports various load balancing algorithms:

### Round Robin (roundrobin)
```haproxy
balance roundrobin
```
Distributes requests evenly across all available servers.

### Least Connections (leastconn)
```haproxy
balance leastconn
```
Routes requests to the server with the fewest active connections.

### Source IP Hash (source)
```haproxy
balance source
```
Routes requests based on client source IP hash for session persistence.

### URI Hash (uri)
```haproxy
balance uri
```
Routes requests based on URI hash for cache-friendly distribution.

### Random (random)
```haproxy
balance random
```
Randomly selects servers for each request.

### Weighted Round Robin
```haproxy
server web1 192.168.1.10:80 weight 100
server web2 192.168.1.11:80 weight 200
```
Higher weight servers receive more requests.

## Health Checks

Health checks ensure backend servers are responsive.

### HTTP Health Checks
```haproxy
option httpchk GET /health
http-check expect status 200
http-check expect ! rstatus ^5
```

### TCP Health Checks
```haproxy
option tcp-check
tcp-check connect
tcp-check expect string "OK"
```

### Custom Health Checks
```haproxy
option httpchk POST /health
http-check expect status 200
http-check expect rstring "healthy"
```

### Health Check Parameters
```haproxy
server web1 192.168.1.10:80 check inter 2000 rise 2 fall 3
```

- **inter**: Check interval in milliseconds
- **rise**: Number of successful checks to mark server UP
- **fall**: Number of failed checks to mark server DOWN

## SSL/TLS Configuration

### SSL Termination
```haproxy
frontend https_front
    bind *:443 ssl crt /etc/haproxy/ssl/cert.pem
    mode http
    default_backend web_backend
```

### SSL Pass-through
```haproxy
backend ssl_backend
    mode tcp
    server ssl1 192.168.1.10:443 check
```

### SSL Certificate Management
```haproxy
# Single certificate
bind *:443 ssl crt /etc/haproxy/ssl/cert.pem

# Multiple certificates
bind *:443 ssl crt /etc/haproxy/ssl/cert1.pem crt /etc/haproxy/ssl/cert2.pem

# Certificate with private key
bind *:443 ssl crt /etc/haproxy/ssl/cert_with_key.pem
```

## Statistics and Monitoring

### Statistics Dashboard
```haproxy
frontend stats
    bind *:8080
    mode http
    stats enable
    stats uri /stats
    stats refresh 10s
    stats auth admin:admin
    stats admin if TRUE
    stats show-legends
    stats show-node
```

### Statistics via Unix Socket
```haproxy
stats socket /run/haproxy/admin.sock mode 660 level admin expose-fd listeners
```

### Command Line Statistics
```bash
# Show server status
echo "show stat" | socat /run/haproxy/admin.sock stdio

# Show server info
echo "show info" | socat /run/haproxy/admin.sock stdio

# Show sessions
echo "show sess" | socat /run/haproxy/admin.sock stdio
```

## Logging

### Log Configuration
```haproxy
global
    log /dev/log local0
    log /dev/log local1 notice

defaults
    log global
    option httplog
    option dontlognull
```

### Log Format
```haproxy
option httplog
log-format "%ci:%cp [%tr] %ft %b/%s %TR/%Tw/%Tc/%Tr %Ta %ts %ac/%fc/%bc/%sc/%rc %sq/%bq %sslc %sslv %{+Q}r"
```

### Log Rotation
```bash
# /etc/logrotate.d/haproxy
/var/log/haproxy.log {
    daily
    rotate 52
    missingok
    notifempty
    compress
    delaycompress
    create 644 haproxy haproxy
    postrotate
        systemctl reload haproxy
    endscript
}
```

## Performance Tuning

### Connection Limits
```haproxy
global
    maxconn 50000

defaults
    maxconn 1000

frontend http_front
    maxconn 2000
```

### Buffer Tuning
```haproxy
global
    tune.bufsize 32768
    tune.maxrewrite 8192
    tune.maxaccept 1000
```

### Timeout Optimization
```haproxy
defaults
    timeout connect 2000
    timeout client 30000
    timeout server 30000
    timeout http-request 5000
    timeout http-keep-alive 1000
```

## Security Considerations

### Access Control
```haproxy
# Restrict statistics access
frontend stats
    bind *:8080
    stats enable
    stats auth admin:secure_password
    acl allowed_ips src 192.168.1.0/24
    http-request deny if !allowed_ips
```

### Rate Limiting
```haproxy
frontend rate_limited
    bind *:8081
    mode http
    default_backend rate_limited_backend

# Rate limiting using stick tables
stick-table type ip size 100k expire 30s store http_req_rate(10s)
http-request track-sc0 src
http-request deny deny_status 429 if { sc_http_req_rate(0) gt 10 }
```

### SSL Security
```haproxy
global
    ssl-default-bind-ciphers ECDHE-RSA-AES128-GCM-SHA256:ECDHE-RSA-AES256-GCM-SHA384
    ssl-default-bind-options no-sslv3 no-tlsv10 no-tlsv11
    ssl-default-bind-prefer-client-ciphers no
```

## Troubleshooting

### Configuration Validation
```bash
# Test configuration syntax
haproxy -f /etc/haproxy/haproxy.cfg -c

# Test configuration with specific file
haproxy -f /etc/haproxy/haproxy.cfg -c -V
```

### Service Management
```bash
# Check service status
systemctl status haproxy

# Reload configuration
systemctl reload haproxy

# Restart service
systemctl restart haproxy

# View logs
journalctl -u haproxy -f
```

### Common Issues

#### 1. Permission Denied
```bash
# Check socket permissions
ls -la /run/haproxy/admin.sock

# Fix permissions
chown haproxy:haproxy /run/haproxy/admin.sock
chmod 660 /run/haproxy/admin.sock
```

#### 2. Configuration Errors
```bash
# Check for syntax errors
haproxy -f /etc/haproxy/haproxy.cfg -c

# View detailed error messages
haproxy -f /etc/haproxy/haproxy.cfg -c -V
```

#### 3. Service Won't Start
```bash
# Check systemd logs
journalctl -u haproxy -n 50

# Check configuration
haproxy -f /etc/haproxy/haproxy.cfg -c

# Test with debug mode
haproxy -f /etc/haproxy/haproxy.cfg -d
```

### Performance Monitoring

#### Connection Counts
```bash
# Show current connections
echo "show stat" | socat /run/haproxy/admin.sock stdio | grep FRONTEND

# Monitor in real-time
watch -n 1 'echo "show stat" | socat /run/haproxy/admin.sock stdio | grep FRONTEND'
```

#### Server Health
```bash
# Show backend server status
echo "show stat" | socat /run/haproxy/admin.sock stdio | grep BACKEND

# Check specific server
echo "show stat" | socat /run/haproxy/admin.sock stdio | grep web1
```

## Best Practices

1. **Always validate configuration before reloading**
2. **Use descriptive names for frontends and backends**
3. **Implement proper health checks for all backends**
4. **Monitor logs regularly for errors and performance issues**
5. **Use SSL termination when possible for better performance**
6. **Implement rate limiting for API endpoints**
7. **Use sticky sessions only when necessary**
8. **Regularly backup configuration files**
9. **Test failover scenarios in staging environments**
10. **Keep HAProxy updated to latest stable version**

## Example Configurations

### Complete HTTP Load Balancer
```haproxy
global
    log /dev/log local0
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin
    user haproxy
    group haproxy
    daemon
    maxconn 4096

defaults
    log global
    mode http
    option httplog
    option dontlognull
    timeout connect 5000
    timeout client 50000
    timeout server 50000

frontend http_front
    bind *:80
    mode http
    default_backend web_backend

backend web_backend
    mode http
    balance roundrobin
    option httpchk GET /health
    server web1 192.168.1.10:80 check
    server web2 192.168.1.11:80 check
    server web3 192.168.1.12:80 check
```

### HTTPS Load Balancer with SSL Termination
```haproxy
frontend https_front
    bind *:443 ssl crt /etc/haproxy/ssl/cert.pem
    mode http
    redirect scheme https if !{ ssl_fc }
    default_backend web_backend

backend web_backend
    mode http
    balance roundrobin
    option httpchk GET /health
    server web1 192.168.1.10:80 check
    server web2 192.168.1.11:80 check
```

This guide covers the essential aspects of HAProxy configuration. For more advanced features and detailed information, refer to the official HAProxy documentation and community resources. 