# Linux Load Balancer

A comprehensive script and configuration setup for creating a load balancer on Linux systems using HAProxy and Keepalived for high availability.

## Features

- **HAProxy Load Balancer**: Advanced TCP/HTTP load balancing with health checks
- **Keepalived**: High availability with VRRP protocol for failover
- **Multiple Backend Support**: HTTP, HTTPS, TCP, and custom protocols
- **Health Monitoring**: Automatic backend health checks and failover
- **SSL Termination**: Built-in SSL certificate management
- **Statistics Dashboard**: Web-based monitoring interface
- **Logging**: Comprehensive logging with rotation

## Prerequisites

- Linux system (Ubuntu 20.04+, CentOS 7+, RHEL 7+)
- Root or sudo access
- At least 2 network interfaces (recommended)
- Backend servers to load balance

## Quick Start

1. Clone this repository:
```bash
git clone <repository-url>
cd linux-loadbalancer
```

2. Run the setup script:
```bash
sudo ./setup_loadbalancer.sh
```

3. Configure your backend servers in `config/haproxy.cfg`

4. Start the services:
```bash
sudo systemctl start haproxy
sudo systemctl start keepalived
```

## Project Structure

```
linux-loadbalancer/
├── setup_loadbalancer.sh      # Main setup script
├── config/                    # Configuration files
│   ├── haproxy.cfg           # HAProxy configuration
│   ├── keepalived.conf       # Keepalived configuration
│   └── ssl/                  # SSL certificates directory
├── scripts/                   # Utility scripts
│   ├── add_backend.sh        # Add new backend server
│   ├── remove_backend.sh     # Remove backend server
│   ├── health_check.sh       # Health check script
│   └── backup_config.sh      # Configuration backup
├── monitoring/                # Monitoring and logging
│   ├── logrotate.conf        # Log rotation configuration
│   └── stats_dashboard.html  # Statistics dashboard
└── docs/                      # Documentation
    ├── haproxy_guide.md      # HAProxy configuration guide
    ├── keepalived_guide.md   # Keepalived setup guide
    └── troubleshooting.md    # Common issues and solutions
```

## Configuration

### HAProxy Configuration

The main configuration file is located at `config/haproxy.cfg`. Key sections include:

- **Global**: Global settings and logging
- **Defaults**: Default values for all sections
- **Frontend**: Client-facing configurations
- **Backend**: Server pool configurations
- **Listen**: Combined frontend/backend configurations

### Keepalived Configuration

Keepalived configuration is in `config/keepalived.conf` and handles:

- VRRP instance configuration
- Virtual IP addresses
- Health check scripts
- Failover priorities

## Monitoring

Access the HAProxy statistics dashboard at:
- **URL**: `http://your-loadbalancer-ip:8080/stats`
- **Username**: admin
- **Password**: admin (change this in production!)

## Security Considerations

- Change default passwords
- Restrict access to statistics dashboard
- Use SSL certificates for HTTPS
- Configure firewall rules
- Regular security updates

## Troubleshooting

Common issues and solutions are documented in `docs/troubleshooting.md`.

## License

MIT License - see LICENSE file for details.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## Support

For issues and questions:
- Check the troubleshooting guide
- Review the documentation
- Open an issue on GitHub 