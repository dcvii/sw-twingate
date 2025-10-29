# Iron Server - HashiCorp Vault Setup Guide

**Server**: iron (192.168.1.236)
**Role**: Secure Secrets Management Server
**Purpose**: Store and manage credentials for local job execution across all agents
**Date**: 2025-10-28

---

## Overview

Iron has been designated as the secure secrets management server for the Southwall infrastructure. It will run HashiCorp Vault natively (via systemd) to provide:

- Centralized secrets storage for all automation agents
- Secure credential management for local job execution
- API-based secret retrieval for scripts and applications
- Audit logging of all secret access
- Future integration with Twingate for remote access

### Why Vault?

**Chosen over**:
- AWS KMS (cloud dependency, cost)
- gopass (CLI-focused, less suitable for programmatic access)

**Benefits**:
- Self-hosted (no cloud dependency)
- Native systemd installation (no Docker required)
- Excellent API for automation
- Dynamic secrets support
- Comprehensive audit logging
- Enterprise-grade security

---

## Server Specifications

### Hardware
- **CPU**: Intel Celeron N3050 @ 1.60GHz (2 cores)
- **Memory**: 7.7 GB
- **Disk**: 457 GB (32 GB used, 402 GB available)
- **Network**: enp3s0 (wired ethernet)
- **OS**: Ubuntu 24.04.2 LTS (Noble Numbat)
- **Kernel**: 6.8.0-79-generic
- **Architecture**: amd64

### Resource Analysis
- **Low CPU**: Adequate for Vault (lightweight service)
- **Sufficient Memory**: 6 GB available, Vault uses ~100-200 MB
- **Ample Disk**: 402 GB free for secrets storage and logs
- **Wired Network**: Reliable connectivity
- **Minimal Services**: Currently underutilized, perfect for dedicated secrets server

---

## Installation Instructions

### Prerequisites

1. SSH access to iron with sudo privileges
2. Internet connectivity for package downloads
3. ~15 minutes for installation and configuration

### Installation Methods

#### Method 1: Automated Script (RECOMMENDED)

The installation script has been uploaded to iron at `/tmp/install-vault-iron.sh`.

```bash
# SSH to iron
ssh sixo@192.168.1.236

# Run the installation script
bash /tmp/install-vault-iron.sh

# Follow the prompts (will ask for sudo password)
```

The script will:
1. Install prerequisites (wget, gpg, curl)
2. Add HashiCorp GPG key and repository
3. Install Vault via apt
4. Create configuration directories
5. Write Vault configuration file
6. Set proper permissions

#### Method 2: Manual Installation

If you prefer manual control:

```bash
# SSH to iron
ssh sixo@192.168.1.236

# Add HashiCorp repository
wget -O- https://apt.releases.hashicorp.com/gpg | \
  sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
  sudo tee /etc/apt/sources.list.d/hashicorp.list

# Install Vault
sudo apt-get update
sudo apt-get install -y vault

# Verify
vault version
```

---

## Post-Installation Configuration

### Step 1: Enable and Start Vault Service

```bash
# Enable Vault to start on boot
sudo systemctl enable vault

# Start Vault service
sudo systemctl start vault

# Check status
sudo systemctl status vault

# View logs
sudo journalctl -u vault -f
```

### Step 2: Set Environment Variable

```bash
# Add to your ~/.bashrc or ~/.zshrc
export VAULT_ADDR='http://127.0.0.1:8200'

# Or set temporarily
export VAULT_ADDR='http://127.0.0.1:8200'
```

### Step 3: Initialize Vault (CRITICAL - DO THIS ONCE)

```bash
# Initialize Vault
vault operator init

# Output will look like:
# Unseal Key 1: <key1>
# Unseal Key 2: <key2>
# Unseal Key 3: <key3>
# Unseal Key 4: <key4>
# Unseal Key 5: <key5>
#
# Initial Root Token: <root-token>

# ⚠️ CRITICAL: Save these keys and token in a SECURE location!
# You need 3 of 5 keys to unseal Vault
# The root token is needed for initial authentication
```

**IMPORTANT**:
- **Save the unseal keys and root token immediately**
- Store them in a password manager or secure vault
- Never commit them to git
- You cannot retrieve these later if lost

### Step 4: Unseal Vault

Vault starts in a sealed state. You need to unseal it with 3 of the 5 unseal keys:

```bash
# Unseal Vault (run 3 times with different keys)
vault operator unseal
# Enter unseal key 1

vault operator unseal
# Enter unseal key 2

vault operator unseal
# Enter unseal key 3

# Check status
vault status
# Should show "Sealed: false"
```

### Step 5: Authenticate with Root Token

```bash
# Login with root token
vault login
# Enter the root token from init step

# Verify access
vault token lookup
```

---

## Vault Configuration

The Vault configuration is located at `/etc/vault.d/vault.hcl`:

```hcl
# Vault Configuration for Iron Server
# Purpose: Secrets management for local job execution
# Storage: Integrated storage (Raft)

ui = true

storage "raft" {
  path    = "/opt/vault/data"
  node_id = "iron"
}

listener "tcp" {
  address       = "127.0.0.1:8200"
  tls_disable   = 1
  # Note: TLS disabled for localhost-only access
  # Will be secured via Twingate for remote access
}

api_addr = "http://127.0.0.1:8200"
cluster_addr = "https://127.0.0.1:8201"

# Disable mlock for development
disable_mlock = true

# Log level
log_level = "Info"

# Telemetry disabled
telemetry {
  disable_hostname = true
}
```

### Configuration Details

- **Storage**: Raft (integrated storage, no external DB required)
- **Data Location**: `/opt/vault/data`
- **API Endpoint**: `http://127.0.0.1:8200` (localhost only)
- **UI Enabled**: Yes (accessible at http://127.0.0.1:8200/ui)
- **TLS**: Disabled (localhost only, Twingate will provide encrypted tunnel)
- **mlock**: Disabled (not needed for this use case)

---

## Basic Vault Operations

### Create a Secret

```bash
# Enable KV v2 secrets engine (if not already enabled)
vault secrets enable -version=2 kv

# Write a secret
vault kv put kv/my-app/database \
  username="dbuser" \
  password="securepassword"

# Read a secret
vault kv get kv/my-app/database

# Get specific field
vault kv get -field=password kv/my-app/database
```

### Secrets Organization

Recommended structure for agent secrets:

```
kv/
├── agents/
│   ├── ansible/
│   │   ├── ssh-keys
│   │   └── sudo-passwords
│   ├── terraform/
│   │   ├── aws-credentials
│   │   └── api-tokens
│   └── scripts/
│       ├── api-keys
│       └── service-accounts
├── databases/
│   ├── postgresql
│   ├── mysql
│   └── redis
└── external-services/
    ├── github
    ├── slack
    └── smtp
```

### Create Policies

```bash
# Create a read-only policy for automation agents
vault policy write agent-readonly - <<EOF
path "kv/data/agents/*" {
  capabilities = ["read", "list"]
}
EOF

# Create a policy with write access for admins
vault policy write admin - <<EOF
path "kv/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}
EOF
```

### Create Tokens for Agents

```bash
# Create a token with agent-readonly policy
vault token create -policy=agent-readonly -ttl=720h -period=720h

# Output:
# Key                  Value
# ---                  -----
# token                hvs.CAESI...
# token_accessor       ...
# token_duration       720h
# token_renewable      true
# token_policies       ["agent-readonly" "default"]

# Save this token for use by automation scripts
```

---

## Security Considerations

### Current Configuration (Phase 1)

✅ **Implemented**:
- Vault listening on localhost only (127.0.0.1:8200)
- Not exposed to network
- Native systemd service (no Docker attack surface)
- Audit logging enabled by default

⚠️ **Future Improvements**:
- Enable TLS for API endpoint
- Implement auto-unseal (AWS KMS, transit, etc.)
- Set up firewall rules (UFW)
- Configure Vault audit device
- Implement break-glass procedures

### After Twingate Deployment (Phase 2)

Once Twingate is operational:
1. Create Twingate resource: `iron-vault-8200`
2. Restrict access to admin team only
3. Require MFA for Vault access
4. All remote access via Twingate's encrypted tunnel
5. Enable Vault audit logging to external system

### Access Control

**Who Should Have Access**:
- Infrastructure admins (via Twingate)
- Automation agents (via API tokens with limited policies)
- CI/CD pipelines (via AppRole authentication)

**Who Should NOT Have Access**:
- End users (unless specific need)
- Public internet (blocked by localhost binding + future firewall)

---

## Operational Procedures

### Daily Operations

```bash
# Check Vault status
vault status

# View audit logs
sudo journalctl -u vault -n 100

# List secrets
vault kv list kv/

# Backup Vault data
sudo tar czf /backup/vault-data-$(date +%Y%m%d).tar.gz /opt/vault/data/
```

### After Server Reboot

Vault will auto-start via systemd, but will be in a **sealed** state:

```bash
# Check if sealed
vault status

# If sealed, unseal with 3 of 5 keys
vault operator unseal  # key 1
vault operator unseal  # key 2
vault operator unseal  # key 3
```

**Note**: This is why auto-unseal is recommended for production.

### Backup Procedures

```bash
# Backup Vault data directory
sudo rsync -av /opt/vault/data/ /backup/vault-$(date +%Y%m%d)/

# Backup configuration
sudo cp /etc/vault.d/vault.hcl /backup/vault.hcl-$(date +%Y%m%d)

# Export secrets (for disaster recovery)
vault kv list -format=json kv/ | jq -r '.[]' | while read path; do
  vault kv get -format=json "kv/$path" > "backup-$path.json"
done
```

---

## Integration with Automation Agents

### Example: Ansible Integration

1. Store Ansible sudo passwords in Vault:
```bash
vault kv put kv/agents/ansible/hosts \
  brass_sudo="<password>" \
  iron_sudo="<password>" \
  gold_sudo="<password>"
```

2. Create lookup script for Ansible:
```bash
#!/bin/bash
# File: ~/.ansible/vault-lookup.sh
export VAULT_ADDR='http://192.168.1.236:8200'
export VAULT_TOKEN='hvs.CAESI...'  # Use dedicated token

HOST=$1
vault kv get -field="${HOST}_sudo" kv/agents/ansible/hosts
```

3. Use in Ansible:
```yaml
ansible_become_password: "{{ lookup('pipe', '~/.ansible/vault-lookup.sh ' + inventory_hostname) }}"
```

### Example: Python Script Integration

```python
import hvac
import os

# Initialize Vault client
client = hvac.Client(
    url='http://192.168.1.236:8200',
    token=os.environ.get('VAULT_TOKEN')
)

# Read secret
secret = client.secrets.kv.v2.read_secret_version(path='agents/scripts/api-keys')
api_key = secret['data']['data']['github_token']

# Use api_key in your script...
```

---

## Troubleshooting

### Vault Won't Start

```bash
# Check service status
sudo systemctl status vault

# View full logs
sudo journalctl -u vault -n 100 --no-pager

# Check configuration syntax
vault operator init -check

# Verify permissions
sudo ls -la /opt/vault/data/
sudo ls -la /etc/vault.d/
```

### Vault is Sealed After Reboot

This is **expected behavior**. Vault seals automatically on restart for security.

**Solution**: Unseal manually with 3 of 5 keys, or configure auto-unseal.

### Cannot Connect to Vault

```bash
# Verify Vault is listening
ss -tlnp | grep 8200

# Check firewall
sudo ufw status

# Verify environment variable
echo $VAULT_ADDR

# Test connection
curl http://127.0.0.1:8200/v1/sys/health
```

### Forgot Root Token or Lost Unseal Keys

**Unseal Keys Lost**: No recovery possible. Vault data is permanently inaccessible.
**Root Token Lost**: Can generate new root token using unseal keys (see [Vault docs](https://developer.hashicorp.com/vault/docs/commands/operator/generate-root)).

**Prevention**:
- Store unseal keys and root token in a password manager
- Create multiple admin tokens
- Implement proper backup procedures

---

## Monitoring and Alerting

### Health Check Endpoint

```bash
# Check Vault health
curl http://127.0.0.1:8200/v1/sys/health

# Returns:
# 200: Initialized, unsealed, active
# 429: Unsealed, standby
# 472: Data recovery mode (DR)
# 473: Performance standby
# 501: Not initialized
# 503: Sealed
```

### Prometheus Integration (Future)

Vault exposes metrics at `/v1/sys/metrics` in Prometheus format:

```bash
# Enable telemetry in vault.hcl
telemetry {
  prometheus_retention_time = "30s"
  disable_hostname = false
}
```

---

## Next Steps

1. ✅ **Install Vault** (run the script)
2. ✅ **Initialize and unseal** Vault
3. ✅ **Create initial policies** (admin, agent-readonly)
4. ⏭️ **Store first secrets** (Ansible sudo passwords, SSH keys)
5. ⏭️ **Create agent tokens** for automation
6. ⏭️ **Test secret retrieval** from local scripts
7. ⏭️ **Deploy Twingate** for remote Vault access
8. ⏭️ **Enable audit logging** to external system
9. ⏭️ **Implement backup procedures**
10. ⏭️ **Configure auto-unseal** (optional, for convenience)

---

## Useful Commands Reference

```bash
# Status and health
vault status
vault operator members

# Initialize (first time only)
vault operator init

# Seal/Unseal
vault operator seal
vault operator unseal

# Authentication
vault login <token>
vault token lookup

# Secrets
vault kv put kv/path key=value
vault kv get kv/path
vault kv delete kv/path
vault kv list kv/

# Policies
vault policy list
vault policy read <name>
vault policy write <name> policy.hcl

# Tokens
vault token create -policy=<policy>
vault token revoke <token>
vault token lookup

# Audit
vault audit enable file file_path=/var/log/vault/audit.log
vault audit list

# Service management
sudo systemctl start vault
sudo systemctl stop vault
sudo systemctl restart vault
sudo systemctl status vault
```

---

## Resources

- [Vault Documentation](https://developer.hashicorp.com/vault/docs)
- [Vault API Reference](https://developer.hashicorp.com/vault/api-docs)
- [Vault Best Practices](https://developer.hashicorp.com/vault/tutorials/operations/production-hardening)
- [Vault on Ubuntu Guide](https://developer.hashicorp.com/vault/tutorials/getting-started/getting-started-install)

---

**Document Version**: 1.0
**Last Updated**: 2025-10-28
**Owner**: Infrastructure Team
**Status**: Ready for installation
