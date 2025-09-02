#!/bin/bash

# Add Backend Server Script
# This script adds a new backend server to the HAProxy configuration
# Usage: ./add_backend.sh <backend_name> <server_ip> <server_port> [weight]

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
HAPROXY_CONFIG="/etc/haproxy/haproxy.cfg"
BACKUP_DIR="/etc/haproxy/backups"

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

# Function to check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_error "This script must be run as root (use sudo)"
        exit 1
    fi
}

# Function to validate input parameters
validate_input() {
    if [[ $# -lt 3 ]]; then
        print_error "Usage: $0 <backend_name> <server_ip> <server_port> [weight]"
        print_error "Example: $0 web_backend 192.168.1.15 80 100"
        exit 1
    fi
    
    BACKEND_NAME="$1"
    SERVER_IP="$2"
    SERVER_PORT="$3"
    WEIGHT="${4:-100}"
    
    # Validate IP address
    if ! [[ $SERVER_IP =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
        print_error "Invalid IP address: $SERVER_IP"
        exit 1
    fi
    
    # Validate port
    if ! [[ $SERVER_PORT =~ ^[0-9]+$ ]] || [ $SERVER_PORT -lt 1 ] || [ $SERVER_PORT -gt 65535 ]; then
        print_error "Invalid port number: $SERVER_PORT"
        exit 1
    fi
    
    # Validate weight
    if ! [[ $WEIGHT =~ ^[0-9]+$ ]] || [ $WEIGHT -lt 1 ] || [ $WEIGHT -gt 256 ]; then
        print_error "Invalid weight: $WEIGHT (must be 1-256)"
        exit 1
    fi
}

# Function to backup current configuration
backup_config() {
    print_status "Creating backup of current configuration..."
    
    mkdir -p "$BACKUP_DIR"
    BACKUP_FILE="$BACKUP_DIR/haproxy_$(date +%Y%m%d_%H%M%S).cfg"
    cp "$HAPROXY_CONFIG" "$BACKUP_FILE"
    
    print_success "Configuration backed up to: $BACKUP_FILE"
}

# Function to check if backend exists
check_backend_exists() {
    if grep -q "backend $BACKEND_NAME" "$HAPROXY_CONFIG"; then
        return 0
    else
        return 1
    fi
}

# Function to add server to existing backend
add_server_to_backend() {
    print_status "Adding server to existing backend: $BACKEND_NAME"
    
    # Generate server name
    SERVER_NAME="server_$(echo $SERVER_IP | tr '.' '_')_$SERVER_PORT"
    
    # Check if server already exists
    if grep -q "server $SERVER_NAME $SERVER_IP:$SERVER_PORT" "$HAPROXY_CONFIG"; then
        print_warning "Server $SERVER_IP:$SERVER_PORT already exists in backend $BACKEND_NAME"
        return 0
    fi
    
    # Add server to backend
    sed -i "/backend $BACKEND_NAME/a\    server $SERVER_NAME $SERVER_IP:$SERVER_PORT check weight $WEIGHT" "$HAPROXY_CONFIG"
    
    print_success "Server $SERVER_IP:$SERVER_PORT added to backend $BACKEND_NAME with weight $WEIGHT"
}

# Function to create new backend
create_new_backend() {
    print_status "Creating new backend: $BACKEND_NAME"
    
    # Ask user for backend type
    echo "Select backend type:"
    echo "1) HTTP"
    echo "2) HTTPS"
    echo "3) TCP"
    echo "4) Custom"
    read -p "Enter choice (1-4): " BACKEND_TYPE
    
    case $BACKEND_TYPE in
        1)
            BACKEND_MODE="http"
            BACKEND_OPTIONS="option httpchk GET /health"
            ;;
        2)
            BACKEND_MODE="http"
            BACKEND_OPTIONS="option httpchk GET /health"
            ;;
        3)
            BACKEND_MODE="tcp"
            BACKEND_OPTIONS="option tcp-check"
            ;;
        4)
            read -p "Enter backend mode (http/tcp): " BACKEND_MODE
            read -p "Enter backend options: " BACKEND_OPTIONS
            ;;
        *)
            print_error "Invalid choice"
            exit 1
            ;;
    esac
    
    # Generate server name
    SERVER_NAME="server_$(echo $SERVER_IP | tr '.' '_')_$SERVER_PORT"
    
    # Add new backend to configuration
    cat >> "$HAPROXY_CONFIG" << EOF

# $BACKEND_NAME Backend
backend $BACKEND_NAME
    mode $BACKEND_MODE
    balance roundrobin
    $BACKEND_OPTIONS
    server $SERVER_NAME $SERVER_IP:$SERVER_PORT check weight $WEIGHT
EOF
    
    print_success "New backend $BACKEND_NAME created with server $SERVER_IP:$SERVER_PORT"
}

# Function to add frontend for new backend
add_frontend() {
    read -p "Do you want to add a frontend for this backend? (y/n): " ADD_FRONTEND
    
    if [[ $ADD_FRONTEND =~ ^[Yy]$ ]]; then
        read -p "Enter frontend port: " FRONTEND_PORT
        read -p "Enter frontend name (default: ${BACKEND_NAME}_front): " FRONTEND_NAME
        
        if [[ -z "$FRONTEND_NAME" ]]; then
            FRONTEND_NAME="${BACKEND_NAME}_front"
        fi
        
        # Add frontend to configuration
        cat >> "$HAPROXY_CONFIG" << EOF

# $FRONTEND_NAME Frontend
frontend $FRONTEND_NAME
    bind *:$FRONTEND_PORT
    mode http
    default_backend $BACKEND_NAME
EOF
        
        print_success "Frontend $FRONTEND_NAME added on port $FRONTEND_PORT"
    fi
}

# Function to test configuration
test_config() {
    print_status "Testing HAProxy configuration..."
    
    if haproxy -f "$HAPROXY_CONFIG" -c; then
        print_success "Configuration is valid"
        return 0
    else
        print_error "Configuration is invalid"
        return 1
    fi
}

# Function to reload HAProxy
reload_haproxy() {
    print_status "Reloading HAProxy..."
    
    if systemctl reload haproxy; then
        print_success "HAProxy reloaded successfully"
    else
        print_error "Failed to reload HAProxy"
        print_warning "You may need to restart the service manually"
        return 1
    fi
}

# Function to display current backend status
show_backend_status() {
    print_status "Current backend status:"
    
    if command -v haproxy >/dev/null 2>&1; then
        echo "Backend: $BACKEND_NAME"
        echo "Server: $SERVER_IP:$SERVER_PORT"
        echo "Weight: $WEIGHT"
        echo
        echo "HAProxy status:"
        systemctl status haproxy --no-pager -l | head -20
    fi
}

# Main execution
main() {
    echo "=== Add Backend Server Script ==="
    echo
    
    check_root
    validate_input "$@"
    
    echo "Adding server to backend:"
    echo "  Backend: $BACKEND_NAME"
    echo "  Server: $SERVER_IP:$SERVER_PORT"
    echo "  Weight: $WEIGHT"
    echo
    
    backup_config
    
    if check_backend_exists; then
        add_server_to_backend
    else
        create_new_backend
        add_frontend
    fi
    
    if test_config; then
        reload_haproxy
        show_backend_status
        print_success "Backend server added successfully!"
    else
        print_error "Configuration test failed. Please check the configuration manually."
        print_warning "Restore from backup: $BACKUP_FILE"
        exit 1
    fi
}

# Run main function
main "$@" 