# Linux Load Balancer Makefile
# Provides easy commands for managing the load balancer setup

.PHONY: help install setup test clean backup restore status logs monitor dashboard

# Default target
help:
	@echo "Linux Load Balancer Management Commands"
	@echo "======================================"
	@echo ""
	@echo "Setup Commands:"
	@echo "  setup          - Run the main setup script"
	@echo "  install        - Install dependencies only"
	@echo "  configure      - Configure HAProxy and Keepalived"
	@echo ""
	@echo "Management Commands:"
	@echo "  start          - Start all services"
	@echo "  stop           - Stop all services"
	@echo "  restart        - Restart all services"
	@echo "  reload         - Reload HAProxy configuration"
	@echo "  status         - Show service status"
	@echo ""
	@echo "Monitoring Commands:"
	@echo "  monitor        - Start health monitoring"
	@echo "  logs           - Show recent logs"
	@echo "  dashboard      - Open monitoring dashboard"
	@echo "  test           - Run health checks"
	@echo ""
	@echo "Maintenance Commands:"
	@echo "  backup         - Backup current configuration"
	@echo "  restore        - Restore from backup"
	@echo "  clean          - Clean up temporary files"
	@echo ""
	@echo "Utility Commands:"
	@echo "  add-backend    - Add new backend server"
	@echo "  remove-backend - Remove backend server"
	@echo "  ssl-setup      - Setup SSL certificates"
	@echo "  firewall       - Configure firewall rules"

# Check if running as root
check-root:
	@if [ "$$(id -u)" != "0" ]; then \
		echo "Error: This command requires root privileges (use sudo)"; \
		exit 1; \
	fi

# Install dependencies
install: check-root
	@echo "Installing dependencies..."
	@if command -v apt-get >/dev/null 2>&1; then \
		apt-get update && apt-get install -y haproxy keepalived rsyslog curl wget net-tools socat; \
	elif command -v yum >/dev/null 2>&1; then \
		yum install -y haproxy keepalived rsyslog curl wget net-tools socat; \
	elif command -v dnf >/dev/null 2>&1; then \
		dnf install -y haproxy keepalived rsyslog curl wget net-tools socat; \
	else \
		echo "Unsupported package manager"; \
		exit 1; \
	fi
	@echo "Dependencies installed successfully"

# Run main setup
setup: check-root
	@echo "Running Linux Load Balancer setup..."
	@chmod +x setup_loadbalancer.sh
	@./setup_loadbalancer.sh

# Configure services
configure: check-root
	@echo "Configuring HAProxy and Keepalived..."
	@mkdir -p /etc/haproxy/ssl
	@mkdir -p /var/log/haproxy
	@mkdir -p /var/lib/haproxy
	@mkdir -p /etc/keepalived
	@cp config/haproxy.cfg /etc/haproxy/
	@cp config/keepalived.conf /etc/keepalived/
	@chown -R haproxy:haproxy /var/log/haproxy /var/lib/haproxy /etc/haproxy/ssl
	@echo "Configuration files copied and permissions set"

# Start services
start: check-root
	@echo "Starting load balancer services..."
	@systemctl start haproxy
	@systemctl start keepalived
	@systemctl enable haproxy
	@systemctl enable keepalived
	@echo "Services started and enabled"

# Stop services
stop: check-root
	@echo "Stopping load balancer services..."
	@systemctl stop keepalived
	@systemctl stop haproxy
	@echo "Services stopped"

# Restart services
restart: check-root
	@echo "Restarting load balancer services..."
	@systemctl restart haproxy
	@systemctl restart keepalived
	@echo "Services restarted"

# Reload HAProxy configuration
reload: check-root
	@echo "Reloading HAProxy configuration..."
	@if haproxy -f /etc/haproxy/haproxy.cfg -c; then \
		systemctl reload haproxy; \
		echo "HAProxy configuration reloaded successfully"; \
	else \
		echo "Error: Invalid HAProxy configuration"; \
		exit 1; \
	fi

# Show service status
status: check-root
	@echo "=== Load Balancer Service Status ==="
	@echo ""
	@echo "HAProxy Status:"
	@systemctl status haproxy --no-pager -l | head -20
	@echo ""
	@echo "Keepalived Status:"
	@systemctl status keepalived --no-pager -l | head -20
	@echo ""
	@echo "Active Connections:"
	@if [ -S /run/haproxy/admin.sock ]; then \
		echo "show stat" | socat /run/haproxy/admin.sock stdio | grep FRONTEND | head -5; \
	else \
		echo "HAProxy socket not available"; \
	fi

# Start health monitoring
monitor: check-root
	@echo "Starting health monitoring..."
	@chmod +x scripts/health_check.sh
	@./scripts/health_check.sh -i 60 -v

# Show recent logs
logs: check-root
	@echo "=== Recent Load Balancer Logs ==="
	@echo ""
	@echo "HAProxy Logs:"
	@if [ -f /var/log/haproxy.log ]; then \
		tail -20 /var/log/haproxy.log; \
	else \
		echo "HAProxy log file not found"; \
	fi
	@echo ""
	@echo "Keepalived Logs:"
	@journalctl -u keepalived -n 20 --no-pager
	@echo ""
	@echo "System Logs (HAProxy related):"
	@journalctl -u haproxy -n 20 --no-pager

# Open monitoring dashboard
dashboard:
	@echo "Opening monitoring dashboard..."
	@if command -v xdg-open >/dev/null 2>&1; then \
		xdg-open monitoring/stats_dashboard.html; \
	elif command -v open >/dev/null 2>&1; then \
		open monitoring/stats_dashboard.html; \
	else \
		echo "Please open monitoring/stats_dashboard.html in your web browser"; \
	fi

# Run health checks
test: check-root
	@echo "Running health checks..."
	@chmod +x scripts/health_check.sh
	@./scripts/health_check.sh

# Backup configuration
backup: check-root
	@echo "Creating configuration backup..."
	@BACKUP_DIR="/etc/haproxy/backups/$$(date +%Y%m%d_%H%M%S)"; \
	mkdir -p "$$BACKUP_DIR"; \
	cp /etc/haproxy/haproxy.cfg "$$BACKUP_DIR/"; \
	cp /etc/keepalived/keepalived.conf "$$BACKUP_DIR/"; \
	echo "Configuration backed up to: $$BACKUP_DIR"

# Restore from backup
restore: check-root
	@echo "Available backups:"
	@ls -la /etc/haproxy/backups/ 2>/dev/null || echo "No backups found"
	@echo ""
	@read -p "Enter backup directory to restore from: " BACKUP_DIR; \
	if [ -d "/etc/haproxy/backups/$$BACKUP_DIR" ]; then \
		cp "/etc/haproxy/backups/$$BACKUP_DIR/haproxy.cfg" /etc/haproxy/; \
		cp "/etc/haproxy/backups/$$BACKUP_DIR/keepalived.conf" /etc/keepalived/; \
		echo "Configuration restored from: $$BACKUP_DIR"; \
		echo "Please restart services to apply changes"; \
	else \
		echo "Backup directory not found: $$BACKUP_DIR"; \
		exit 1; \
	fi

# Clean up temporary files
clean:
	@echo "Cleaning up temporary files..."
	@rm -f /tmp/loadbalancer_health_report_*.txt
	@rm -f /tmp/haproxy_*.tmp
	@echo "Cleanup completed"

# Add backend server
add-backend: check-root
	@echo "Adding backend server..."
	@chmod +x scripts/add_backend.sh
	@echo "Usage: make add-backend BACKEND=name IP=ip PORT=port [WEIGHT=weight]"
	@if [ -n "$(BACKEND)" ] && [ -n "$(IP)" ] && [ -n "$(PORT)" ]; then \
		./scripts/add_backend.sh "$(BACKEND)" "$(IP)" "$(PORT)" "$(WEIGHT)"; \
	else \
		echo "Example: make add-backend BACKEND=web_backend IP=192.168.1.15 PORT=80 WEIGHT=100"; \
	fi

# Remove backend server
remove-backend: check-root
	@echo "Removing backend server..."
	@echo "Please edit /etc/haproxy/haproxy.cfg manually to remove servers"
	@echo "Then run: make reload"

# Setup SSL certificates
ssl-setup: check-root
	@echo "Setting up SSL certificates..."
	@mkdir -p /etc/haproxy/ssl
	@echo "Please place your SSL certificates in /etc/haproxy/ssl/"
	@echo "Then update the HAProxy configuration to use them"
	@echo "Example: bind *:443 ssl crt /etc/haproxy/ssl/cert.pem"

# Configure firewall
firewall: check-root
	@echo "Configuring firewall rules..."
	@if systemctl is-active --quiet firewalld; then \
		firewall-cmd --permanent --add-service=http; \
		firewall-cmd --permanent --add-service=https; \
		firewall-cmd --permanent --add-port=8080/tcp; \
		firewall-cmd --reload; \
		echo "Firewalld configured"; \
	elif command -v ufw >/dev/null 2>&1; then \
		ufw allow 80/tcp; \
		ufw allow 443/tcp; \
		ufw allow 8080/tcp; \
		echo "UFW configured"; \
	else \
		echo "No firewall detected, please configure manually"; \
	fi

# Validate configuration
validate: check-root
	@echo "Validating HAProxy configuration..."
	@if haproxy -f /etc/haproxy/haproxy.cfg -c; then \
		echo "HAProxy configuration is valid"; \
	else \
		echo "HAProxy configuration has errors"; \
		exit 1; \
	fi
	@echo "Validating Keepalived configuration..."
	@if keepalived -t -f /etc/keepalived/keepalived.conf; then \
		echo "Keepalived configuration is valid"; \
	else \
		echo "Keepalived configuration has errors"; \
		exit 1; \
	fi

# Show configuration files
config:
	@echo "=== Current Configuration Files ==="
	@echo ""
	@echo "HAProxy Configuration:"
	@echo "File: /etc/haproxy/haproxy.cfg"
	@if [ -f /etc/haproxy/haproxy.cfg ]; then \
		echo "Status: EXISTS"; \
		echo "Size: $$(wc -l < /etc/haproxy/haproxy.cfg) lines"; \
	else \
		echo "Status: NOT FOUND"; \
	fi
	@echo ""
	@echo "Keepalived Configuration:"
	@echo "File: /etc/keepalived/keepalived.conf"
	@if [ -f /etc/keepalived/keepalived.conf ]; then \
		echo "Status: EXISTS"; \
		echo "Size: $$(wc -l < /etc/keepalived/keepalived.conf) lines"; \
	else \
		echo "Status: NOT FOUND"; \
	fi

# Show statistics
stats: check-root
	@echo "=== HAProxy Statistics ==="
	@if [ -S /run/haproxy/admin.sock ]; then \
		echo "show stat" | socat /run/haproxy/admin.sock stdio | head -20; \
	else \
		echo "HAProxy socket not available"; \
		echo "Please ensure HAProxy is running"; \
	fi

# Show backend servers
backends: check-root
	@echo "=== Backend Servers ==="
	@if [ -S /run/haproxy/admin.sock ]; then \
		echo "show stat" | socat /run/haproxy/admin.sock stdio | grep BACKEND | head -10; \
	else \
		echo "HAProxy socket not available"; \
	fi

# Show frontend status
frontends: check-root
	@echo "=== Frontend Status ==="
	@if [ -S /run/haproxy/admin.sock ]; then \
		echo "show stat" | socat /run/haproxy/admin.sock stdio | grep FRONTEND | head -10; \
	else \
		echo "HAProxy socket not available"; \
	fi

# Quick setup (install + configure + start)
quick-setup: check-root install configure start
	@echo "Quick setup completed!"
	@echo "Services are now running"
	@echo "Access statistics at: http://localhost:8080/stats"
	@echo "Username: admin, Password: admin"

# Full setup (complete installation)
full-setup: check-root quick-setup firewall
	@echo "Full setup completed!"
	@echo "Load balancer is fully configured and running"
	@echo "Firewall rules have been configured"
	@echo "Run 'make status' to check service status"

# Development setup
dev-setup: check-root
	@echo "Setting up development environment..."
	@mkdir -p /etc/haproxy/ssl
	@mkdir -p /var/log/haproxy
	@mkdir -p /var/lib/haproxy
	@mkdir -p /etc/keepalived
	@cp config/haproxy.cfg /etc/haproxy/
	@cp config/keepalived.conf /etc/keepalived/
	@chown -R haproxy:haproxy /var/log/haproxy /var/lib/haproxy /etc/haproxy/ssl
	@echo "Development environment setup completed"
	@echo "Run 'make start' to start services"

# Show project information
info:
	@echo "=== Linux Load Balancer Project ==="
	@echo "Version: 1.0.0"
	@echo "Author: System Administrator"
	@echo ""
	@echo "Components:"
	@echo "  - HAProxy: Advanced load balancer"
	@echo "  - Keepalived: High availability"
	@echo "  - Monitoring: Health checks and dashboard"
	@echo "  - Scripts: Management utilities"
	@echo ""
	@echo "Documentation: docs/"
	@echo "Configuration: config/"
	@echo "Scripts: scripts/"
	@echo "Monitoring: monitoring/" 