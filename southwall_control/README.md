# Southwall Control Node Setup

This repository contains the configuration and scripts for managing the Southwall homelab from your Mac workstation.

## 🏗️ Infrastructure Overview

**Southwall Homelab consists of:**
- 4 Ubuntu bare-metal servers
- 2 macOS (Apple Silicon) servers
- 1 Mac control node (this machine)

## 📁 Directory Structure

```
~/southwall_control/
├── ansible/                    # Ansible configuration management
│   ├── inventory/             # Inventory files
│   └── playbooks/             # Ansible playbooks
├── netbox/                    # NetBox integration
│   ├── config.yaml           # NetBox API configuration
│   └── scripts/
│       └── netbox_client.py   # NetBox API client
├── metrics/                   # Monitoring configuration
│   ├── prometheus.yml         # Prometheus config
│   └── exporters/            # Exporter configurations
├── scripts/
│   └── collect_hw_info.py    # Hardware info collection script
├── ssh/                      # SSH key management
│   ├── deploy_keys/          # Dedicated deployment keys
│   └── key_registry.yaml     # SSH key deployment tracking
└── inventory_snapshots/       # Hardware inventory snapshots
```

## 🛠️ Installed Tools

### ✅ Completed Installations

- **Ansible 2.18.6** - Infrastructure provisioning and configuration management
- **Python 3.12.11** - Scripting and automation
- **uv 0.7.12** - Fast Python package management
- **pynetbox 7.5.0** - NetBox API client library
- **node_exporter 1.9.1** - Prometheus metrics exporter
- **requests & pyyaml** - Python dependencies for scripting

## 🚀 Quick Start

### 1. Test Hardware Collection

The hardware info collection script is ready to use:

```bash
cd ~/southwall_control
uv run scripts/collect_hw_info.py --hostname my-test-server
```

### 2. Initialize NetBox Configuration

```bash
cd ~/southwall_control
uv run netbox/scripts/netbox_client.py init-config
# Edit ~/southwall_control/netbox/config.yaml with your NetBox details
```

### 3. Start Node Exporter (for local monitoring)

```bash
brew services start node_exporter
# Metrics available at http://localhost:9100/metrics
```

## 🔑 SSH Key Management

### Your Available SSH Keys

Found the following SSH keys on your system:
- `id_ed25519.pub` (recommended for modern security)
- `id_rsa.pub` 
- `github_rsa.pub`
- `mdcb_id_ed25519.pub`
- And several others...

### Next Steps for SSH Setup

**⏳ PENDING: You need to provide server details**

To complete the SSH setup, please provide:

1. **Server hostnames/IP addresses** for your 6 Southwall servers
2. **Current SSH access method** (if any)
3. **Preferred SSH key** (recommend `id_ed25519` for security)

Example server list format:
```yaml
servers:
  ubuntu-server-1:
    hostname: 'server1.local'
    ip: '192.168.1.100'
    os: 'ubuntu'
    user: 'ubuntu'
  macos-server-1:
    hostname: 'mac1.local' 
    ip: '192.168.1.200'
    os: 'macos'
    user: 'admin'
```

## 🔧 Configuration Files

### Ansible
- Update `ansible/inventory/` with your server details
- Create playbooks in `ansible/playbooks/`

### Prometheus Monitoring
- Edit `metrics/prometheus.yml` with actual server IPs
- Configure node_exporter on each Ubuntu server
- Set up macOS-compatible exporters

### NetBox Integration
- Copy `southwall_config/env/netbox.env.example` to `southwall_config/env/netbox.env` and fill in the placeholders with real credentials (the real file is ignored by Git)
- Optionally store the secrets in `.envrc` and let `direnv` manage the environment before you start the stack
- Edit `netbox/config.yaml` with your NetBox instance URL and API token
- Use `netbox/scripts/netbox_client.py` to sync inventory

## 📊 Hardware Collection

The `collect_hw_info.py` script automatically detects the OS and collects:

**Ubuntu/Linux:**
- `lscpu`, `lshw`, `lsblk`, `dmidecode` output
- Memory and network interface information

**macOS:**
- `system_profiler` hardware data
- `diskutil` and `sysctl` information
- Network interface details

## 🐳 Future Enhancements

Ready to add:
- Docker/Podman container management
- Backup automation scripts
- Security scanning playbooks
- Log aggregation setup
- Grafana dashboards

## 📝 Usage Examples

### Collect hardware info from a remote server
```bash
ssh ubuntu@server1 'curl -s https://raw.githubusercontent.com/yourusername/southwall-control/main/scripts/collect_hw_info.py | python3 - --hostname server1'
```

### Test NetBox connection
```bash
uv run netbox/scripts/netbox_client.py test
```

### Sync all hardware snapshots to NetBox
```bash
uv run netbox/scripts/netbox_client.py sync
```

## 🚨 Security Notes

- SSH keys are managed in `ssh/key_registry.yaml`
- NetBox API tokens should be stored securely
- The Ansible vault password file (`southwall_config/ansible/.vault_pass`) is ignored by Git—create it locally and keep the password in a secure secrets manager
- Consider using dedicated SSH keys for automation
- Review and rotate keys regularly

## 🆘 Troubleshooting

### Python Environment Issues
```bash
cd ~/southwall_control
uv sync  # Refresh virtual environment
```

### SSH Connection Issues
```bash
# Test SSH connectivity
ssh -vvv user@hostname

# Check SSH key permissions
ls -la ~/.ssh/
```

### Hardware Collection Failures
- Some commands require `sudo` (lshw, dmidecode on Ubuntu)
- Ensure target systems have required tools installed

---

## 📞 Next Steps

**To complete the setup, please provide:**
1. List of your 6 server hostnames/IPs
2. Current SSH access credentials
3. Preferred SSH key choice
4. NetBox instance details (if available)

Once you provide this information, I can help you:
- Configure SSH key deployment
- Set up Ansible inventory
- Create initial playbooks
- Configure monitoring targets
