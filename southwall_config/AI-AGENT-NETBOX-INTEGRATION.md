# AI Agent Integration Guide - NetBox API

**NetBox Instance**: http://192.168.1.131:8000
**API Endpoint**: http://192.168.1.131:8000/api/
**Version**: NetBox v4.1.11
**Purpose**: Enable AI agents to read and manage infrastructure as code

---

## Overview

This guide enables AI agents (Claude, ChatGPT, Gemini, local LLMs) to interact with your NetBox instance programmatically for infrastructure management, automation, and documentation.

### What AI Agents Can Do With NetBox

✅ **Read Operations** (Safe for any agent):
- Query device inventory
- List IP addresses and allocations
- Check rack layouts and power usage
- Retrieve cable connections
- Export infrastructure state

✅ **Write Operations** (Authorized agents only):
- Add new devices
- Update IP assignments
- Modify device configurations
- Create virtual machines
- Update documentation fields

✅ **Automation Tasks**:
- Generate Ansible inventory dynamically
- Create network diagrams
- Audit infrastructure changes
- Sync data between systems
- Generate compliance reports

---

## Authentication

### API Token

Your NetBox API token is stored in Vault. Retrieve it:

```bash
# From any machine with Vault access
export VAULT_ADDR='http://192.168.1.236:8200'
vault login

# Get the NetBox API token
vault kv get -field=superuser_api_token kv/netbox/config
```

**Store token securely**:
- In environment variables for scripts
- In password manager for manual use
- In Vault for automated systems
- **NEVER** commit to git or share publicly

### Authentication Methods

#### Method 1: Token Header (Recommended)
```bash
curl -H "Authorization: Token YOUR_TOKEN_HERE" \
     http://192.168.1.131:8000/api/
```

#### Method 2: Environment Variable
```bash
export NETBOX_TOKEN="YOUR_TOKEN_HERE"
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/
```

---

## API Basics

### Base URL Structure

```
http://192.168.1.131:8000/api/{app}/{endpoint}/
```

**Common Apps**:
- `dcim` - Datacenter Infrastructure Management (devices, racks, cables)
- `ipam` - IP Address Management (IPs, prefixes, VLANs)
- `virtualization` - Virtual machines and clusters
- `circuits` - Network circuits and providers
- `tenancy` - Multi-tenancy (tenants, tenant groups)

### Response Format

All responses are JSON:

```json
{
  "count": 3,
  "next": null,
  "previous": null,
  "results": [
    {
      "id": 1,
      "name": "brass",
      "url": "http://192.168.1.131:8000/api/dcim/devices/1/"
    }
  ]
}
```

### Pagination

NetBox returns 50 results per page by default:

```bash
# Get first page
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/dcim/devices/

# Get next page
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/dcim/devices/?offset=50

# Get all results (limit parameter)
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/dcim/devices/?limit=1000
```

---

## Common API Operations for AI Agents

### 1. List All Devices

**Use Case**: Agent needs to know what servers exist

```bash
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/dcim/devices/ | jq
```

**Response Fields**:
- `name` - Device hostname
- `device_type` - Hardware model
- `device_role` - Purpose (server, switch, etc.)
- `site` - Physical location
- `status` - active, planned, staged, etc.
- `primary_ip` - Management IP address

### 2. Get Specific Device Details

**Use Case**: Agent needs complete info about one server

```bash
# By device ID
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/dcim/devices/1/ | jq

# By name (search)
curl -H "Authorization: Token $NETBOX_TOKEN" \
     "http://192.168.1.131:8000/api/dcim/devices/?name=brass" | jq
```

### 3. List All IP Addresses

**Use Case**: Agent needs to know IP allocations

```bash
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/ipam/ip-addresses/ | jq
```

**Useful filters**:
```bash
# IPs in specific subnet
curl -H "Authorization: Token $NETBOX_TOKEN" \
     "http://192.168.1.131:8000/api/ipam/ip-addresses/?parent=192.168.1.0/24" | jq

# Available IPs
curl -H "Authorization: Token $NETBOX_TOKEN" \
     "http://192.168.1.131:8000/api/ipam/ip-addresses/?status=active" | jq

# IPs assigned to specific device
curl -H "Authorization: Token $NETBOX_TOKEN" \
     "http://192.168.1.131:8000/api/ipam/ip-addresses/?device=brass" | jq
```

### 4. Create a New Device

**Use Case**: Agent adds new server to inventory

```bash
curl -X POST \
     -H "Authorization: Token $NETBOX_TOKEN" \
     -H "Content-Type: application/json" \
     http://192.168.1.131:8000/api/dcim/devices/ \
     -d '{
       "name": "stinger",
       "device_type": 1,
       "device_role": 1,
       "site": 1,
       "status": "active"
     }' | jq
```

### 5. Assign IP Address to Device

**Use Case**: Agent configures network

```bash
curl -X POST \
     -H "Authorization: Token $NETBOX_TOKEN" \
     -H "Content-Type: application/json" \
     http://192.168.1.131:8000/api/ipam/ip-addresses/ \
     -d '{
       "address": "192.168.1.131/24",
       "status": "active",
       "assigned_object_type": "dcim.interface",
       "assigned_object_id": 1,
       "description": "Primary interface"
     }' | jq
```

### 6. Update Device Custom Fields

**Use Case**: Agent adds metadata/documentation

```bash
curl -X PATCH \
     -H "Authorization: Token $NETBOX_TOKEN" \
     -H "Content-Type: application/json" \
     http://192.168.1.131:8000/api/dcim/devices/1/ \
     -d '{
       "comments": "Updated by AI agent on 2025-10-29",
       "custom_fields": {
         "last_audit": "2025-10-29",
         "managed_by": "ansible"
       }
     }' | jq
```

### 7. Search Across All Objects

**Use Case**: Agent needs to find something by name/tag

```bash
# Global search
curl -H "Authorization: Token $NETBOX_TOKEN" \
     "http://192.168.1.131:8000/api/extras/search/?q=brass" | jq

# Search within specific app
curl -H "Authorization: Token $NETBOX_TOKEN" \
     "http://192.168.1.131:8000/api/dcim/devices/?q=ubuntu" | jq
```

---

## Python Examples for AI Agents

### Setup

```python
import requests
import os
import json

# Configuration
NETBOX_URL = "http://192.168.1.131:8000"
NETBOX_TOKEN = os.environ.get('NETBOX_TOKEN')  # From Vault

# Create session with authentication
session = requests.Session()
session.headers.update({
    'Authorization': f'Token {NETBOX_TOKEN}',
    'Content-Type': 'application/json',
    'Accept': 'application/json'
})
```

### Example 1: List All Devices

```python
def get_all_devices():
    """Get all devices from NetBox"""
    url = f"{NETBOX_URL}/api/dcim/devices/"
    response = session.get(url, params={'limit': 1000})
    response.raise_for_status()
    return response.json()['results']

# Usage
devices = get_all_devices()
for device in devices:
    print(f"{device['name']}: {device['primary_ip4']['address'] if device['primary_ip4'] else 'No IP'}")
```

### Example 2: Get Device by Name

```python
def get_device(name):
    """Get specific device by hostname"""
    url = f"{NETBOX_URL}/api/dcim/devices/"
    response = session.get(url, params={'name': name})
    response.raise_for_status()
    results = response.json()['results']
    return results[0] if results else None

# Usage
device = get_device('brass')
if device:
    print(f"Found: {device['name']} at {device['site']['name']}")
```

### Example 3: Create Device

```python
def create_device(name, device_type_id, role_id, site_id):
    """Create a new device in NetBox"""
    url = f"{NETBOX_URL}/api/dcim/devices/"
    data = {
        'name': name,
        'device_type': device_type_id,
        'device_role': role_id,
        'site': site_id,
        'status': 'active'
    }
    response = session.post(url, json=data)
    response.raise_for_status()
    return response.json()

# Usage
new_device = create_device(
    name='test-server',
    device_type_id=1,
    role_id=1,
    site_id=1
)
print(f"Created device: {new_device['name']} (ID: {new_device['id']})")
```

### Example 4: Update Device

```python
def update_device(device_id, updates):
    """Update device fields"""
    url = f"{NETBOX_URL}/api/dcim/devices/{device_id}/"
    response = session.patch(url, json=updates)
    response.raise_for_status()
    return response.json()

# Usage
updated = update_device(1, {
    'comments': 'Updated by AI agent',
    'status': 'active'
})
print(f"Updated: {updated['name']}")
```

### Example 5: List Available IPs in Subnet

```python
def get_available_ips(prefix):
    """Get available IPs in a prefix/subnet"""
    url = f"{NETBOX_URL}/api/ipam/prefixes/"
    response = session.get(url, params={'prefix': prefix})
    response.raise_for_status()

    results = response.json()['results']
    if not results:
        return []

    prefix_id = results[0]['id']

    # Get available IPs
    url = f"{NETBOX_URL}/api/ipam/prefixes/{prefix_id}/available-ips/"
    response = session.get(url)
    response.raise_for_status()
    return response.json()

# Usage
available = get_available_ips('192.168.1.0/24')
print(f"Available IPs: {len(available)}")
```

### Example 6: Generate Ansible Inventory

```python
def generate_ansible_inventory():
    """Generate Ansible inventory from NetBox devices"""
    devices = get_all_devices()

    inventory = {
        'all': {
            'hosts': {},
            'children': {
                'ubuntu_servers': {'hosts': {}},
                'macos_servers': {'hosts': {}}
            }
        }
    }

    for device in devices:
        if not device['primary_ip4']:
            continue

        host_vars = {
            'ansible_host': device['primary_ip4']['address'].split('/')[0],
            'ansible_user': 'sixo',  # Or from custom field
            'device_role': device['device_role']['name'],
            'site': device['site']['name']
        }

        hostname = device['name']
        inventory['all']['hosts'][hostname] = host_vars

        # Group by platform
        platform = device.get('platform', {}).get('name', 'unknown')
        if 'ubuntu' in platform.lower():
            inventory['all']['children']['ubuntu_servers']['hosts'][hostname] = {}
        elif 'macos' in platform.lower():
            inventory['all']['children']['macos_servers']['hosts'][hostname] = {}

    return inventory

# Usage
inventory = generate_ansible_inventory()
print(json.dumps(inventory, indent=2))
```

---

## AI Agent Prompt Templates

### Template 1: Infrastructure Query

```
You are an infrastructure management AI agent with access to NetBox API.

NetBox URL: http://192.168.1.131:8000/api/
Authentication: Use the NETBOX_TOKEN environment variable

Task: List all active devices and their IP addresses

Please use the NetBox API to:
1. Get all devices with status=active
2. For each device, retrieve its primary IP
3. Format the output as a markdown table

Use this curl command pattern:
curl -H "Authorization: Token $NETBOX_TOKEN" http://192.168.1.131:8000/api/dcim/devices/
```

### Template 2: Device Creation

```
You are an infrastructure automation AI agent.

NetBox URL: http://192.168.1.131:8000/api/
Authentication: Token-based (provided in environment)

Task: Add new server to inventory

Server details:
- Hostname: newserver01
- IP: 192.168.1.200
- Role: Application Server
- Site: Room 132

Please:
1. Create the device in NetBox
2. Assign the IP address
3. Set status to 'active'
4. Add a comment with today's date

Verify the creation by querying the device afterward.
```

### Template 3: Documentation Update

```
You are a documentation AI agent.

NetBox URL: http://192.168.1.131:8000/api/

Task: Update device documentation

For device 'brass':
1. Get current device details
2. Update the 'comments' field with:
   - Current date
   - Hardware specs summary
   - Services running
3. Verify the update

Use PATCH method for updates, not PUT.
```

---

## Best Practices for AI Agents

### 1. **Read-Only by Default**

Start with GET requests to understand the current state before making changes:

```python
# Good: Check before modifying
device = get_device('brass')
if device['status'] != 'active':
    update_device(device['id'], {'status': 'active'})

# Bad: Modify without checking
update_device(1, {'status': 'active'})
```

### 2. **Use Filters to Reduce Data**

Don't retrieve everything when you need something specific:

```python
# Good: Filter on the server side
devices = session.get(f"{NETBOX_URL}/api/dcim/devices/",
                      params={'site': 'room-132', 'status': 'active'}).json()

# Bad: Filter on the client side
all_devices = session.get(f"{NETBOX_URL}/api/dcim/devices/",
                          params={'limit': 10000}).json()
filtered = [d for d in all_devices['results'] if d['site']['name'] == 'room-132']
```

### 3. **Handle Pagination**

For large datasets, handle pagination properly:

```python
def get_all_paginated(endpoint):
    """Get all results handling pagination"""
    url = f"{NETBOX_URL}/api/{endpoint}/"
    results = []

    while url:
        response = session.get(url)
        response.raise_for_status()
        data = response.json()
        results.extend(data['results'])
        url = data['next']  # Next page URL or None

    return results
```

### 4. **Error Handling**

Always handle API errors gracefully:

```python
def safe_api_call(method, url, **kwargs):
    """Make API call with error handling"""
    try:
        response = method(url, **kwargs)
        response.raise_for_status()
        return response.json()
    except requests.exceptions.HTTPError as e:
        print(f"HTTP Error: {e.response.status_code}")
        print(f"Response: {e.response.text}")
        return None
    except requests.exceptions.RequestException as e:
        print(f"Request failed: {e}")
        return None
```

### 5. **Idempotent Operations**

Make operations idempotent (safe to run multiple times):

```python
def ensure_device_exists(name, **kwargs):
    """Create device only if it doesn't exist"""
    # Check if exists
    existing = get_device(name)
    if existing:
        print(f"Device {name} already exists (ID: {existing['id']})")
        return existing

    # Create if missing
    return create_device(name, **kwargs)
```

### 6. **Audit Trail**

Add comments to track AI agent actions:

```python
from datetime import datetime

def ai_update_device(device_id, updates):
    """Update device with AI agent audit trail"""
    # Get current comments
    device = session.get(f"{NETBOX_URL}/api/dcim/devices/{device_id}/").json()
    current_comments = device.get('comments', '')

    # Add audit entry
    audit_entry = f"\n\n[{datetime.now().isoformat()}] Updated by AI agent"
    updates['comments'] = current_comments + audit_entry

    return update_device(device_id, updates)
```

---

## Integration with Other Tools

### Vault Integration

Store and retrieve credentials securely:

```python
import hvac

# Connect to Vault
vault_client = hvac.Client(url='http://192.168.1.236:8200')
vault_client.token = os.environ['VAULT_TOKEN']

# Get NetBox token from Vault
secret = vault_client.secrets.kv.v2.read_secret_version(
    path='netbox/config',
    mount_point='kv'
)
netbox_token = secret['data']['data']['superuser_api_token']

# Use token with NetBox
session.headers.update({'Authorization': f'Token {netbox_token}'})
```

### Ansible Integration

Use NetBox as dynamic inventory source:

```python
def export_ansible_inventory(output_file='/tmp/netbox_inventory.yml'):
    """Export NetBox data as Ansible inventory"""
    inventory = generate_ansible_inventory()

    with open(output_file, 'w') as f:
        yaml.dump(inventory, f, default_flow_style=False)

    print(f"Inventory exported to: {output_file}")
    return output_file
```

### Claude Code Integration

AI agents can use NetBox in automation scripts:

```python
#!/usr/bin/env python3
"""
AI Agent Script: Sync NetBox with actual infrastructure
Run via: claude code execute sync_netbox.py
"""

import netbox_client

def main():
    # Get devices from NetBox
    netbox_devices = netbox_client.get_all_devices()

    # Discover actual devices (via Ansible facts, etc.)
    actual_devices = discover_infrastructure()

    # Sync differences
    for device in actual_devices:
        if device['name'] not in [d['name'] for d in netbox_devices]:
            print(f"Adding new device: {device['name']}")
            netbox_client.create_device(**device)

    print("Sync complete")

if __name__ == '__main__':
    main()
```

---

## API Reference Quick Links

**NetBox API Documentation**:
- Full API Docs: http://192.168.1.131:8000/api/docs/
- Schema: http://192.168.1.131:8000/api/schema/
- Swagger UI: http://192.168.1.131:8000/api/docs/

**Common Endpoints**:

| Endpoint | Purpose | Example |
|----------|---------|---------|
| `/api/dcim/devices/` | Devices | Physical/virtual servers |
| `/api/dcim/device-types/` | Device models | Hardware templates |
| `/api/ipam/ip-addresses/` | IPs | IP address assignments |
| `/api/ipam/prefixes/` | Subnets | IP ranges/subnets |
| `/api/dcim/sites/` | Sites | Physical locations |
| `/api/dcim/racks/` | Racks | Equipment racks |
| `/api/dcim/interfaces/` | Interfaces | Network interfaces |
| `/api/dcim/cables/` | Cables | Physical connections |
| `/api/virtualization/virtual-machines/` | VMs | Virtual machines |
| `/api/tenancy/tenants/` | Tenants | Multi-tenancy |

---

## Troubleshooting

### 401 Unauthorized

```bash
# Check token is valid
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/users/tokens/ | jq
```

### 403 Forbidden

Token exists but lacks permissions. Check user permissions in NetBox UI.

### 404 Not Found

Object doesn't exist. Use search to find correct ID:

```bash
curl -H "Authorization: Token $NETBOX_TOKEN" \
     "http://192.168.1.131:8000/api/dcim/devices/?name=brass" | jq
```

### Connection Refused

NetBox container not running:

```bash
# On Stinger
docker-compose ps
docker-compose logs netbox
```

---

## Security Considerations

### ✅ DO

- Store tokens in Vault or environment variables
- Use HTTPS in production (Twingate will provide this)
- Rotate tokens periodically
- Use read-only tokens for query-only agents
- Log all AI agent actions in comments fields
- Implement rate limiting for automated agents

### ❌ DON'T

- Commit tokens to git
- Share tokens between agents (create separate tokens)
- Use admin tokens for routine operations
- Skip error handling
- Make bulk changes without testing first
- Delete data without backups

---

## Next Steps

1. **Test API Access**
   ```bash
   # Set your token
   export NETBOX_TOKEN="your-token-from-vault"

   # Test connection
   curl -H "Authorization: Token $NETBOX_TOKEN" \
        http://192.168.1.131:8000/api/ | jq
   ```

2. **Add Initial Data**
   - Create Site: "Room 132"
   - Add Device Types: brass, iron, gold, stinger
   - Add Devices with IPs
   - Set up custom fields for automation

3. **Create First AI Agent Script**
   - Use Python examples above
   - Start with read-only operations
   - Test thoroughly before write operations

4. **Integrate with Ansible**
   - Use NetBox as dynamic inventory
   - Sync Ansible facts back to NetBox
   - Automate device documentation

5. **Deploy Twingate** (Next phase)
   - Secure remote API access
   - Per-user authentication
   - Audit all API calls

---

**Created**: 2025-10-29
**NetBox Version**: 4.1.11
**Server**: Stinger (192.168.1.131)
**For**: Twingate Southwall - AI Agent Integration
