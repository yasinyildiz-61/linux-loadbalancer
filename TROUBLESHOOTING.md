# Troubleshooting Guide for Linux Load Balancer

This guide helps resolve common issues when running the load balancer with Docker.

## 🚨 Common Issues and Solutions

### 1. Docker Compose Fails to Start

#### Problem: Services fail to start or exit immediately

**Solution:**
```bash
# Check Docker status
docker info
docker-compose --version

# Clean up and restart
docker-compose down -v
docker system prune -f
docker-compose up -d --build
```

**Check logs:**
```bash
# View all logs
docker-compose logs

# View specific service logs
docker-compose logs loadbalancer
docker-compose logs web1
```

### 2. Port Conflicts

#### Problem: "Port already in use" errors

**Solution:**
```bash
# Check what's using the ports
sudo netstat -tlnp | grep :80
sudo netstat -tlnp | grep :8080
sudo netstat -tlnp | grep :8082

# Stop conflicting services
sudo systemctl stop apache2 nginx
sudo systemctl stop haproxy keepalived

# Or use different ports in docker-compose.yml
```

### 3. Load Balancer Not Responding

#### Problem: Cannot access http://localhost:80

**Solution:**
```bash
# Check if load balancer container is running
docker-compose ps loadbalancer

# Check load balancer logs
docker-compose logs loadbalancer

# Check if HAProxy is running inside container
docker-compose exec loadbalancer systemctl status haproxy

# Check if Keepalived is running
docker-compose exec loadbalancer systemctl status keepalived
```

**Common causes:**
- HAProxy configuration syntax error
- Keepalived not starting
- Network configuration issues

### 4. Backend Servers Not Responding

#### Problem: Health checks failing

**Solution:**
```bash
# Check backend server status
docker-compose ps

# Check backend logs
docker-compose logs web1
docker-compose logs web2
docker-compose logs web3

# Test backend directly
docker-compose exec web1 wget -q -O- http://localhost/health
docker-compose exec web2 wget -q -O- http://localhost/health
docker-compose exec web3 wget -q -O- http://localhost/health
```

**Common causes:**
- Nginx configuration errors
- Health check endpoint not working
- Container networking issues

### 5. API Servers Not Working

#### Problem: API endpoints return errors

**Solution:**
```bash
# Check API server status
docker-compose ps api1 api2

# Check API server logs
docker-compose logs api1
docker-compose logs api2

# Test API directly
docker-compose exec api1 wget -q -O- http://localhost:8080/api/health
docker-compose exec api2 wget -q -O- http://localhost:8080/api/health
```

**Common causes:**
- Flask not starting
- Port conflicts
- Missing dependencies

### 6. Network Connectivity Issues

#### Problem: Containers cannot communicate

**Solution:**
```bash
# Check network configuration
docker network ls
docker network inspect linux-loadbalancer_loadbalancer_net

# Test connectivity between containers
docker-compose exec loadbalancer ping web1
docker-compose exec web1 ping loadbalancer

# Check DNS resolution
docker-compose exec loadbalancer nslookup web1
```

### 7. HAProxy Configuration Errors

#### Problem: HAProxy fails to start

**Solution:**
```bash
# Validate HAProxy configuration
docker-compose exec loadbalancer haproxy -f /etc/haproxy/haproxy.cfg -c

# Check HAProxy configuration file
docker-compose exec loadbalancer cat /etc/haproxy/haproxy.cfg

# Check HAProxy logs
docker-compose exec loadbalancer tail -f /var/log/haproxy.log
```

**Common configuration issues:**
- Invalid IP addresses
- Port conflicts
- Syntax errors
- Missing backend servers

### 8. Keepalived Issues

#### Problem: Keepalived not starting or working

**Solution:**
```bash
# Check Keepalived status
docker-compose exec loadbalancer systemctl status keepalived

# Validate Keepalived configuration
docker-compose exec loadbalancer keepalived -t -f /etc/keepalived/keepalived.conf

# Check Keepalived logs
docker-compose exec loadbalancer journalctl -u keepalived
```

### 9. Health Check Failures

#### Problem: Health checks not passing

**Solution:**
```bash
# Check health check configuration
docker-compose exec loadbalancer cat /etc/haproxy/haproxy.cfg | grep -A 10 "option httpchk"

# Test health endpoints manually
curl http://localhost/health
curl http://web1/health
curl http://web2/health
curl http://web3/health

# Check if health endpoints are working
docker-compose exec web1 wget -q -O- http://localhost/health
```

### 10. Performance Issues

#### Problem: Slow response times or timeouts

**Solution:**
```bash
# Check resource usage
docker stats

# Check HAProxy statistics
curl -s http://localhost:8080/stats | grep BACKEND

# Monitor logs for errors
docker-compose logs -f loadbalancer | grep -i error
```

## 🔧 Debugging Steps

### Step 1: Check Service Status
```bash
docker-compose ps
```

### Step 2: Check Logs
```bash
# All services
docker-compose logs

# Specific service
docker-compose logs loadbalancer
docker-compose logs web1
```

### Step 3: Check Network
```bash
# Network configuration
docker network ls
docker network inspect linux-loadbalancer_loadbalancer_net

# Test connectivity
docker-compose exec loadbalancer ping web1
```

### Step 4: Validate Configuration
```bash
# HAProxy
docker-compose exec loadbalancer haproxy -f /etc/haproxy/haproxy.cfg -c

# Keepalived
docker-compose exec loadbalancer keepalived -t -f /etc/keepalived/keepalived.conf
```

### Step 5: Test Endpoints
```bash
# Load balancer
curl -v http://localhost:80

# HAProxy stats
curl -v http://localhost:8080/stats

# Backend health
curl -v http://localhost/health
```

## 🚀 Quick Fix Commands

### Reset Everything
```bash
# Stop and remove everything
docker-compose down -v
docker system prune -a -f

# Rebuild and start
docker-compose up -d --build
```

### Restart Specific Service
```bash
# Restart load balancer
docker-compose restart loadbalancer

# Restart backend
docker-compose restart web1

# Restart all
docker-compose restart
```

### Check Health
```bash
# Service status
docker-compose ps

# Health checks
docker-compose exec loadbalancer /opt/health-check.sh

# Network connectivity
docker-compose exec loadbalancer ping web1
```

## 📊 Monitoring and Debugging

### Real-time Monitoring
```bash
# Watch service status
watch -n 1 'docker-compose ps'

# Watch logs
docker-compose logs -f

# Watch resource usage
docker stats
```

### HAProxy Statistics
```bash
# View stats
curl -s http://localhost:8080/stats

# Monitor specific metrics
watch -n 1 'curl -s http://localhost:8080/stats | grep BACKEND'
```

### Container Debugging
```bash
# Access container shell
docker-compose exec loadbalancer bash
docker-compose exec web1 sh

# Check processes
docker-compose exec loadbalancer ps aux
docker-compose exec loadbalancer systemctl status
```

## 🎯 Success Indicators

Your load balancer is working correctly if:

1. ✅ All containers show "Up" status
2. ✅ HAProxy stats are accessible at http://localhost:8080/stats
3. ✅ Load balancing distributes requests across backends
4. ✅ Health checks pass for all servers
5. ✅ API routing works correctly
6. ✅ Static content is served properly
7. ✅ No error messages in logs
8. ✅ Response times are acceptable

## 🆘 Getting Help

If you still have issues:

1. **Check the logs**: `docker-compose logs`
2. **Verify Docker version**: `docker --version && docker-compose --version`
3. **Check system resources**: `docker stats`
4. **Validate configurations**: Use the validation commands above
5. **Check network**: `docker network inspect`
6. **Review this troubleshooting guide**

For additional help, check the main project documentation or create an issue in the project repository. 