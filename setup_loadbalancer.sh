#!/bin/bash

# Linux Load Balancer Setup Script
# This script installs and configures HAProxy + Keepalived for high-availability load balancing
# Author: System Administrator
# Version: 1.0.0

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration variables
HAPROXY_USER="haproxy"
HAPROXY_GROUP="haproxy"
STATS_PORT="8080"
STATS_USER="admin"
STATS_PASS="admin"
VIRTUAL_IP=""
INTERFACE="eth0"
PRIORITY="100"
BACKEND_SERVERS=()

# Logging
LOG_FILE="/var/log/loadbalancer_setup.log"
exec 1> >(tee -a "$LOG_FILE")
exec 2> >(tee -a "$LOG_FILE" >&2)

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

# Function to detect OS and package manager
detect_os() {
    print_status "Detecting operating system..."
    
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$NAME
        VER=$VERSION_ID
    elif type lsb_release >/dev/null 2>&1; then
        OS=$(lsb_release -si)
        VER=$(lsb_release -sr)
    elif [[ -f /etc/lsb-release ]]; then
        . /etc/lsb-release
        OS=$DISTRIB_ID
        VER=$DISTRIB_RELEASE
    elif [[ -f /etc/debian_version ]]; then
        OS=Debian
        VER=$(cat /etc/debian_version)
    elif [[ -f /etc/SuSe-release ]]; then
        OS=SuSE
    elif [[ -f /etc/redhat-release ]]; then
        OS=RedHat
    else
        OS=$(uname -s)
        VER=$(uname -r)
    fi
    
    print_success "Detected OS: $OS $VER"
    
    # Set package manager
    if command -v apt-get >/dev/null 2>&1; then
        PKG_MANAGER="apt"
    elif command -v yum >/dev/null 2>&1; then
        PKG_MANAGER="yum"
    elif command -v dnf >/dev/null 2>&1; then
        PKG_MANAGER="dnf"
    else
        print_error "Unsupported package manager"
        exit 1
    fi
    
    print_success "Using package manager: $PKG_MANAGER"
}

# Function to update system packages
update_system() {
    print_status "Updating system packages..."
    
    case $PKG_MANAGER in
        "apt")
            apt-get update
            apt-get upgrade -y
            ;;
        "yum"|"dnf")
            $PKG_MANAGER update -y
            ;;
    esac
    
    print_success "System packages updated"
}

# Function to install dependencies
install_dependencies() {
    print_status "Installing dependencies..."
    
    case $PKG_MANAGER in
        "apt")
            apt-get install -y haproxy keepalived rsyslog curl wget net-tools
            ;;
        "yum"|"dnf")
            $PKG_MANAGER install -y haproxy keepalived rsyslog curl wget net-tools
            ;;
    esac
    
    print_success "Dependencies installed"
}

# Function to create HAProxy user and group
setup_haproxy_user() {
    print_status "Setting up HAProxy user and group..."
    
    if ! getent group $HAPROXY_GROUP >/dev/null 2>&1; then
        groupadd $HAPROXY_GROUP
        print_success "Created group: $HAPROXY_GROUP"
    fi
    
    if ! getent passwd $HAPROXY_USER >/dev/null 2>&1; then
        useradd -r -g $HAPROXY_GROUP -s /bin/false $HAPROXY_USER
        print_success "Created user: $HAPROXY_USER"
    fi
}

# Function to create directories
create_directories() {
    print_status "Creating necessary directories..."
    
    mkdir -p /etc/haproxy/ssl
    mkdir -p /var/log/haproxy
    mkdir -p /var/lib/haproxy
    mkdir -p /etc/keepalived
    
    # Set proper permissions
    chown -R $HAPROXY_USER:$HAPROXY_GROUP /var/log/haproxy
    chown -R $HAPROXY_USER:$HAPROXY_GROUP /var/lib/haproxy
    chown -R $HAPROXY_USER:$HAPROXY_GROUP /etc/haproxy/ssl
    
    print_success "Directories created and permissions set"
}

# Function to configure HAProxy
configure_haproxy() {
    print_status "Configuring HAProxy..."
    
    cat > /etc/haproxy/haproxy.cfg << EOF
global
    log /dev/log local0
    log /dev/log local1 notice
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin expose-fd listeners
    stats timeout 30s
    user $HAPROXY_USER
    group $HAPROXY_GROUP
    daemon

defaults
    log     global
    mode    http
    option  httplog
    option  dontlognull
    timeout connect 5000
    timeout client  50000
    timeout server  50000

# Statistics dashboard
frontend stats
    bind *:$STATS_PORT
    mode http
    stats enable
    stats uri /stats
    stats refresh 10s
    stats auth $STATS_USER:$STATS_PASS
    stats admin if TRUE

# HTTP frontend
frontend http_front
    bind *:80
    mode http
    default_backend http_back

# HTTPS frontend (uncomment and configure SSL certificates)
# frontend https_front
#     bind *:443 ssl crt /etc/haproxy/ssl/cert.pem
#     mode http
#     default_backend https_back

# HTTP backend
backend http_back
    mode http
    balance roundrobin
    option httpchk GET /health
    http-check expect status 200
    server web1 192.168.1.10:80 check
    server web2 192.168.1.11:80 check
    server web3 192.168.1.12:80 check

# HTTPS backend (uncomment if using HTTPS)
# backend https_back
#     mode http
#     balance roundrobin
#     option httpchk GET /health
#     http-check expect status 200
#     server web1 192.168.1.10:443 check ssl verify none
#     server web2 192.168.1.11:443 check ssl verify none
#     server web3 192.168.1.12:443 check ssl verify none
EOF
    
    print_success "HAProxy configuration created"
}

# Function to configure Keepalived
configure_keepalived() {
    print_status "Configuring Keepalived..."
    
    cat > /etc/keepalived/keepalived.conf << EOF
vrrp_script check_haproxy {
    script "killall -0 haproxy"
    interval 2
    weight 2
}

vrrp_instance VI_1 {
    state MASTER
    interface $INTERFACE
    virtual_router_id 51
    priority $PRIORITY
    advert_int 1
    authentication {
        auth_type PASS
        auth_pass 12345
    }
    virtual_ipaddress {
        $VIRTUAL_IP
    }
    track_script {
        check_haproxy
    }
}
EOF
    
    print_success "Keepalived configuration created"
}

# Function to configure rsyslog for HAProxy
configure_logging() {
    print_status "Configuring logging..."
    
    cat > /etc/rsyslog.d/99-haproxy.conf << EOF
local0.* /var/log/haproxy.log
local1.* /var/log/haproxy.log
EOF
    
    systemctl restart rsyslog
    print_success "Logging configured"
}

# Function to configure log rotation
configure_logrotate() {
    print_status "Configuring log rotation..."
    
    cat > /etc/logrotate.d/haproxy << EOF
/var/log/haproxy.log {
    daily
    rotate 52
    missingok
    notifempty
    compress
    delaycompress
    create 644 $HAPROXY_USER $HAPROXY_GROUP
    postrotate
        systemctl reload haproxy
    endscript
}
EOF
    
    print_success "Log rotation configured"
}

# Function to enable and start services
start_services() {
    print_status "Starting services..."
    
    # Enable services to start on boot
    systemctl enable haproxy
    systemctl enable keepalived
    
    # Start services
    systemctl start haproxy
    systemctl start keepalived
    
    # Check service status
    if systemctl is-active --quiet haproxy; then
        print_success "HAProxy service started successfully"
    else
        print_error "Failed to start HAProxy service"
        exit 1
    fi
    
    if systemctl is-active --quiet keepalived; then
        print_success "Keepalived service started successfully"
    else
        print_error "Failed to start Keepalived service"
        exit 1
    fi
}

# Function to configure firewall
configure_firewall() {
    print_status "Configuring firewall..."
    
    # Check if firewalld is running
    if systemctl is-active --quiet firewalld; then
        firewall-cmd --permanent --add-service=http
        firewall-cmd --permanent --add-service=https
        firewall-cmd --permanent --add-port=$STATS_PORT/tcp
        firewall-cmd --reload
        print_success "Firewalld configured"
    elif command -v ufw >/dev/null 2>&1; then
        ufw allow 80/tcp
        ufw allow 443/tcp
        ufw allow $STATS_PORT/tcp
        print_success "UFW configured"
    else
        print_warning "No firewall detected, please configure manually"
    fi
}

# Function to display final status
display_status() {
    print_success "Load balancer setup completed successfully!"
    echo
    echo "=== Service Status ==="
    systemctl status haproxy --no-pager -l
    echo
    systemctl status keepalived --no-pager -l
    echo
    echo "=== Configuration Files ==="
    echo "HAProxy config: /etc/haproxy/haproxy.cfg"
    echo "Keepalived config: /etc/keepalived/keepalived.conf"
    echo "Log file: /var/log/haproxy.log"
    echo
    echo "=== Statistics Dashboard ==="
    echo "URL: http://$(hostname -I | awk '{print $1}'):$STATS_PORT/stats"
    echo "Username: $STATS_USER"
    echo "Password: $STATS_PASS"
    echo
    echo "=== Next Steps ==="
    echo "1. Edit /etc/haproxy/haproxy.cfg to add your backend servers"
    echo "2. Configure SSL certificates if needed"
    echo "3. Test the load balancer"
    echo "4. Monitor logs at /var/log/haproxy.log"
    echo
    echo "=== Security Notes ==="
    echo "- Change default passwords in configuration files"
    echo "- Restrict access to statistics dashboard"
    echo "- Configure SSL certificates for production use"
}

# Function to get user input
get_user_input() {
    echo "=== Linux Load Balancer Setup ==="
    echo
    
    read -p "Enter virtual IP address for load balancer: " VIRTUAL_IP
    if [[ -z "$VIRTUAL_IP" ]]; then
        print_error "Virtual IP is required"
        exit 1
    fi
    
    read -p "Enter network interface (default: eth0): " INTERFACE_INPUT
    if [[ -n "$INTERFACE_INPUT" ]]; then
        INTERFACE=$INTERFACE_INPUT
    fi
    
    read -p "Enter VRRP priority (default: 100): " PRIORITY_INPUT
    if [[ -n "$PRIORITY_INPUT" ]]; then
        PRIORITY=$PRIORITY_INPUT
    fi
    
    echo
    echo "Backend servers (enter IP:port, one per line, empty line to finish):"
    echo "Example: 192.168.1.10:80"
    while true; do
        read -p "Backend server: " BACKEND_SERVER
        if [[ -z "$BACKEND_SERVER" ]]; then
            break
        fi
        BACKEND_SERVERS+=("$BACKEND_SERVER")
    done
    
    if [[ ${#BACKEND_SERVERS[@]} -eq 0 ]]; then
        print_warning "No backend servers specified, using defaults"
    fi
}

# Function to update configuration with user input
update_config_with_user_input() {
    if [[ ${#BACKEND_SERVERS[@]} -gt 0 ]]; then
        print_status "Updating configuration with user-specified backend servers..."
        
        # Update HAProxy config with user backend servers
        sed -i '/server web1/d' /etc/haproxy/haproxy.cfg
        sed -i '/server web2/d' /etc/haproxy/haproxy.cfg
        sed -i '/server web3/d' /etc/haproxy/haproxy.cfg
        
        for server in "${BACKEND_SERVERS[@]}"; do
            sed -i "/# HTTP backend/a\    server backend_$server $server check" /etc/haproxy/haproxy.cfg
        done
        
        print_success "Configuration updated with user backend servers"
    fi
}

# Main execution
main() {
    echo "Starting Linux Load Balancer setup..."
    echo "Log file: $LOG_FILE"
    echo
    
    check_root
    detect_os
    get_user_input
    update_system
    install_dependencies
    setup_haproxy_user
    create_directories
    configure_haproxy
    configure_keepalived
    configure_logging
    configure_logrotate
    update_config_with_user_input
    configure_firewall
    start_services
    display_status
}

# Run main function
main "$@" 