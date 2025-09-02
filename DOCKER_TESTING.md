# Docker Testing Guide for Linux Load Balancer

This guide explains how to test the complete load balancer setup using Docker and Docker Compose.

## 🐳 Overview

The Docker testing environment provides a complete, isolated testing setup that includes:

- **Load Balancer**: HAProxy + Keepalived container
- **Backend Servers**: 3 web servers, 2 API servers, 1 static server
- **Monitoring**: Web dashboard and health checks
- **Test Client**: Automated testing suite

## 📋 Prerequisites

- Docker Engine 20.10+
- Docker Compose 2.0+
- At least 4GB RAM available
- Ports 80, 443, 8080, 8081, 8082 available

## 🚀 Quick Start

### 1. Build and Start the Environment

```bash
# Clone or navigate to the project directory
cd linux-loadbalancer

# Build and start all services
docker-compose up -d --build

# Check service status
docker-compose ps
```

### 2. Wait for Services to Start

```bash
# Monitor service startup
docker-compose logs -f

# Check when all services are ready
docker-compose logs | grep "ready\|started\|healthy"
```

### 3. Access the Services

Once all services are running, you can access:

- **Load Balancer**: http://localhost:80
- **HAProxy Stats**: http://localhost:8080/stats (admin/admin)
- **Dashboard**: http://localhost:8082
- **Direct Backend Access**:
  - Web1: http://localhost:8083
  - Web2: http://localhost:8084
  - Web3: http://localhost:8085

## 🧪 Testing the Load Balancer

### Automated Testing

The test client will automatically run comprehensive tests:

```bash
# View test results
docker-compose logs test-client

# Run tests manually
docker-compose exec test-client /scripts/test-loadbalancer.sh --all
```

### Manual Testing

#### 1. Test Load Balancing

```bash
# Make multiple requests to see load distribution
for i in {1..10}; do
  curl -s http://localhost/status | grep "Server:"
  sleep 1
done
```

#### 2. Test API Routing

```bash
# Test API endpoints
curl http://localhost/api/test
curl http://localhost/api/users
curl http://localhost/api/status
```

#### 3. Test Static Content

```bash
# Test static file serving
curl http://localhost/style.css
curl http://localhost/script.js
curl http://localhost/data.json
```

#### 4. Test Health Checks

```bash
# Test health endpoints
curl http://localhost/health
curl http://web1/health
curl http://web2/health
curl http://web3/health
```

### Browser Testing

1. **Open your browser** and navigate to http://localhost
2. **Refresh the page multiple times** to see different servers
3. **Check the HAProxy stats** at http://localhost:8080/stats
4. **View the dashboard** at http://localhost:8082

## 📊 Monitoring and Statistics

### HAProxy Statistics Dashboard

- **URL**: http://localhost:8080/stats
- **Username**: admin
- **Password**: admin

The dashboard shows:
- Frontend and backend statistics
- Server health status
- Connection counts
- Response times
- Error rates

### Custom Dashboard

- **URL**: http://localhost:8082
- **Features**: Real-time monitoring with charts and metrics

## 🔧 Configuration

### Environment Variables

You can customize the setup using environment variables:

```bash
# Create a .env file
cat > .env << EOF
VIRTUAL_IP=172.20.0.100
INTERFACE=eth0
PRIORITY=100
DEBUG=true
LOG_LEVEL=debug
EOF

# Start with custom configuration
docker-compose up -d
```

### Custom Configuration Files

The configuration files are mounted as volumes:

- **HAProxy**: `./config/haproxy.cfg`
- **Keepalived**: `./config/keepalived.conf`
- **Nginx**: `./test/nginx/`

You can modify these files and restart services:

```bash
# Restart load balancer after config changes
docker-compose restart loadbalancer

# Restart specific backend
docker-compose restart web1
```

## 🐛 Troubleshooting

### Common Issues

#### 1. Services Not Starting

```bash
# Check service logs
docker-compose logs loadbalancer
docker-compose logs web1

# Check service status
docker-compose ps

# Restart specific service
docker-compose restart loadbalancer
```

#### 2. Port Conflicts

```bash
# Check what's using the ports
sudo netstat -tlnp | grep :80
sudo netstat -tlnp | grep :8080

# Stop conflicting services
sudo systemctl stop apache2 nginx
```

#### 3. Network Issues

```bash
# Check network connectivity
docker-compose exec loadbalancer ping web1
docker-compose exec web1 ping loadbalancer

# Check DNS resolution
docker-compose exec loadbalancer nslookup web1
```

#### 4. Health Check Failures

```bash
# Check health check logs
docker-compose logs loadbalancer | grep health
docker-compose logs web1 | grep health

# Test health endpoints manually
curl http://web1/health
curl http://web2/health
curl http://web3/health
```

### Debug Mode

Enable debug mode for more detailed logs:

```bash
# Start with debug logging
docker-compose -f docker-compose.yml -f docker-compose.override.yml up -d

# View debug logs
docker-compose logs -f loadbalancer
```

## 📈 Performance Testing

### Load Testing

```bash
# Install Apache Bench (if available)
sudo apt-get install apache2-utils

# Run load test
ab -n 1000 -c 10 http://localhost/

# Test API endpoints
ab -n 500 -c 5 http://localhost/api/test
```

### Stress Testing

```bash
# Test with many concurrent connections
for i in {1..50}; do
  curl -s http://localhost/ > /dev/null &
done
wait
```

## 🔄 Development Workflow

### 1. Make Changes

```bash
# Edit configuration files
vim config/haproxy.cfg
vim test/nginx/web1.conf
```

### 2. Test Changes

```bash
# Restart services to apply changes
docker-compose restart loadbalancer
docker-compose restart web1

# Run tests
docker-compose exec test-client /scripts/test-loadbalancer.sh
```

### 3. Iterate

```bash
# View logs for debugging
docker-compose logs -f

# Check service status
docker-compose ps
```

## 🧹 Cleanup

### Stop Services

```bash
# Stop all services
docker-compose down

# Stop and remove volumes
docker-compose down -v

# Stop and remove images
docker-compose down --rmi all
```

### Clean Docker System

```bash
# Remove unused containers, networks, and images
docker system prune -a

# Remove all stopped containers
docker container prune

# Remove unused volumes
docker volume prune
```

## 📝 Test Reports

The test client generates detailed reports:

```bash
# View test reports
docker-compose exec test-client ls -la /tmp/loadbalancer_test_report_*

# Copy report to host
docker cp $(docker-compose ps -q test-client):/tmp/loadbalancer_test_report_*.txt ./
```

## 🔐 Security Testing

### SSL/TLS Testing

```bash
# Test SSL configuration (if configured)
openssl s_client -connect localhost:443 -servername localhost

# Test SSL certificate
echo | openssl s_client -connect localhost:443 2>/dev/null | openssl x509 -noout -dates
```

### Access Control Testing

```bash
# Test statistics access
curl -u admin:admin http://localhost:8080/stats

# Test unauthorized access
curl http://localhost:8080/stats
```

## 📚 Additional Resources

### Useful Commands

```bash
# View all container logs
docker-compose logs

# View specific service logs
docker-compose logs loadbalancer

# Execute commands in containers
docker-compose exec loadbalancer bash
docker-compose exec web1 nginx -t

# Scale services
docker-compose up -d --scale web1=2

# View resource usage
docker stats
```

### Monitoring Commands

```bash
# Monitor HAProxy stats
watch -n 1 'curl -s http://localhost:8080/stats | grep BACKEND'

# Monitor container health
watch -n 1 'docker-compose ps'

# Monitor logs in real-time
docker-compose logs -f --tail=100
```

## 🎯 Success Criteria

Your load balancer is working correctly if:

1. ✅ All services start without errors
2. ✅ HAProxy stats are accessible
3. ✅ Load balancing distributes requests across backends
4. ✅ Health checks pass for all servers
5. ✅ API routing works correctly
6. ✅ Static content is served properly
7. ✅ Error handling works as expected
8. ✅ Performance is acceptable under load

## 🚨 Support

If you encounter issues:

1. Check the troubleshooting section above
2. Review the logs: `docker-compose logs`
3. Verify network connectivity between containers
4. Ensure all required ports are available
5. Check Docker and Docker Compose versions

For additional help, refer to the main project documentation or create an issue in the project repository. 