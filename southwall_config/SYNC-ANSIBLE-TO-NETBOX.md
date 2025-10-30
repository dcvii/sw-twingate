# Sync Ansible Inventory to NetBox

This guide explains how to populate NetBox with devices from your Ansible inventory.

## Quick Start

```bash
# 1. Setup environment (retrieve NetBox token from Vault)
source scripts/setup-netbox-env.sh

# 2. Run the sync script
./scripts/sync-ansible-to-netbox.py
```

## What the Script Does

The sync script will:

1. **Create base infrastructure** in NetBox:
   - Site: "Southwall"
   - Tenant: "Homelab"
   - Manufacturers: Generic, Apple
   - Device Types: Ubuntu Server, Mac Mini, MacBook Pro
   - Device Roles: Server, Workstation, Control Node
   - Platforms: Ubuntu 24.04, macOS

2. **Import 7 devices** from `ansible/inventory/hosts.yml`:
   - **Ubuntu Servers** (4):
     - brass (192.168.1.30)
     - iron (192.168.1.236)
     - gold (192.168.1.178)
     - stinger (192.168.1.131)
   - **macOS Workstations** (3):
     - kopis (192.168.1.182)
     - gladius (192.168.1.136)
     - mace (192.168.1.226)

3. **Assign primary IP addresses** to each device

## Expected Output

```
============================================================
Syncing Ansible Inventory to NetBox
============================================================

Loading Ansible inventory: ansible/inventory/hosts.yml

📦 Setting up base NetBox objects...

  + Creating site: Southwall
  + Creating tenant: Homelab
  + Creating manufacturer: Generic
  + Creating manufacturer: Apple
  + Creating device type: Ubuntu Server
  + Creating device type: Mac Mini
  + Creating device type: MacBook Pro
  + Creating device role: Server
  + Creating device role: Workstation
  + Creating device role: Control Node
  + Creating platform: Ubuntu 24.04
  + Creating platform: macOS

🖥️  Syncing devices...

Processing Ubuntu server: brass
  + Creating device: brass
    + Creating IP: 192.168.1.30/24
    → Setting primary IP

Processing Ubuntu server: iron
  + Creating device: iron
    + Creating IP: 192.168.1.236/24
    → Setting primary IP

Processing Ubuntu server: gold
  + Creating device: gold
    + Creating IP: 192.168.1.178/24
    → Setting primary IP

Processing Ubuntu server: stinger
  + Creating device: stinger
    + Creating IP: 192.168.1.131/24
    → Setting primary IP

Processing macOS server: kopis
  + Creating device: kopis
    + Creating IP: 192.168.1.182/24
    → Setting primary IP

Processing macOS server: gladius
  + Creating device: gladius
    + Creating IP: 192.168.1.136/24
    → Setting primary IP

Processing macOS server: mace
  + Creating device: mace
    + Creating IP: 192.168.1.226/24
    → Setting primary IP

============================================================
✅ Sync complete!
============================================================

Next steps:
  1. View devices in NetBox: http://192.168.1.131:8000/dcim/devices/
  2. Test dynamic inventory: ./ansible/inventory/netbox_dynamic_inventory.py --list
  3. Test with Ansible: ansible -i ansible/inventory/netbox_dynamic_inventory.py all -m ping
```

## Verify in NetBox UI

After running the sync:

1. Open NetBox: http://192.168.1.131:8000
2. Login with superuser credentials
3. Navigate to **Devices → Devices**
4. You should see all 7 devices listed

## Test Dynamic Inventory

Once devices are in NetBox:

```bash
# List all hosts from NetBox
./ansible/inventory/netbox_dynamic_inventory.py --list

# You should see output like:
{
  "_meta": {
    "hostvars": {
      "brass": {
        "ansible_host": "192.168.1.30",
        "ansible_user": "sixo",
        "netbox_device_role": "Server",
        "netbox_platform": "Ubuntu 24.04",
        ...
      },
      ...
    }
  },
  "site_southwall": {
    "hosts": ["brass", "iron", "gold", "stinger", "kopis", "gladius", "mace"]
  },
  "platform_ubuntu-2404": {
    "hosts": ["brass", "iron", "gold", "stinger"]
  },
  "platform_macos": {
    "hosts": ["kopis", "gladius", "mace"]
  },
  ...
}
```

## Test with Ansible

```bash
# Ping all hosts
ansible -i ansible/inventory/netbox_dynamic_inventory.py all -m ping

# Target Ubuntu servers only
ansible -i ansible/inventory/netbox_dynamic_inventory.py platform_ubuntu-2404 -m ping

# Target by site
ansible -i ansible/inventory/netbox_dynamic_inventory.py site_southwall -m ping
```

## Troubleshooting

### Error: NETBOX_TOKEN not set

**Solution**: Run `source scripts/setup-netbox-env.sh` first

### Error: Cannot connect to NetBox

**Check**:
```bash
curl http://192.168.1.131:8000/api/
```

If this fails, ensure NetBox is running on Stinger:
```bash
ssh sixo@192.168.1.131 "docker-compose -f ~/southwall_config/docker-compose.yml ps"
```

### Error: Authentication failed

**Check token**:
```bash
echo $NETBOX_TOKEN
curl -H "Authorization: Token $NETBOX_TOKEN" http://192.168.1.131:8000/api/
```

### Script runs but no devices appear

Check NetBox logs:
```bash
ssh sixo@192.168.1.131 "docker-compose -f ~/southwall_config/docker-compose.yml logs netbox | tail -50"
```

## Re-running the Script

The script is **idempotent** - it safely checks for existing objects before creating:
- If objects exist: Uses existing (prints "✓ Found existing...")
- If objects don't exist: Creates new (prints "+ Creating...")

You can run it multiple times without creating duplicates.

## Manual Verification

After sync, verify in NetBox web UI:

1. **Organization → Sites** - Should show "Southwall"
2. **Organization → Tenants** - Should show "Homelab"
3. **Devices → Manufacturers** - Should show "Generic" and "Apple"
4. **Devices → Device Types** - Should show Ubuntu Server, Mac Mini, MacBook Pro
5. **Devices → Device Roles** - Should show Server, Workstation, Control Node
6. **Devices → Platforms** - Should show Ubuntu 24.04, macOS
7. **Devices → Devices** - Should show all 7 devices with primary IPs
8. **IPAM → IP Addresses** - Should show 7 IP addresses assigned to devices

---

**Created**: 2025-10-29
**For**: Twingate Southwall - NetBox Population
**Status**: Ready to run
