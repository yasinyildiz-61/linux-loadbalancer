#!/bin/sh

# Load Balancer Test Script
# This script tests the complete load balancer setup

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
LOADBALANCER_IP="172.20.0.10"
LOADBALANCER_HOST="loadbalancer"
TEST_COUNT=50
DELAY=1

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

# Function to wait for services to be ready
wait_for_services() {
    print_status "Waiting for services to be ready..."
    
    # Wait for load balancer
    while ! curl -s http://$LOADBALANCER_IP:8080/stats >/dev/null 2>&1; do
        print_status "Waiting for HAProxy stats..."
        sleep 5
    done
    
    # Wait for backend servers
    for server in web1 web2 web3; do
        while ! curl -s http://$server/health >/dev/null 2>&1; do
            print_status "Waiting for $server..."
            sleep 2
        done
    done
    
    print_success "All services are ready!"
}

# Function to test basic connectivity
test_connectivity() {
    print_status "Testing basic connectivity..."
    
    # Test load balancer stats
    if curl -s http://$LOADBALANCER_IP:8080/stats >/dev/null; then
        print_success "HAProxy stats accessible"
    else
        print_error "HAProxy stats not accessible"
        return 1
    fi
    
    # Test backend servers directly
    for server in web1 web2 web3; do
        if curl -s http://$server/health >/dev/null; then
            print_success "$server health check passed"
        else
            print_error "$server health check failed"
        fi
    done
}

# Function to test load balancing
test_load_balancing() {
    print_status "Testing load balancing..."
    
    web1_count=0
    web2_count=0
    web3_count=0
    
    print_status "Making $TEST_COUNT requests to test load balancing..."
    
    for i in $(seq 1 $TEST_COUNT); do
        response=$(curl -s http://$LOADBALANCER_IP/status)
        
        if echo "$response" | grep -q "Server: web1"; then
            web1_count=$((web1_count + 1))
        elif echo "$response" | grep -q "Server: web2"; then
            web2_count=$((web2_count + 1))
        elif echo "$response" | grep -q "Server: web3"; then
            web3_count=$((web3_count + 1))
        fi
        
        sleep $DELAY
    done
    
    print_status "Load balancing results:"
    echo "  Web1: $web1_count requests"
    echo "  Web2: $web2_count requests"
    echo "  Web3: $web3_count requests"
    
    # Check if load is distributed
    total=$((web1_count + web2_count + web3_count))
    if [ $total -eq $TEST_COUNT ]; then
        print_success "All requests were processed"
    else
        print_warning "Some requests may have failed"
    fi
}

# Function to test API routing
test_api_routing() {
    print_status "Testing API routing..."
    
    # Test API endpoints
    print_status "Testing /api/test..."
    response=$(curl -s http://$LOADBALANCER_IP/api/test)
    
    if echo "$response" | grep -q "server"; then
        print_success "/api/test working"
    else
        print_error "/api/test failed"
    fi
    
    print_status "Testing /api/users..."
    response=$(curl -s http://$LOADBALANCER_IP/api/users)
    
    if echo "$response" | grep -q "server"; then
        print_success "/api/users working"
    else
        print_error "/api/users failed"
    fi
    
    print_status "Testing /api/status..."
    response=$(curl -s http://$LOADBALANCER_IP/api/status)
    
    if echo "$response" | grep -q "server"; then
        print_success "/api/status working"
    else
        print_error "/api/status failed"
    fi
}

# Function to test static content routing
test_static_routing() {
    print_status "Testing static content routing..."
    
    # Test static content
    response=$(curl -s http://$LOADBALANCER_IP/)
    
    if echo "$response" | grep -q "Static Content Server"; then
        print_success "Static content routing working"
    else
        print_warning "Static content routing may not be working as expected"
    fi
}

# Function to test health checks
test_health_checks() {
    print_status "Testing health checks..."
    
    # Test health endpoints
    for server in web1 web2 web3; do
        if curl -s http://$server/health | grep -q "healthy"; then
            print_success "$server health check passed"
        else
            print_error "$server health check failed"
        fi
    done
    
    # Test load balancer health
    if curl -s http://$LOADBALANCER_IP/health >/dev/null; then
        print_success "Load balancer health check passed"
    else
        print_error "Load balancer health check failed"
    fi
}

# Function to test session persistence
test_session_persistence() {
    print_status "Testing session persistence..."
    
    # Make multiple requests and check if they go to the same server
    first_response=$(curl -s http://$LOADBALANCER_IP/status)
    first_server=$(echo "$first_response" | grep "Server:" | cut -d' ' -f2)
    
    print_status "First request went to: $first_server"
    
    # Make 5 more requests
    for i in $(seq 1 5); do
        response=$(curl -s http://$LOADBALANCER_IP/status)
        server=$(echo "$response" | grep "Server:" | cut -d' ' -f2)
        
        if [ "$server" = "$first_server" ]; then
            print_success "Request $i went to same server: $server"
        else
            print_warning "Request $i went to different server: $server"
        fi
        
        sleep 1
    done
}

# Function to test error handling
test_error_handling() {
    print_status "Testing error handling..."
    
    # Test non-existent endpoint
    response=$(curl -s -w "%{http_code}" http://$LOADBALANCER_IP/nonexistent)
    http_code=$(echo "$response" | tail -n1)
    
    if [ "$http_code" = "404" ]; then
        print_success "404 error handling working"
    else
        print_warning "404 error handling may not be working correctly"
    fi
    
    # Test API error endpoint
    response=$(curl -s -w "%{http_code}" http://$LOADBALANCER_IP/api/error)
    http_code=$(echo "$response" | tail -n1)
    
    if [ "$http_code" = "500" ]; then
        print_success "500 error handling working"
    else
        print_warning "500 error handling may not be working correctly"
    fi
}

# Function to test performance
test_performance() {
    print_status "Testing performance..."
    
    # Test response time
    start_time=$(date +%s.%N)
    curl -s http://$LOADBALANCER_IP/ >/dev/null
    end_time=$(date +%s.%N)
    
    response_time=$(echo "$end_time - $start_time" | bc)
    print_status "Response time: ${response_time}s"
    
    # Test concurrent requests
    print_status "Testing concurrent requests..."
    for i in $(seq 1 10); do
        curl -s http://$LOADBALANCER_IP/ >/dev/null &
    done
    wait
    
    print_success "Concurrent requests completed"
}

# Function to test HAProxy statistics
test_haproxy_stats() {
    print_status "Testing HAProxy statistics..."
    
    # Get stats
    stats=$(curl -s http://$LOADBALANCER_IP:8080/stats)
    
    if echo "$stats" | grep -q "FRONTEND"; then
        print_success "HAProxy statistics accessible"
    else
        print_error "HAProxy statistics not accessible"
    fi
    
    # Check backend status
    if echo "$stats" | grep -q "BACKEND"; then
        print_success "Backend statistics available"
    else
        print_error "Backend statistics not available"
    fi
}

# Function to generate test report
generate_report() {
    print_status "Generating test report..."
    
    report_file="/tmp/loadbalancer_test_report_$(date +%Y%m%d_%H%M%S).txt"
    
    echo "Load Balancer Test Report" > "$report_file"
    echo "Generated: $(date)" >> "$report_file"
    echo "=================================" >> "$report_file"
    echo "" >> "$report_file"
    
    echo "Test Results:" >> "$report_file"
    echo "=============" >> "$report_file"
    echo "" >> "$report_file"
    
    # Service status
    echo "Service Status:" >> "$report_file"
    for service in loadbalancer web1 web2 web3 api1 api2 static1; do
        if curl -s http://$service/health >/dev/null 2>&1; then
            echo "  $service: RUNNING" >> "$report_file"
        else
            echo "  $service: NOT RESPONDING" >> "$report_file"
        fi
    done
    echo "" >> "$report_file"
    
    # HAProxy stats
    echo "HAProxy Statistics:" >> "$report_file"
    curl -s http://$LOADBALANCER_IP:8080/stats | head -20 >> "$report_file"
    echo "" >> "$report_file"
    
    print_success "Test report generated: $report_file"
}

# Function to run all tests
run_all_tests() {
    print_status "Starting comprehensive load balancer tests..."
    echo
    
    wait_for_services
    echo
    
    test_connectivity
    echo
    
    test_health_checks
    echo
    
    test_load_balancing
    echo
    
    test_api_routing
    echo
    
    test_static_routing
    echo
    
    test_session_persistence
    echo
    
    test_error_handling
    echo
    
    test_performance
    echo
    
    test_haproxy_stats
    echo
    
    generate_report
    echo
    
    print_success "All tests completed!"
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  --connectivity    Test basic connectivity"
    echo "  --load-balancing  Test load balancing"
    echo "  --api            Test API routing"
    echo "  --static         Test static content routing"
    echo "  --health         Test health checks"
    echo "  --session        Test session persistence"
    echo "  --error          Test error handling"
    echo "  --performance    Test performance"
    echo "  --stats          Test HAProxy statistics"
    echo "  --all            Run all tests (default)"
    echo "  --help           Show this help message"
    echo
    echo "Examples:"
    echo "  $0               # Run all tests"
    echo "  $0 --load-balancing  # Test only load balancing"
    echo "  $0 --api --static    # Test API and static routing"
}

# Main execution
main() {
    echo "=== Load Balancer Test Suite ==="
    echo
    
    # Parse command line arguments
    if [ $# -eq 0 ]; then
        run_all_tests
    else
        case "$1" in
            --connectivity)
                test_connectivity
                ;;
            --load-balancing)
                test_load_balancing
                ;;
            --api)
                test_api_routing
                ;;
            --static)
                test_static_routing
                ;;
            --health)
                test_health_checks
                ;;
            --session)
                test_session_persistence
                ;;
            --error)
                test_error_handling
                ;;
            --performance)
                test_performance
                ;;
            --stats)
                test_haproxy_stats
                ;;
            --all)
                run_all_tests
                ;;
            --help)
                show_usage
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                show_usage
                exit 1
                ;;
        esac
    fi
}

# Run main function
main "$@" 