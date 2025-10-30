# Ansible + NetBox Dynamic Inventory

**Status**: ✅ Operational
**NetBox Instance**: http://192.168.1.131:8000 (Stinger)
**Date**: 2025-10-29

---

## Overview

This guide documents the integration between Ansible and NetBox for dynamic inventory management. Instead of maintaining static inventory files, Ansible queries NetBox in real-time to get the latest device information.

### Benefits

- **Single Source of Truth**: NetBox is the authoritative source for infrastructure data
- **Always Current**: Inventory updates automatically when devices are added/removed in NetBox
- **Rich Metadata**: Access NetBox custom fields, roles, sites, and tags in Ansible
- **Zero Maintenance**: No need to manually update `hosts.yml` when infrastructure changes
- **AI-Friendly**: AI agents can manage infrastructure by updating NetBox, Ansible picks up changes automatically

---

## Architecture

```
┌─────────────────┐
│   NetBox API    │  ← Source of truth for infrastructure
│  (Stinger:8000) │
└────────┬────────┘
         │
         │ REST API (Token Auth)
         │
┌────────▼────────────────────────────────────────┐
│  netbox_dynamic_inventory.py                    │
│  - Queries NetBox API                           │
│  - Generates Ansible inventory JSON             │
│  - Groups by site, role, platform, status       │
└────────┬────────────────────────────────────────┘
         │
         │ JSON inventory
         │
┌────────▼────────┐
│     Ansible     │  ← Uses dynamic inventory
│   playbooks     │
└─────────────────┘
```

---

## Files

### Core Components

| File | Purpose | Location |
|------|---------|----------|
| `netbox_dynamic_inventory.py` | Dynamic inventory script | `ansible/inventory/` |
| `setup-netbox-env.sh` | Environment setup helper | `scripts/` |
| `config.yaml` | NetBox client config | `southwall_control/netbox/` |

### Dynamic Inventory Script Features

**Capabilities**:
- Queries NetBox devices API with pagination support
- Generates Ansible inventory with proper group structure
- Retrieves token from Vault if not in environment
- Supports `--list` and `--host` options (Ansible standard)

**Grouping Strategy**:
- `site_<name>` - Group by NetBox site (e.g., `site_southwall`)
- `role_<name>` - Group by device role (e.g., `role_server`)
- `platform_<name>` - Group by platform (e.g., `platform_ubuntu`, `platform_macos`)
- `status_<value>` - Group by status (e.g., `status_active`, `status_offline`)

**Host Variables (hostvars)**:
- `ansible_host` - Primary IP address from NetBox
- `ansible_user` - Determined from platform (sixo for Ubuntu, mdcb for macOS)
- `ansible_ssh_private_key_file` - SSH key path
- `netbox_device_id` - NetBox device ID
- `netbox_device_role` - Device role name
- `netbox_site` - Site name
- `netbox_platform` - Platform name
- `netbox_custom_*` - All custom fields from NetBox

---

## Setup

### Prerequisites

1. **NetBox Operational**
   - NetBox running on Stinger (192.168.1.131:8000)
   - Devices configured with primary IP addresses
   - Sites, roles, and platforms configured

2. **Vault Accessible**
   - Vault running on iron (192.168.1.236:8200)
   - NetBox API token stored at `kv/netbox/config` (field: `SUPERUSER_API_TOKEN`)

3. **Python Dependencies**
   ```bash
   pip install requests
   ```

### Step 1: Retrieve NetBox Token from Vault

Option A: Use the helper script (recommended):

```bash
# From southwall_config directory
source scripts/setup-netbox-env.sh
```

This will:
- Connect to Vault
- Retrieve NetBox API token
- Export `NETBOX_URL` and `NETBOX_TOKEN` environment variables

Option B: Manual setup:

```bash
# Set Vault address
export VAULT_ADDR='http://192.168.1.236:8200'

# Login to Vault
vault login

# Retrieve token
export NETBOX_TOKEN=$(vault kv get -field=SUPERUSER_API_TOKEN kv/netbox/config)
export NETBOX_URL='http://192.168.1.131:8000'
```

### Step 2: Verify Dynamic Inventory Works

```bash
# Test the script directly
./ansible/inventory/netbox_dynamic_inventory.py --list

# Should output JSON like:
# {
#   "_meta": {
#     "hostvars": {
#       "brass": {
#         "ansible_host": "192.168.1.30",
#         "ansible_user": "sixo",
#         ...
#       }
#     }
#   },
#   "site_southwall": {
#     "hosts": ["brass", "iron", "gold", "stinger"]
#   },
#   ...
# }
```

### Step 3: Test with Ansible

```bash
# List all hosts from NetBox
ansible-inventory -i ansible/inventory/netbox_dynamic_inventory.py --list

# Show inventory graph
ansible-inventory -i ansible/inventory/netbox_dynamic_inventory.py --graph

# Ping all hosts
ansible -i ansible/inventory/netbox_dynamic_inventory.py all -m ping

# Target specific groups
ansible -i ansible/inventory/netbox_dynamic_inventory.py site_southwall -m ping
ansible -i ansible/inventory/netbox_dynamic_inventory.py platform_ubuntu -m ping
```

---

## Usage

### Using with Ad-Hoc Commands

```bash
# Ping all devices
ansible -i ansible/inventory/netbox_dynamic_inventory.py all -m ping

# Check disk space on Ubuntu servers
ansible -i ansible/inventory/netbox_dynamic_inventory.py platform_ubuntu -m shell -a "df -h"

# Gather facts from all active devices
ansible -i ansible/inventory/netbox_dynamic_inventory.py status_active -m setup
```

### Using with Playbooks

```bash
# Run playbook with NetBox inventory
ansible-playbook -i ansible/inventory/netbox_dynamic_inventory.py playbooks/system-info.yml

# Target specific site
ansible-playbook -i ansible/inventory/netbox_dynamic_inventory.py playbooks/update-packages.yml --limit site_southwall

# Target specific role
ansible-playbook -i ansible/inventory/netbox_dynamic_inventory.py playbooks/docker-setup.yml --limit role_server
```

### Configure as Default Inventory

To make NetBox the default inventory source, update `ansible.cfg`:

```ini
[defaults]
# Old static inventory
# inventory = ansible/inventory/hosts.yml

# New dynamic inventory from NetBox
inventory = ansible/inventory/netbox_dynamic_inventory.py
```

After this change, you can omit the `-i` flag:

```bash
ansible all -m ping
ansible-playbook playbooks/system-info.yml
```

---

## Populating NetBox

Before the dynamic inventory works, you need devices in NetBox. Here's how to populate it:

### Option 1: Manual Entry via Web UI

1. Access NetBox: http://192.168.1.131:8000
2. Login with superuser credentials
3. Add infrastructure:
   - **Organization → Sites** - Create "southwall" site
   - **Organization → Tenants** - Create "homelab" tenant
   - **Devices → Platforms** - Create platforms (Ubuntu 24.04, macOS)
   - **Devices → Device Types** - Create device types
   - **Devices → Device Roles** - Create roles (server, workstation, control)
   - **Devices → Devices** - Add each device with primary IP

### Option 2: API-Based Import (Python)

Use the existing `southwall_control/netbox/scripts/netbox_client.py`:

```python
from southwall_control.netbox.scripts.netbox_client import SouthwallNetBoxClient

# Initialize client
client = SouthwallNetBoxClient(
    url='http://192.168.1.131:8000',
    token=os.environ.get('NETBOX_TOKEN')
)

# Test connection
client.test_connection()

# Create device
client.create_device(
    name='brass',
    device_type='mini-pc',
    site='southwall',
    role='server'
)
```

### Option 3: Bulk Import from Ansible Facts

Create a playbook that gathers facts from current inventory and pushes to NetBox:

```yaml
# playbooks/sync-to-netbox.yml
---
- name: Sync Ansible facts to NetBox
  hosts: all
  gather_facts: yes
  tasks:
    - name: Send device info to NetBox
      uri:
        url: "{{ netbox_url }}/api/dcim/devices/"
        method: POST
        headers:
          Authorization: "Token {{ netbox_token }}"
          Content-Type: "application/json"
        body_format: json
        body:
          name: "{{ inventory_hostname }}"
          device_type: 1  # Update with actual device type ID
          site: 1         # Update with actual site ID
          device_role: 1  # Update with actual role ID
          status: "active"
          primary_ip4: "{{ ansible_default_ipv4.address }}"
        status_code: [200, 201]
```

### Example: Minimal NetBox Setup for Southwall

Required objects to create:

1. **Site**: southwall
2. **Tenant**: homelab
3. **Platforms**:
   - Ubuntu 24.04
   - macOS Sequoia
4. **Device Roles**:
   - server
   - workstation
   - control
5. **Device Types** (create manufacturer first):
   - NUC11
   - Mac Mini
   - MacBook Pro
6. **Devices**:
   - brass (192.168.1.30, Ubuntu, server role)
   - iron (192.168.1.236, Ubuntu, server role)
   - gold (192.168.1.178, Ubuntu, server role)
   - stinger (192.168.1.131, Ubuntu, server role)
   - kopis (192.168.1.182, macOS, control role)
   - gladius (192.168.1.136, macOS, control role)
   - mace (192.168.1.226, macOS, control role)

---

## Troubleshooting

### Issue: No devices returned

**Symptoms**:
```json
{
  "_meta": {
    "hostvars": {}
  }
}
```

**Diagnosis**:
```bash
# Check if devices exist in NetBox
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/dcim/devices/

# Check if devices have primary IPs
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/dcim/devices/ | jq '.results[] | {name, primary_ip}'
```

**Solution**: Devices without primary IPs are skipped. Assign primary IPv4 in NetBox UI.

### Issue: Authentication failed

**Symptoms**:
```
Error: NETBOX_TOKEN not found in environment or Vault
```

**Solution**:
```bash
# Re-run setup script
source scripts/setup-netbox-env.sh

# Or manually export
export NETBOX_TOKEN=$(vault kv get -field=SUPERUSER_API_TOKEN kv/netbox/config)
```

### Issue: Cannot connect to NetBox

**Symptoms**:
```
Error fetching dcim/devices/: Connection refused
```

**Diagnosis**:
```bash
# Test NetBox connectivity
curl http://192.168.1.131:8000/api/

# Check if NetBox is running on Stinger
ssh sixo@192.168.1.131 "docker-compose -f ~/southwall_config/docker-compose.yml ps"
```

**Solution**: Ensure NetBox is running on Stinger.

### Issue: Wrong ansible_user assigned

**Symptoms**: SSH fails because script assumes wrong user (sixo vs mdcb)

**Solution**: The script determines user from platform name:
- Platform contains "macos" or "darwin" → `ansible_user: mdcb`
- Otherwise → `ansible_user: sixo`

Update platform names in NetBox to match this convention, or modify the script logic.

---

## Integration with AI Agents

### Workflow

1. **AI agent queries NetBox** via REST API to understand current infrastructure
2. **AI agent makes changes** to NetBox (add/remove devices, update IPs, etc.)
3. **Ansible automatically sees changes** via dynamic inventory
4. **AI agent runs Ansible playbooks** using updated inventory

### Example: AI Agent Adds New Device

```python
# AI agent code
import requests

netbox_url = "http://192.168.1.131:8000"
netbox_token = os.environ.get('NETBOX_TOKEN')

# Create new device in NetBox
response = requests.post(
    f"{netbox_url}/api/dcim/devices/",
    headers={'Authorization': f'Token {netbox_token}'},
    json={
        'name': 'copper',
        'device_type': 2,
        'site': 1,
        'device_role': 1,
        'status': 'active',
        'primary_ip4': {'address': '192.168.1.50/24'}
    }
)

# Immediately available in Ansible
# ansible -i ansible/inventory/netbox_dynamic_inventory.py all --list-hosts
# copper will appear in the list!
```

### Example: AI Agent Prompt Template

```
You are managing infrastructure for the Southwall homelab.

Current infrastructure is documented in NetBox at http://192.168.1.131:8000/api/

To view current devices:
curl -H "Authorization: Token $NETBOX_TOKEN" http://192.168.1.131:8000/api/dcim/devices/

To run Ansible against these devices:
ansible-playbook -i ansible/inventory/netbox_dynamic_inventory.py playbooks/task.yml

The inventory is generated dynamically from NetBox. Any changes you make to NetBox
will immediately be reflected in Ansible inventory.

Available groups:
- site_southwall - All devices in southwall site
- platform_ubuntu - All Ubuntu servers
- platform_macos - All macOS workstations
- role_server - All servers
- status_active - All active devices

Task: [AI agent task here]
```

---

## Best Practices

### 1. Use NetBox as Source of Truth

- **Always update NetBox first**, then run Ansible
- Don't maintain parallel inventory in `hosts.yml` - leads to drift
- Use NetBox custom fields for Ansible-specific metadata

### 2. Leverage Groups

```yaml
# Target by site
- hosts: site_southwall

# Target by platform
- hosts: platform_ubuntu

# Target by role
- hosts: role_server

# Combine with limits
# ansible-playbook playbook.yml --limit "site_southwall:&role_server"
```

### 3. Custom Fields for Ansible Variables

Add custom fields in NetBox for Ansible-specific data:
- `ansible_port` - Custom SSH port
- `ansible_python_interpreter` - Python path
- `backup_enabled` - Whether to include in backups
- `monitoring_enabled` - Whether to monitor

These appear as `netbox_custom_*` in hostvars.

### 4. Vault Integration

Store sensitive data in Vault, reference in playbooks:

```yaml
- name: Configure service
  vars:
    api_key: "{{ lookup('community.hashi_vault.hashi_vault', 'secret=kv/services/myapp:api_key') }}"
```

### 5. Regular Sync

Create a playbook that runs periodically to sync Ansible facts back to NetBox:

```yaml
# playbooks/sync-facts-to-netbox.yml
- hosts: all
  gather_facts: yes
  tasks:
    - name: Update device facts in NetBox
      uri:
        url: "{{ netbox_url }}/api/dcim/devices/{{ netbox_device_id }}/"
        method: PATCH
        headers:
          Authorization: "Token {{ netbox_token }}"
        body:
          custom_fields:
            last_ansible_run: "{{ ansible_date_time.iso8601 }}"
            ansible_distribution: "{{ ansible_distribution }}"
            ansible_distribution_version: "{{ ansible_distribution_version }}"
```

---

## Advanced Configuration

### Filtering Devices

Modify the script to filter devices by tags, status, or custom fields:

```python
# In netbox_dynamic_inventory.py, modify _get_all_pages call:
devices = self._get_all_pages('dcim/devices/', params={
    'status': 'active',           # Only active devices
    'tag': 'ansible-managed',     # Only devices with tag
    'has_primary_ip': 'true'      # Only devices with IPs
})
```

### Custom Group Logic

Add custom grouping logic in `generate_inventory()`:

```python
# Group by custom field
if device.get('custom_fields', {}).get('environment'):
    env = device['custom_fields']['environment']
    env_group = f"env_{env}"
    if env_group not in self.inventory:
        self.inventory[env_group] = {'hosts': []}
    self.inventory[env_group]['hosts'].append(hostname)
```

### Caching for Performance

For large inventories, add caching:

```python
import json
from pathlib import Path

cache_file = Path('/tmp/netbox_inventory_cache.json')
cache_ttl = 300  # 5 minutes

if cache_file.exists():
    cache_age = time.time() - cache_file.stat().st_mtime
    if cache_age < cache_ttl:
        with open(cache_file, 'r') as f:
            return json.load(f)

# Fetch from NetBox...
with open(cache_file, 'w') as f:
    json.dump(inventory, f)
```

---

## Migration from Static to Dynamic

### Step 1: Populate NetBox

Import all devices from current `hosts.yml` into NetBox (see "Populating NetBox" section).

### Step 2: Test in Parallel

```bash
# Run playbook with static inventory
ansible-playbook -i ansible/inventory/hosts.yml playbooks/test.yml

# Run same playbook with dynamic inventory
ansible-playbook -i ansible/inventory/netbox_dynamic_inventory.py playbooks/test.yml

# Compare outputs
```

### Step 3: Update ansible.cfg

```ini
[defaults]
# Switch to dynamic inventory
inventory = ansible/inventory/netbox_dynamic_inventory.py
```

### Step 4: Archive Static Inventory

```bash
# Keep as backup
mv ansible/inventory/hosts.yml ansible/inventory/hosts.yml.deprecated
```

---

## Files Reference

### netbox_dynamic_inventory.py

**Location**: `ansible/inventory/netbox_dynamic_inventory.py`
**Executable**: Yes
**Dependencies**: `requests` Python module

**Environment Variables**:
- `NETBOX_URL` - NetBox instance URL (default: http://192.168.1.131:8000)
- `NETBOX_TOKEN` - NetBox API token (required)
- `VAULT_ADDR` - Vault address for token retrieval (optional)
- `VAULT_TOKEN` - Vault token (optional, if retrieving NetBox token from Vault)

**Usage**:
```bash
./netbox_dynamic_inventory.py --list          # Full inventory
./netbox_dynamic_inventory.py --host brass    # Host vars
```

### setup-netbox-env.sh

**Location**: `scripts/setup-netbox-env.sh`
**Executable**: Yes
**Usage**: `source scripts/setup-netbox-env.sh`

Sets up environment variables by retrieving NetBox token from Vault.

---

## Next Steps

1. **Populate NetBox with Southwall devices** (7 servers: brass, iron, gold, stinger, kopis, gladius, mace)
2. **Test dynamic inventory** with simple ping
3. **Update ansible.cfg** to use dynamic inventory by default
4. **Create sync playbook** to push Ansible facts back to NetBox
5. **Integrate with AI agents** using NetBox as infrastructure source of truth

---

**Created**: 2025-10-29
**For**: Twingate Southwall - Infrastructure as Code
**Status**: ✅ Ready to use (after NetBox populated with devices)

