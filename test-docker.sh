#!/bin/bash

# Docker Testing Script for Linux Load Balancer
# This script helps debug and test the Docker setup step by step

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if Docker is running
check_docker() {
    print_status "Checking Docker..."
    
    if ! docker info >/dev/null 2>&1; then
        print_error "Docker is not running or not accessible"
        exit 1
    fi
    
    if ! docker-compose --version >/dev/null 2>&1; then
        print_error "Docker Compose is not installed or not accessible"
        exit 1
    fi
    
    print_success "Docker and Docker Compose are available"
}

# Function to clean up existing containers
cleanup() {
    print_status "Cleaning up existing containers..."
    
    docker-compose down -v 2>/dev/null || true
    docker system prune -f
    
    print_success "Cleanup completed"
}

# Function to build images
build_images() {
    print_status "Building Docker images..."
    
    if docker-compose build; then
        print_success "Images built successfully"
    else
        print_error "Failed to build images"
        exit 1
    fi
}

# Function to start services
start_services() {
    print_status "Starting services..."
    
    if docker-compose up -d; then
        print_success "Services started successfully"
    else
        print_error "Failed to start services"
        exit 1
    fi
}

# Function to wait for services
wait_for_services() {
    print_status "Waiting for services to be ready..."
    
    local max_wait=300
    local wait_time=0
    
    while [ $wait_time -lt $max_wait ]; do
        if docker-compose ps | grep -q "Up"; then
            print_success "Services are running"
            return 0
        fi
        
        print_status "Waiting for services... ($wait_time/$max_wait seconds)"
        sleep 10
        wait_time=$((wait_time + 10))
    done
    
    print_error "Services did not start within $max_wait seconds"
    return 1
}

# Function to check service status
check_service_status() {
    print_status "Checking service status..."
    
    echo
    docker-compose ps
    echo
    
    # Check for failed services
    if docker-compose ps | grep -q "Exit\|Error"; then
        print_warning "Some services have failed"
        docker-compose logs --tail=20
        return 1
    fi
    
    print_success "All services are running"
    return 0
}

# Function to test connectivity
test_connectivity() {
    print_status "Testing basic connectivity..."
    
    # Wait a bit more for services to fully initialize
    sleep 30
    
    # Test load balancer stats
    if curl -s http://localhost:8080/stats >/dev/null 2>&1; then
        print_success "HAProxy stats accessible"
    else
        print_warning "HAProxy stats not yet accessible"
        return 1
    fi
    
    # Test backend servers
    for server in web1 web2 web3; do
        if docker-compose exec $server wget -q -O- http://localhost/health >/dev/null 2>&1; then
            print_success "$server health check passed"
        else
            print_warning "$server health check failed"
        fi
    done
    
    return 0
}

# Function to test load balancing
test_load_balancing() {
    print_status "Testing load balancing..."
    
    local web1_count=0
    local web2_count=0
    local web3_count=0
    
    print_status "Making 10 requests to test load balancing..."
    
    for i in {1..10}; do
        response=$(curl -s http://localhost/status 2>/dev/null || echo "")
        
        if echo "$response" | grep -q "Server: web1"; then
            web1_count=$((web1_count + 1))
        elif echo "$response" | grep -q "Server: web2"; then
            web2_count=$((web2_count + 1))
        elif echo "$response" | grep -q "Server: web3"; then
            web3_count=$((web3_count + 1))
        fi
        
        sleep 1
    done
    
    print_status "Load balancing results:"
    echo "  Web1: $web1_count requests"
    echo "  Web2: $web2_count requests"
    echo "  Web3: $web3_count requests"
    
    local total=$((web1_count + web2_count + web3_count))
    if [ $total -gt 0 ]; then
        print_success "Load balancing is working"
        return 0
    else
        print_error "Load balancing is not working"
        return 1
    fi
}

# Function to show logs
show_logs() {
    print_status "Showing recent logs..."
    
    echo "=== Load Balancer Logs ==="
    docker-compose logs --tail=20 loadbalancer
    echo
    
    echo "=== Web Server Logs ==="
    docker-compose logs --tail=10 web1
    echo
    
    echo "=== API Server Logs ==="
    docker-compose logs --tail=10 api1
    echo
}

# Function to run comprehensive test
run_comprehensive_test() {
    print_status "Running comprehensive test..."
    
    # Wait for test client to complete
    print_status "Waiting for test client to complete..."
    sleep 120
    
    # Check test client logs
    echo "=== Test Client Logs ==="
    docker-compose logs test-client
    echo
}

# Function to show access information
show_access_info() {
    print_status "Access Information:"
    echo
    echo "Load Balancer:     http://localhost:80"
    echo "HAProxy Stats:     http://localhost:8080/stats (admin/admin)"
    echo "Dashboard:         http://localhost:8082"
    echo
    echo "Direct Backend Access:"
    echo "  Web1:            http://localhost (via load balancer)"
    echo "  Web2:            http://localhost (via load balancer)"
    echo "  Web3:            http://localhost (via load balancer)"
    echo
    echo "API Endpoints:"
    echo "  API Test:        http://localhost/api/test"
    echo "  API Users:       http://localhost/api/users"
    echo "  API Status:      http://localhost/api/status"
    echo
    echo "Static Content:"
    echo "  CSS:             http://localhost/style.css"
    echo "  JavaScript:      http://localhost/script.js"
    echo "  JSON:            http://localhost/data.json"
    echo
}

# Main execution
main() {
    echo "=== Docker Testing Script for Linux Load Balancer ==="
    echo
    
    check_docker
    cleanup
    build_images
    start_services
    wait_for_services
    check_service_status
    
    if test_connectivity; then
        test_load_balancing
        show_access_info
        run_comprehensive_test
        print_success "Testing completed successfully!"
    else
        print_warning "Basic connectivity test failed, showing logs..."
        show_logs
        print_error "Testing failed. Check logs above for issues."
        exit 1
    fi
}

# Handle script interruption
trap 'echo; print_status "Script interrupted"; exit 1' INT TERM

# Run main function
main "$@" 