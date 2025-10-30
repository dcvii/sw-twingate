# Service Inventory Management for NetBox

**Status**: ✅ Ready to use
**Date**: 2025-10-29

---

## Overview

This guide explains how to discover services running on your infrastructure and populate NetBox with that information for comprehensive documentation.

### What Gets Inventoried

1. **Listening Ports** - All TCP ports accepting connections
2. **Running Services** - systemd services (Linux) and processes
3. **Docker Containers** - Container names, images, ports, status
4. **Installed Packages** - Key software (databases, web servers, etc.)
5. **Database Information** - PostgreSQL databases and versions
6. **Resource Utilization** - CPU, memory, disk usage

---

## Quick Start

```bash
# 1. Gather service information from all servers
ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml

# 2. Setup NetBox environment
source scripts/setup-netbox-env.sh

# 3. Sync services to NetBox
./scripts/sync-services-to-netbox.py

# 4. View in NetBox
open http://192.168.1.131:8000/ipam/services/
```

---

## Step-by-Step Workflow

### Step 1: Gather Service Information

Run the Ansible playbook to collect service data from all servers:

```bash
ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml
```

**What This Does**:
- Connects to all servers via SSH
- Collects listening ports (TCP)
- Lists running systemd services (Linux)
- Lists Docker containers (if Docker installed)
- Identifies key installed packages
- Checks for PostgreSQL databases
- Saves snapshots to `inventory/service-snapshots/`

**Expected Output**:
```
PLAY [Gather service inventory from all servers] *************************

TASK [Get listening TCP ports (Linux)] ***********************************
ok: [brass]
ok: [iron]
ok: [gold]
ok: [stinger]

TASK [Get systemd services (Linux)] **************************************
ok: [brass]
...

TASK [Save service inventory to file] ************************************
changed: [brass -> localhost]
changed: [iron -> localhost]
...

PLAY RECAP ***************************************************************
brass      : ok=10   changed=1
iron       : ok=10   changed=1
gold       : ok=10   changed=1
stinger    : ok=10   changed=1
kopis      : ok=8    changed=1
gladius    : ok=8    changed=1
mace       : ok=8    changed=1
```

### Step 2: Review Collected Data

Check the generated snapshots:

```bash
ls -la inventory/service-snapshots/

# View a snapshot
cat inventory/service-snapshots/brass-services.yml
```

**Example Snapshot**:
```yaml
hostname: brass
ip_address: 192.168.1.30
os: Ubuntu 24.04
architecture: x86_64

listening_ports:
  - 22
  - 3389
  - 445
  - 139

systemd_services:
  - ssh.service loaded active
  - docker.service loaded active
  - xrdp.service loaded active

docker_containers:
  - "container1|nginx:latest|80:80|Up 2 days"
  - "container2|redis:7|6379:6379|Up 1 week"

installed_packages:
  - postgresql 17
  - redis-server 7.0
  - docker-ce 24.0

postgres_version: "PostgreSQL 17.0"
postgres_databases:
  - myapp
  - testdb

collected_at: "2025-10-29T12:00:00Z"
```

### Step 3: Sync Services to NetBox

```bash
# Setup environment (retrieve NetBox token)
source scripts/setup-netbox-env.sh

# Run sync script
./scripts/sync-services-to-netbox.py
```

**What This Does**:
- Reads all service snapshots from `inventory/service-snapshots/`
- Identifies services from listening ports
- Creates NetBox Service objects for each discovered service
- Maps common ports to service names (SSH, HTTP, PostgreSQL, etc.)
- Updates device custom fields with additional metadata

**Expected Output**:
```
============================================================
Syncing Service Inventory to NetBox
============================================================

Found 7 service snapshots

Processing: brass-services.yml
  Device: brass (ID: 1)
  Found 4 listening ports
    + Created service: SSH on port 22/tcp
    + Created service: RDP on port 3389/tcp
    + Created service: SMB on port 445/tcp
    + Created service: Service-139 on port 139/tcp
  ✅ Created 4 services

Processing: iron-services.yml
  Device: iron (ID: 2)
  Found 2 listening ports
    + Created service: SSH on port 22/tcp
    + Created service: Vault on port 8200/tcp
  ✅ Created 2 services

Processing: stinger-services.yml
  Device: stinger (ID: 4)
  Found 3 listening ports
    + Created service: SSH on port 22/tcp
    + Created service: PostgreSQL on port 5432/tcp
    + Created service: NetBox on port 8000/tcp
  ✅ Created 3 services

...

============================================================
✅ Service sync complete!
============================================================
```

### Step 4: Verify in NetBox

**View All Services**:
1. Open NetBox: http://192.168.1.131:8000
2. Navigate to **IPAM → Services**
3. See all discovered services across all devices

**View Services by Device**:
1. Navigate to **Devices → Devices**
2. Click on a device (e.g., "brass")
3. Scroll to **Services** section
4. See all services running on that device

---

## Service Identification

The script automatically identifies common services from port numbers:

| Port | Service | Description |
|------|---------|-------------|
| 22 | SSH | Secure Shell |
| 80 | HTTP | Web Server |
| 443 | HTTPS | Secure Web Server |
| 3389 | RDP | Remote Desktop |
| 445 | SMB | Samba File Sharing |
| 5432 | PostgreSQL | PostgreSQL Database |
| 6379 | Redis | Redis Cache |
| 8000 | NetBox | NetBox IPAM/DCIM |
| 8200 | Vault | HashiCorp Vault |
| 3306 | MySQL | MySQL Database |
| 27017 | MongoDB | MongoDB Database |
| 9090 | Prometheus | Prometheus Monitoring |
| 3000 | Grafana | Grafana Dashboard |

Unknown ports are labeled as `Service-<port>`.

---

## Custom Fields for Additional Metadata

To store additional metadata (Docker containers, PostgreSQL databases, etc.), create custom fields in NetBox:

### Create Custom Fields in NetBox UI

1. Navigate to **Customization → Custom Fields**
2. Click **+ Add**
3. Create the following fields:

**docker_containers** (Integer)
- Object Type: dcim > device
- Label: Docker Containers
- Description: Number of running Docker containers

**postgres_version** (Text)
- Object Type: dcim > device
- Label: PostgreSQL Version
- Description: Installed PostgreSQL version

**postgres_databases** (Text)
- Object Type: dcim > device
- Label: PostgreSQL Databases
- Description: Comma-separated list of databases

**installed_services** (Text)
- Object Type: dcim > device
- Label: Installed Services
- Description: Key installed software packages

Once created, re-run the sync script to populate these fields.

---

## Regular Updates

To keep service inventory current, schedule regular updates:

### Manual Update

```bash
# Run whenever you need fresh data
ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml
./scripts/sync-services-to-netbox.py
```

### Automated Schedule (Optional)

Add to cron on your control node (mace):

```bash
# Edit crontab
crontab -e

# Add weekly service inventory update (Sundays at 2 AM)
0 2 * * 0 cd /path/to/southwall_config && ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml && ./scripts/sync-services-to-netbox.py
```

---

## Example: Current Southwall Services

Based on your infrastructure, here's what we expect to find:

### brass (192.168.1.30)
- SSH (22)
- RDP (3389) - Remote desktop access
- SMB (445) - File sharing

### iron (192.168.1.236)
- SSH (22)
- Vault (8200) - HashiCorp Vault secrets management

### gold (192.168.1.178)
- SSH (22)
- PostgreSQL (5432) - Native PostgreSQL 17

### stinger (192.168.1.131)
- SSH (22)
- NetBox (8000) - NetBox IPAM/DCIM
- PostgreSQL (internal) - NetBox database
- Redis (internal) - NetBox cache

---

## Troubleshooting

### Issue: No snapshots generated

**Symptoms**: `inventory/service-snapshots/` directory empty

**Solution**:
```bash
# Check Ansible can reach servers
ansible -i ansible/inventory/hosts.yml all -m ping

# Run playbook with verbose output
ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml -vv
```

### Issue: Permission denied gathering services

**Symptoms**: Tasks fail with "Permission denied"

**Solution**: Some tasks require sudo/become privileges:
```bash
# Run with ask-become-pass
ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml -K

# Or ensure ansible_become_password is set in vault
```

### Issue: Services not appearing in NetBox

**Symptoms**: Script runs but services don't show in UI

**Solution**:
```bash
# Check if services were created
curl -H "Authorization: Token $NETBOX_TOKEN" \
     http://192.168.1.131:8000/api/ipam/services/ | python3 -m json.tool

# Check NetBox logs
ssh sixo@192.168.1.131 "docker-compose -f ~/southwall_config/docker-compose.yml logs netbox | tail -100"
```

### Issue: Some ports not detected

**Symptoms**: Known services missing from inventory

**Possible causes**:
- Service listening on localhost only (127.0.0.1)
- Service not running at time of scan
- Firewall blocking port visibility

**Solution**:
```bash
# Manually check on server
ssh sixo@brass "ss -tlnp"
ssh sixo@brass "docker ps"
```

---

## Advanced Usage

### Filter by Device

Gather services from specific devices only:

```bash
# Only Ubuntu servers
ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml --limit ubuntu_servers

# Single device
ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml --limit brass
```

### Add Custom Service Mappings

Edit `scripts/sync-services-to-netbox.py` to add custom port mappings:

```python
KNOWN_SERVICES = {
    '22': {'name': 'SSH', 'protocol': 'tcp', 'description': 'Secure Shell'},
    '8080': {'name': 'My App', 'protocol': 'tcp', 'description': 'Custom application'},
    # Add your custom ports here
}
```

### Export Service Data

Generate reports from collected data:

```bash
# Summary of all services
for file in inventory/service-snapshots/*.yml; do
    echo "=== $(basename $file) ==="
    yq '.listening_ports[]' $file
done

# Docker inventory across all hosts
grep -h "docker_containers:" inventory/service-snapshots/*.yml
```

---

## Integration with Dynamic Inventory

Service information flows into Ansible dynamic inventory:

```bash
# Get device from NetBox with services
./ansible/inventory/netbox_dynamic_inventory.py --host brass | jq '.netbox_services'
```

You can use this in playbooks:

```yaml
- name: Configure firewall based on NetBox services
  hosts: all
  tasks:
    - name: Get services from NetBox
      uri:
        url: "{{ netbox_url }}/api/ipam/services/?device_id={{ netbox_device_id }}"
        headers:
          Authorization: "Token {{ netbox_token }}"
      register: services

    - name: Allow service ports in firewall
      ufw:
        rule: allow
        port: "{{ item.port }}"
        proto: "{{ item.protocol }}"
      loop: "{{ services.json.results }}"
```

---

## Benefits

### Documentation
- **Automatic discovery** of running services
- **Single source of truth** in NetBox
- **Change tracking** over time

### Security
- **Port visibility** - know what's exposed
- **Service inventory** - identify unauthorized services
- **Compliance** - document all exposed services

### Automation
- **Dynamic firewall rules** based on NetBox services
- **Monitoring configuration** from service inventory
- **Backup planning** based on discovered databases

### Operations
- **Onboarding** - understand server purposes quickly
- **Troubleshooting** - know what should be running
- **Capacity planning** - resource utilization tracking

---

## Next Steps

1. **Run initial service discovery**:
   ```bash
   ansible-playbook -i ansible/inventory/hosts.yml playbooks/gather-service-inventory.yml
   ./scripts/sync-services-to-netbox.py
   ```

2. **Create custom fields in NetBox** for additional metadata

3. **Schedule regular updates** (weekly or monthly)

4. **Integrate with monitoring** - use service inventory for Prometheus/Grafana

5. **Security audit** - review exposed services and close unnecessary ports

---

**Created**: 2025-10-29
**For**: Twingate Southwall - Service Inventory Management
**Status**: ✅ Ready to use
