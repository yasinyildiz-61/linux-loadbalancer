#!/bin/bash

# Health Check Script for Load Balancer
# This script performs various health checks on the load balancer and backend servers
# Usage: ./health_check.sh [options]

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
HAPROXY_CONFIG="/etc/haproxy/haproxy.cfg"
HAPROXY_SOCKET="/run/haproxy/admin.sock"
LOG_FILE="/var/log/loadbalancer_health.log"
CHECK_INTERVAL=30
MAX_FAILURES=3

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

# Function to log messages
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" >> "$LOG_FILE"
}

# Function to display usage
show_usage() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  -c, --config <file>     HAProxy configuration file (default: $HAPROXY_CONFIG)"
    echo "  -i, --interval <sec>    Check interval in seconds (default: $CHECK_INTERVAL)"
    echo "  -m, --max-failures <n>  Maximum failures before alert (default: $MAX_FAILURES)"
    echo "  -s, --socket <path>     HAProxy socket path (default: $HAPROXY_SOCKET)"
    echo "  -l, --log <file>        Log file path (default: $LOG_FILE)"
    echo "  -v, --verbose           Verbose output"
    echo "  -h, --help              Show this help message"
    echo
    echo "Examples:"
    echo "  $0                      # Run with default settings"
    echo "  $0 -i 60               # Check every 60 seconds"
    echo "  $0 -v                  # Verbose output"
    echo "  $0 --config /custom/haproxy.cfg"
}

# Function to parse command line arguments
parse_arguments() {
    VERBOSE=false
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            -c|--config)
                HAPROXY_CONFIG="$2"
                shift 2
                ;;
            -i|--interval)
                CHECK_INTERVAL="$2"
                shift 2
                ;;
            -m|--max-failures)
                MAX_FAILURES="$2"
                shift 2
                ;;
            -s|--socket)
                HAPROXY_SOCKET="$2"
                shift 2
                ;;
            -l|--log)
                LOG_FILE="$2"
                shift 2
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -h|--help)
                show_usage
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                show_usage
                exit 1
                ;;
        esac
    done
}

# Function to check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_warning "Some checks may require root privileges"
    fi
}

# Function to check HAProxy service status
check_haproxy_service() {
    print_status "Checking HAProxy service status..."
    
    if systemctl is-active --quiet haproxy; then
        print_success "HAProxy service is running"
        log_message "HAProxy service: RUNNING"
        return 0
    else
        print_error "HAProxy service is not running"
        log_message "HAProxy service: NOT RUNNING"
        return 1
    fi
}

# Function to check Keepalived service status
check_keepalived_service() {
    print_status "Checking Keepalived service status..."
    
    if systemctl is-active --quiet keepalived; then
        print_success "Keepalived service is running"
        log_message "Keepalived service: RUNNING"
        return 0
    else
        print_error "Keepalived service is not running"
        log_message "Keepalived service: NOT RUNNING"
        return 1
    fi
}

# Function to check HAProxy configuration
check_haproxy_config() {
    print_status "Checking HAProxy configuration..."
    
    if [[ -f "$HAPROXY_CONFIG" ]]; then
        if haproxy -f "$HAPROXY_CONFIG" -c >/dev/null 2>&1; then
            print_success "HAProxy configuration is valid"
            log_message "HAProxy config: VALID"
            return 0
        else
            print_error "HAProxy configuration is invalid"
            log_message "HAProxy config: INVALID"
            return 1
        fi
    else
        print_error "HAProxy configuration file not found: $HAPROXY_CONFIG"
        log_message "HAProxy config: FILE NOT FOUND"
        return 1
    fi
}

# Function to check HAProxy socket
check_haproxy_socket() {
    print_status "Checking HAProxy socket..."
    
    if [[ -S "$HAPROXY_SOCKET" ]]; then
        print_success "HAProxy socket exists"
        log_message "HAProxy socket: EXISTS"
        return 0
    else
        print_error "HAProxy socket not found: $HAPROXY_SOCKET"
        log_message "HAProxy socket: NOT FOUND"
        return 1
    fi
}

# Function to check HAProxy statistics
check_haproxy_stats() {
    print_status "Checking HAProxy statistics..."
    
    if [[ -S "$HAPROXY_SOCKET" ]]; then
        if echo "show stat" | socat "$HAPROXY_SOCKET" stdio >/dev/null 2>&1; then
            print_success "HAProxy statistics accessible"
            log_message "HAProxy stats: ACCESSIBLE"
            return 0
        else
            print_warning "HAProxy statistics not accessible"
            log_message "HAProxy stats: NOT ACCESSIBLE"
            return 1
        fi
    else
        print_warning "Cannot check statistics - socket not available"
        return 1
    fi
}

# Function to check backend servers
check_backend_servers() {
    print_status "Checking backend servers..."
    
    local total_servers=0
    local healthy_servers=0
    local failed_servers=0
    
    # Extract backend servers from configuration
    local backends=$(grep "^backend" "$HAPROXY_CONFIG" | awk '{print $2}')
    
    for backend in $backends; do
        print_status "Checking backend: $backend"
        
        # Get servers for this backend
        local servers=$(sed -n "/^backend $backend$/,/^backend\|^$/p" "$HAPROXY_CONFIG" | grep "server " | awk '{print $3}')
        
        for server in $servers; do
            total_servers=$((total_servers + 1))
            local ip=$(echo $server | cut -d: -f1)
            local port=$(echo $server | cut -d: -f2)
            
            if check_server_health "$ip" "$port"; then
                healthy_servers=$((healthy_servers + 1))
                print_success "Server $ip:$port is healthy"
                log_message "Server $ip:$port: HEALTHY"
            else
                failed_servers=$((failed_servers + 1))
                print_error "Server $ip:$port is unhealthy"
                log_message "Server $ip:$port: UNHEALTHY"
            fi
        done
    done
    
    echo
    print_status "Backend server summary:"
    echo "  Total servers: $total_servers"
    echo "  Healthy: $healthy_servers"
    echo "  Failed: $failed_servers"
    
    log_message "Backend summary: $total_servers total, $healthy_servers healthy, $failed_servers failed"
    
    if [[ $failed_servers -gt 0 ]]; then
        return 1
    else
        return 0
    fi
}

# Function to check individual server health
check_server_health() {
    local ip="$1"
    local port="$2"
    
    # Try TCP connection
    if timeout 5 bash -c "</dev/tcp/$ip/$port" 2>/dev/null; then
        return 0
    fi
    
    # Try HTTP health check if port 80/443
    if [[ $port -eq 80 ]] || [[ $port -eq 443 ]]; then
        local protocol="http"
        if [[ $port -eq 443 ]]; then
            protocol="https"
        fi
        
        if curl -s --max-time 5 "$protocol://$ip:$port/health" >/dev/null 2>&1; then
            return 0
        fi
    fi
    
    return 1
}

# Function to check system resources
check_system_resources() {
    print_status "Checking system resources..."
    
    # Check CPU usage
    local cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)
    if (( $(echo "$cpu_usage < 80" | bc -l) )); then
        print_success "CPU usage: ${cpu_usage}%"
        log_message "CPU usage: ${cpu_usage}%"
    else
        print_warning "High CPU usage: ${cpu_usage}%"
        log_message "CPU usage: HIGH - ${cpu_usage}%"
    fi
    
    # Check memory usage
    local mem_info=$(free -m | grep Mem)
    local mem_total=$(echo $mem_info | awk '{print $2}')
    local mem_used=$(echo $mem_info | awk '{print $3}')
    local mem_usage=$((mem_used * 100 / mem_total))
    
    if [[ $mem_usage -lt 80 ]]; then
        print_success "Memory usage: ${mem_usage}%"
        log_message "Memory usage: ${mem_usage}%"
    else
        print_warning "High memory usage: ${mem_usage}%"
        log_message "Memory usage: HIGH - ${mem_usage}%"
    fi
    
    # Check disk usage
    local disk_usage=$(df / | tail -1 | awk '{print $5}' | cut -d'%' -f1)
    if [[ $disk_usage -lt 80 ]]; then
        print_success "Disk usage: ${disk_usage}%"
        log_message "Disk usage: ${disk_usage}%"
    else
        print_warning "High disk usage: ${disk_usage}%"
        log_message "Disk usage: HIGH - ${disk_usage}%"
    fi
}

# Function to check network connectivity
check_network() {
    print_status "Checking network connectivity..."
    
    # Check default gateway
    if ping -c 1 -W 5 $(ip route | grep default | awk '{print $3}') >/dev/null 2>&1; then
        print_success "Default gateway is reachable"
        log_message "Network: Gateway reachable"
    else
        print_error "Default gateway is not reachable"
        log_message "Network: Gateway unreachable"
        return 1
    fi
    
    # Check DNS resolution
    if nslookup google.com >/dev/null 2>&1; then
        print_success "DNS resolution working"
        log_message "Network: DNS working"
    else
        print_warning "DNS resolution issues"
        log_message "Network: DNS issues"
    fi
    
    return 0
}

# Function to check logs for errors
check_logs() {
    print_status "Checking recent log entries..."
    
    local log_file="/var/log/haproxy.log"
    if [[ -f "$log_file" ]]; then
        local error_count=$(tail -100 "$log_file" | grep -i "error\|failed\|down" | wc -l)
        if [[ $error_count -gt 0 ]]; then
            print_warning "Found $error_count recent error messages in logs"
            log_message "Logs: $error_count recent errors"
            
            if [[ "$VERBOSE" == "true" ]]; then
                echo "Recent errors:"
                tail -100 "$log_file" | grep -i "error\|failed\|down" | tail -5
            fi
        else
            print_success "No recent errors in logs"
            log_message "Logs: No recent errors"
        fi
    else
        print_warning "HAProxy log file not found: $log_file"
    fi
}

# Function to generate health report
generate_report() {
    local report_file="/tmp/loadbalancer_health_report_$(date +%Y%m%d_%H%M%S).txt"
    
    echo "Load Balancer Health Report" > "$report_file"
    echo "Generated: $(date)" >> "$report_file"
    echo "=================================" >> "$report_file"
    echo >> "$report_file"
    
    # Service status
    echo "Service Status:" >> "$report_file"
    systemctl status haproxy --no-pager -l >> "$report_file" 2>&1
    echo >> "$report_file"
    
    systemctl status keepalived --no-pager -l >> "$report_file" 2>&1
    echo >> "$report_file"
    
    # Configuration
    echo "Configuration Check:" >> "$report_file"
    haproxy -f "$HAPROXY_CONFIG" -c >> "$report_file" 2>&1
    echo >> "$report_file"
    
    # Backend status
    if [[ -S "$HAPROXY_SOCKET" ]]; then
        echo "Backend Status:" >> "$report_file"
        echo "show stat" | socat "$HAPROXY_SOCKET" stdio >> "$report_file" 2>&1
    fi
    
    print_success "Health report generated: $report_file"
    log_message "Health report generated: $report_file"
}

# Function to run continuous monitoring
run_monitoring() {
    print_status "Starting continuous monitoring (interval: ${CHECK_INTERVAL}s)"
    print_status "Press Ctrl+C to stop"
    
    local failure_count=0
    
    while true; do
        echo
        echo "=== Health Check $(date) ==="
        
        local overall_status=0
        
        # Run all checks
        check_haproxy_service || overall_status=1
        check_keepalived_service || overall_status=1
        check_haproxy_config || overall_status=1
        check_haproxy_socket || overall_status=1
        check_haproxy_stats || overall_status=1
        check_backend_servers || overall_status=1
        check_system_resources
        check_network || overall_status=1
        check_logs
        
        # Update failure count
        if [[ $overall_status -eq 1 ]]; then
            failure_count=$((failure_count + 1))
            print_warning "Health check failed ($failure_count/$MAX_FAILURES)"
            log_message "Health check failed: $failure_count/$MAX_FAILURES"
            
            if [[ $failure_count -ge $MAX_FAILURES ]]; then
                print_error "Maximum failures reached. Generating alert..."
                log_message "ALERT: Maximum failures reached"
                generate_report
                failure_count=0
            fi
        else
            failure_count=0
            print_success "All health checks passed"
            log_message "Health check: All passed"
        fi
        
        echo "Next check in ${CHECK_INTERVAL} seconds..."
        sleep "$CHECK_INTERVAL"
    done
}

# Function to run single health check
run_single_check() {
    echo "=== Single Health Check ==="
    echo
    
    local overall_status=0
    
    check_haproxy_service || overall_status=1
    check_keepalived_service || overall_status=1
    check_haproxy_config || overall_status=1
    check_haproxy_socket || overall_status=1
    check_haproxy_stats || overall_status=1
    check_backend_servers || overall_status=1
    check_system_resources
    check_network || overall_status=1
    check_logs
    
    echo
    if [[ $overall_status -eq 0 ]]; then
        print_success "All health checks passed"
        log_message "Single health check: All passed"
    else
        print_error "Some health checks failed"
        log_message "Single health check: Some failed"
    fi
    
    return $overall_status
}

# Main execution
main() {
    echo "=== Load Balancer Health Check Script ==="
    echo
    
    parse_arguments "$@"
    check_root
    
    # Create log directory if it doesn't exist
    mkdir -p "$(dirname "$LOG_FILE")"
    
    # Log script start
    log_message "Health check script started"
    
    # Check if continuous monitoring is requested
    if [[ "$CHECK_INTERVAL" -gt 0 ]]; then
        run_monitoring
    else
        run_single_check
    fi
}

# Handle script interruption
trap 'echo; print_status "Health check interrupted"; log_message "Health check interrupted"; exit 0' INT TERM

# Run main function
main "$@" 