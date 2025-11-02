# Vault + Ansible Integration Guide

**Date**: 2025-11-01
**Purpose**: Store all SSH and sudo credentials in HashiCorp Vault for secure, automated operations

---

## Overview

This guide explains how to store Ansible credentials in Vault and use them for automated SSH access and playbook execution without manual password entry.

### Why Use Vault for Ansible Credentials?

1. **Centralized Secrets**: All passwords, keys, and credentials in one place
2. **No Plain Text**: SSH keys and sudo passwords encrypted at rest
3. **Audit Trail**: All secret access logged by Vault
4. **Automation**: Run playbooks without manual password prompts
5. **Rotation**: Easy credential rotation without updating files
6. **Access Control**: Fine-grained policies for who can access what

---

## Current State

### What's Already in Vault

- ✅ NetBox secrets (7 passwords, tokens, keys)
- ✅ Vault policies (netbox-readonly, admin)
- ❌ **Ansible/SSH credentials - NOT YET STORED**

### What Needs to be Stored

| Secret Type | Current Location | Target Vault Path |
|-------------|------------------|-------------------|
| SSH Private Key | `~/.ssh/id_rsa` | `kv/ansible/ssh_key` |
| brass sudo password | Encrypted ansible vault | `kv/ansible/hosts/brass` |
| iron sudo password | Encrypted ansible vault | `kv/ansible/hosts/iron` |
| gold sudo password | Encrypted ansible vault | `kv/ansible/hosts/gold` |
| stinger sudo password | Encrypted ansible vault | `kv/ansible/hosts/stinger` |
| mace sudo password | Encrypted ansible vault | `kv/ansible/hosts/mace` |
| kopis sudo password | Encrypted ansible vault | `kv/ansible/hosts/kopis` |
| gladius sudo password | Encrypted ansible vault | `kv/ansible/hosts/gladius` |

---

## Setup Instructions

### Step 1: Store Credentials in Vault

Run the setup script to store all credentials:

```bash
./scripts/setup-vault-ansible-secrets.sh
```

**What This Does**:
1. Connects to Vault at http://192.168.1.236:8200
2. Prompts for Vault authentication (if not already logged in)
3. Reads your SSH private key from `~/.ssh/id_rsa`
4. Stores SSH keys in `kv/ansible/ssh_key`
5. Prompts for sudo password for each server
6. Stores credentials in `kv/ansible/hosts/<hostname>`

**Example Interaction**:
```bash
$ ./scripts/setup-vault-ansible-secrets.sh
============================================================
Ansible Credentials Setup for Vault
============================================================

Vault address: http://192.168.1.236:8200

✓ Connected to Vault

Storing SSH credentials...
Reading SSH private key from /Users/mdcb/.ssh/id_rsa
✓ SSH keys stored in kv/ansible/ssh_key

Setting up sudo passwords for Ubuntu servers...

Enter sudo password for brass (sixo@192.168.1.30):
[password hidden]
✓ Stored credentials for brass

Enter sudo password for iron (sixo@192.168.1.236):
[password hidden]
✓ Stored credentials for iron

...
```

### Step 2: Verify Credentials Stored

```bash
# Check what's stored
export VAULT_ADDR='http://192.168.1.236:8200'
vault kv list kv/ansible/hosts/

# View a specific host (passwords will be visible!)
vault kv get kv/ansible/hosts/brass

# Get just the password field
vault kv get -field=ansible_become_password kv/ansible/hosts/brass
```

---

## Usage

### Method 1: Vault-Powered SSH (vault-ssh.sh)

SSH to any server using credentials from Vault:

```bash
# Interactive SSH session
./scripts/vault-ssh.sh brass

# Run a single command
./scripts/vault-ssh.sh brass 'ls -la /var/log'

# Run sudo command (password automatically provided)
./scripts/vault-ssh.sh brass 'sudo systemctl status sshd'

# Install RustDesk on brass
./scripts/vault-ssh.sh brass 'wget https://github.com/rustdesk/rustdesk/releases/download/1.2.3/rustdesk-1.2.3-x86_64.deb -O /tmp/rustdesk.deb'
./scripts/vault-ssh.sh brass 'sudo apt-get update && sudo apt-get install -y libxcb-randr0 libxdo3'
./scripts/vault-ssh.sh brass 'sudo dpkg -i /tmp/rustdesk.deb'
./scripts/vault-ssh.sh brass 'sudo systemctl enable --now rustdesk'
```

**How It Works**:
1. Reads hostname from command line
2. Retrieves IP, username, and sudo password from Vault
3. Executes SSH command
4. If command starts with `sudo`, automatically passes password via stdin

### Method 2: Vault-Powered Ansible (vault-ansible-run.sh)

Run any Ansible playbook with Vault credentials:

```bash
# Install RustDesk on all Ubuntu servers
./scripts/vault-ansible-run.sh ansible/playbooks/install-rustdesk.yml --limit brass,iron,gold

# Gather service inventory
./scripts/vault-ansible-run.sh ansible/playbooks/gather-service-inventory.yml

# Run on specific host
./scripts/vault-ansible-run.sh ansible/playbooks/system-info.yml --limit brass

# Dry-run mode
./scripts/vault-ansible-run.sh ansible/playbooks/install-rustdesk.yml --check
```

**How It Works**:
1. Connects to Vault
2. Retrieves all host credentials
3. Generates temporary Ansible inventory with credentials
4. Runs playbook with generated inventory
5. Cleans up temporary inventory on exit

**Benefits**:
- No `--ask-become-pass` needed
- No Ansible vault password needed
- Fully automated execution
- Works with all existing playbooks

---

## RustDesk Installation via Vault

Now that Vault integration is ready, here's how to install RustDesk:

### Quick Installation (Automated)

```bash
# Install on brass, iron, and gold
./scripts/vault-ansible-run.sh ansible/playbooks/install-rustdesk.yml --limit brass,iron,gold
```

This will:
1. Retrieve credentials from Vault
2. Install RustDesk on all three servers
3. Enable and start the service
4. Report installation status

### Manual Installation (Per Server)

If you prefer manual control:

```bash
# brass
./scripts/vault-ssh.sh brass 'wget https://github.com/rustdesk/rustdesk/releases/download/1.2.3/rustdesk-1.2.3-x86_64.deb -O /tmp/rustdesk.deb'
./scripts/vault-ssh.sh brass 'sudo apt-get update && sudo apt-get install -y libxcb-randr0 libxdo3 libxfixes3 libxcb-shape0 libxcb-xfixes0'
./scripts/vault-ssh.sh brass 'sudo dpkg -i /tmp/rustdesk.deb'
./scripts/vault-ssh.sh brass 'sudo systemctl enable --now rustdesk'
./scripts/vault-ssh.sh brass 'rustdesk --version'

# Repeat for iron and gold
```

---

## Credential Management

### Updating a Sudo Password

```bash
vault kv put kv/ansible/hosts/brass \
    hostname="brass" \
    ip_address="192.168.1.30" \
    ansible_user="sixo" \
    ansible_become_password="NEW_PASSWORD" \
    ansible_ssh_private_key_file="~/.ssh/id_rsa"
```

### Rotating SSH Keys

```bash
# Generate new key
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_new

# Copy to all servers
for IP in 192.168.1.30 192.168.1.236 192.168.1.178 192.168.1.131; do
    ssh-copy-id -i ~/.ssh/id_rsa_new sixo@$IP
done

# Update Vault
NEW_KEY=$(cat ~/.ssh/id_rsa_new)
vault kv patch kv/ansible/ssh_key private_key="$NEW_KEY" key_path="~/.ssh/id_rsa_new"

# Test and remove old key when confident
```

### Viewing Stored Credentials

```bash
# List all hosts
vault kv list kv/ansible/hosts/

# View full credentials for a host
vault kv get kv/ansible/hosts/brass

# Get specific field
vault kv get -field=ansible_become_password kv/ansible/hosts/iron
vault kv get -field=ip_address kv/ansible/hosts/gold
```

### Deleting Credentials

```bash
# Delete a specific host
vault kv delete kv/ansible/hosts/brass

# Delete SSH keys
vault kv delete kv/ansible/ssh_key
```

---

## Vault Policies for Ansible

### Create Ansible-Specific Policy

```bash
# Create policy file
cat > /tmp/ansible-policy.hcl <<EOF
# Read SSH keys and host credentials
path "kv/data/ansible/*" {
  capabilities = ["read", "list"]
}

# Allow listing hosts
path "kv/metadata/ansible/*" {
  capabilities = ["list"]
}
EOF

# Apply policy
vault policy write ansible /tmp/ansible-policy.hcl

# Create token for automation
vault token create -policy=ansible -ttl=720h
```

### Using Token for CI/CD

```bash
# Set token in environment
export VAULT_TOKEN="hvs.CAES..."
export VAULT_ADDR="http://192.168.1.236:8200"

# Now scripts will use this token
./scripts/vault-ansible-run.sh ansible/playbooks/install-rustdesk.yml
```

---

## Troubleshooting

### Cannot Connect to Vault

**Symptom**: `Error: Cannot connect to Vault at http://192.168.1.236:8200`

**Solution**:
```bash
# Check if Vault is running on iron
ssh sixo@192.168.1.236 "systemctl status vault"

# Check network connectivity
nc -zv 192.168.1.236 8200

# Set Vault address explicitly
export VAULT_ADDR='http://192.168.1.236:8200'
```

### Not Authenticated

**Symptom**: `Error: permission denied`

**Solution**:
```bash
vault login
# Enter your Vault token when prompted
```

### Credentials Not Found

**Symptom**: `Error: Host brass not found in Vault`

**Solution**:
```bash
# Run setup script first
./scripts/setup-vault-ansible-secrets.sh

# Or manually add
vault kv put kv/ansible/hosts/brass \
    hostname="brass" \
    ip_address="192.168.1.30" \
    ansible_user="sixo" \
    ansible_become_password="YOUR_PASSWORD" \
    ansible_ssh_private_key_file="~/.ssh/id_rsa"
```

### SSH Key Permissions

**Symptom**: SSH complains about key permissions

**Solution**:
```bash
chmod 600 ~/.ssh/id_rsa
chmod 644 ~/.ssh/id_rsa.pub
```

---

## Security Best Practices

1. **Limit Token TTL**: Use short-lived tokens (720h = 30 days)
2. **Audit Logs**: Review Vault audit logs regularly
3. **Rotate Credentials**: Change sudo passwords every 90 days
4. **Access Policies**: Create specific policies per use case
5. **Network Security**: Keep Vault localhost-only until Twingate deployed
6. **MFA for Humans**: Require MFA for interactive Vault access
7. **Token Revocation**: Revoke tokens when no longer needed

---

## Integration with Existing Workflows

### Replace Ansible Vault with HashiCorp Vault

**Before** (using Ansible Vault):
```bash
ansible-playbook -i inventory/hosts.yml playbook.yml --ask-vault-pass
```

**After** (using HashiCorp Vault):
```bash
./scripts/vault-ansible-run.sh playbook.yml
```

### Migrate from Ansible Vault

1. Decrypt existing Ansible vault files manually
2. Store decrypted values in HashiCorp Vault
3. Update playbooks to use HashiCorp Vault (optional)
4. Delete encrypted Ansible vault files (after verification)

---

## Next Steps

1. ✅ **Run setup script**: `./scripts/setup-vault-ansible-secrets.sh`
2. ✅ **Verify credentials**: `vault kv list kv/ansible/hosts/`
3. ✅ **Test SSH access**: `./scripts/vault-ssh.sh brass`
4. ✅ **Install RustDesk**: `./scripts/vault-ansible-run.sh ansible/playbooks/install-rustdesk.yml --limit brass,iron,gold`
5. ⏭️ **Test RustDesk**: Connect from client
6. ⏭️ **Decommission NoMachine**: After RustDesk proven reliable
7. ⏭️ **Block port 4000**: Update firewall rules

---

**Created**: 2025-11-01
**Status**: Ready for implementation
**Owner**: Infrastructure Team
