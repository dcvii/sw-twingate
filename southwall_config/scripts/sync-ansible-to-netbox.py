#!/usr/bin/env -S uv run --quiet --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#     "requests",
#     "pyyaml",
# ]
# ///
"""
Sync Ansible Inventory to NetBox

This script reads the Ansible hosts.yml inventory and creates/updates
devices in NetBox with their IP addresses and metadata.

Usage:
    ./scripts/sync-ansible-to-netbox.py

Prerequisites:
    - NETBOX_URL environment variable (or default http://192.168.1.131:8000)
    - NETBOX_TOKEN environment variable (retrieve with setup-netbox-env.sh)
"""

import os
import sys
import yaml
import requests
from typing import Dict, List, Any

# Configuration
NETBOX_URL = os.environ.get('NETBOX_URL', 'http://192.168.1.131:8000')
NETBOX_TOKEN = os.environ.get('NETBOX_TOKEN')

if not NETBOX_TOKEN:
    print("Error: NETBOX_TOKEN not set")
    print("Run: source scripts/setup-netbox-env.sh")
    sys.exit(1)

# Setup session
session = requests.Session()
session.headers.update({
    'Authorization': f'Token {NETBOX_TOKEN}',
    'Content-Type': 'application/json',
    'Accept': 'application/json'
})


class NetBoxSync:
    """Sync Ansible inventory to NetBox"""

    def __init__(self):
        self.api_url = f"{NETBOX_URL}/api"
        self.session = session

    def _get(self, endpoint: str, params: dict = None) -> Dict:
        """GET request to NetBox API"""
        url = f"{self.api_url}/{endpoint}"
        try:
            response = self.session.get(url, params=params)
            response.raise_for_status()
            return response.json()
        except requests.exceptions.RequestException as e:
            print(f"Error GET {endpoint}: {e}")
            return {}

    def _post(self, endpoint: str, data: dict) -> Dict:
        """POST request to NetBox API"""
        url = f"{self.api_url}/{endpoint}"
        try:
            response = self.session.post(url, json=data)
            response.raise_for_status()
            return response.json()
        except requests.exceptions.RequestException as e:
            print(f"Error POST {endpoint}: {e}")
            if hasattr(e.response, 'text'):
                print(f"Response: {e.response.text}")
            return {}

    def _patch(self, endpoint: str, data: dict) -> Dict:
        """PATCH request to NetBox API"""
        url = f"{self.api_url}/{endpoint}"
        try:
            response = self.session.patch(url, json=data)
            response.raise_for_status()
            return response.json()
        except requests.exceptions.RequestException as e:
            print(f"Error PATCH {endpoint}: {e}")
            return {}

    def get_or_create_site(self, name: str, slug: str) -> int:
        """Get or create a site, return ID"""
        result = self._get('dcim/sites/', {'slug': slug})
        if result.get('results'):
            site_id = result['results'][0]['id']
            print(f"  ✓ Found existing site: {name} (ID: {site_id})")
            return site_id

        print(f"  + Creating site: {name}")
        result = self._post('dcim/sites/', {
            'name': name,
            'slug': slug,
            'status': 'active'
        })
        return result.get('id')

    def get_or_create_tenant(self, name: str, slug: str) -> int:
        """Get or create a tenant, return ID"""
        result = self._get('tenancy/tenants/', {'slug': slug})
        if result.get('results'):
            tenant_id = result['results'][0]['id']
            print(f"  ✓ Found existing tenant: {name} (ID: {tenant_id})")
            return tenant_id

        print(f"  + Creating tenant: {name}")
        result = self._post('tenancy/tenants/', {
            'name': name,
            'slug': slug
        })
        return result.get('id')

    def get_or_create_manufacturer(self, name: str, slug: str) -> int:
        """Get or create a manufacturer, return ID"""
        result = self._get('dcim/manufacturers/', {'slug': slug})
        if result.get('results'):
            mfr_id = result['results'][0]['id']
            print(f"  ✓ Found existing manufacturer: {name} (ID: {mfr_id})")
            return mfr_id

        print(f"  + Creating manufacturer: {name}")
        result = self._post('dcim/manufacturers/', {
            'name': name,
            'slug': slug
        })
        return result.get('id')

    def get_or_create_device_type(self, manufacturer_id: int, model: str, slug: str) -> int:
        """Get or create a device type, return ID"""
        result = self._get('dcim/device-types/', {'slug': slug})
        if result.get('results'):
            dt_id = result['results'][0]['id']
            print(f"  ✓ Found existing device type: {model} (ID: {dt_id})")
            return dt_id

        print(f"  + Creating device type: {model}")
        result = self._post('dcim/device-types/', {
            'manufacturer': manufacturer_id,
            'model': model,
            'slug': slug
        })
        return result.get('id')

    def get_or_create_device_role(self, name: str, slug: str, color: str = '2196f3') -> int:
        """Get or create a device role, return ID"""
        result = self._get('dcim/device-roles/', {'slug': slug})
        if result.get('results'):
            role_id = result['results'][0]['id']
            print(f"  ✓ Found existing device role: {name} (ID: {role_id})")
            return role_id

        print(f"  + Creating device role: {name}")
        result = self._post('dcim/device-roles/', {
            'name': name,
            'slug': slug,
            'color': color
        })
        return result.get('id')

    def get_or_create_platform(self, name: str, slug: str) -> int:
        """Get or create a platform, return ID"""
        result = self._get('dcim/platforms/', {'slug': slug})
        if result.get('results'):
            platform_id = result['results'][0]['id']
            print(f"  ✓ Found existing platform: {name} (ID: {platform_id})")
            return platform_id

        print(f"  + Creating platform: {name}")
        result = self._post('dcim/platforms/', {
            'name': name,
            'slug': slug
        })
        return result.get('id')

    def get_or_create_device(self, name: str, device_type_id: int, role_id: int,
                            site_id: int, tenant_id: int = None, platform_id: int = None) -> int:
        """Get or create a device, return ID"""
        result = self._get('dcim/devices/', {'name': name})
        if result.get('results'):
            device_id = result['results'][0]['id']
            print(f"  ✓ Found existing device: {name} (ID: {device_id})")
            return device_id

        print(f"  + Creating device: {name}")
        data = {
            'name': name,
            'device_type': device_type_id,
            'role': role_id,
            'site': site_id,
            'status': 'active'
        }
        if tenant_id:
            data['tenant'] = tenant_id
        if platform_id:
            data['platform'] = platform_id

        result = self._post('dcim/devices/', data)
        return result.get('id')

    def get_or_create_ip_address(self, address: str, device_id: int, device_name: str) -> int:
        """Get or create an IP address, return ID"""
        result = self._get('ipam/ip-addresses/', {'address': address})
        if result.get('results'):
            ip_id = result['results'][0]['id']
            print(f"    ✓ Found existing IP: {address} (ID: {ip_id})")
            return ip_id

        print(f"    + Creating IP: {address}")
        result = self._post('ipam/ip-addresses/', {
            'address': address,
            'status': 'active',
            'assigned_object_type': 'dcim.device',
            'assigned_object_id': device_id,
            'dns_name': device_name
        })
        return result.get('id')

    def set_primary_ip(self, device_id: int, ip_id: int):
        """Set primary IPv4 for device"""
        print(f"    → Setting primary IP")
        self._patch(f'dcim/devices/{device_id}/', {
            'primary_ip4': ip_id
        })


def load_ansible_inventory(path: str) -> Dict:
    """Load Ansible inventory YAML"""
    with open(path, 'r') as f:
        return yaml.safe_load(f)


def main():
    print("=" * 60)
    print("Syncing Ansible Inventory to NetBox")
    print("=" * 60)
    print()

    # Load Ansible inventory
    inventory_path = 'ansible/inventory/hosts.yml'
    print(f"Loading Ansible inventory: {inventory_path}")
    inventory = load_ansible_inventory(inventory_path)

    sync = NetBoxSync()

    # Setup base objects
    print("\n📦 Setting up base NetBox objects...")
    print()

    site_id = sync.get_or_create_site('Southwall', 'southwall')
    tenant_id = sync.get_or_create_tenant('Homelab', 'homelab')

    # Manufacturers
    generic_mfr_id = sync.get_or_create_manufacturer('Generic', 'generic')
    apple_mfr_id = sync.get_or_create_manufacturer('Apple', 'apple')

    # Device types
    ubuntu_server_type_id = sync.get_or_create_device_type(
        generic_mfr_id, 'Ubuntu Server', 'ubuntu-server'
    )
    mac_mini_type_id = sync.get_or_create_device_type(
        apple_mfr_id, 'Mac Mini', 'mac-mini'
    )
    macbook_type_id = sync.get_or_create_device_type(
        apple_mfr_id, 'MacBook Pro', 'macbook-pro'
    )

    # Device roles
    server_role_id = sync.get_or_create_device_role('Server', 'server', '4caf50')
    workstation_role_id = sync.get_or_create_device_role('Workstation', 'workstation', 'ff9800')
    control_role_id = sync.get_or_create_device_role('Control Node', 'control', '9c27b0')

    # Platforms
    ubuntu_platform_id = sync.get_or_create_platform('Ubuntu 24.04', 'ubuntu-2404')
    macos_platform_id = sync.get_or_create_platform('macOS', 'macos')

    # Process devices
    print("\n🖥️  Syncing devices...")
    print()

    # Ubuntu servers
    ubuntu_hosts = inventory['all']['children']['ubuntu_servers']['hosts']
    for hostname, host_vars in ubuntu_hosts.items():
        print(f"Processing Ubuntu server: {hostname}")

        device_id = sync.get_or_create_device(
            name=hostname,
            device_type_id=ubuntu_server_type_id,
            role_id=server_role_id,
            site_id=site_id,
            tenant_id=tenant_id,
            platform_id=ubuntu_platform_id
        )

        # Add IP address
        ip_address = host_vars['ansible_host']
        ip_id = sync.get_or_create_ip_address(
            address=f"{ip_address}/24",
            device_id=device_id,
            device_name=hostname
        )

        # Set as primary IP
        sync.set_primary_ip(device_id, ip_id)
        print()

    # macOS servers
    macos_hosts = inventory['all']['children']['macos_servers']['hosts']
    for hostname, host_vars in macos_hosts.items():
        print(f"Processing macOS server: {hostname}")

        # Determine device type (you can refine this based on actual hardware)
        device_type_id = mac_mini_type_id  # Default to Mac Mini

        device_id = sync.get_or_create_device(
            name=hostname,
            device_type_id=device_type_id,
            role_id=workstation_role_id,
            site_id=site_id,
            tenant_id=tenant_id,
            platform_id=macos_platform_id
        )

        # Add IP address
        ip_address = host_vars['ansible_host']
        ip_id = sync.get_or_create_ip_address(
            address=f"{ip_address}/24",
            device_id=device_id,
            device_name=hostname
        )

        # Set as primary IP
        sync.set_primary_ip(device_id, ip_id)
        print()

    print("=" * 60)
    print("✅ Sync complete!")
    print("=" * 60)
    print()
    print("Next steps:")
    print("  1. View devices in NetBox: http://192.168.1.131:8000/dcim/devices/")
    print("  2. Test dynamic inventory: ./ansible/inventory/netbox_dynamic_inventory.py --list")
    print("  3. Test with Ansible: ansible -i ansible/inventory/netbox_dynamic_inventory.py all -m ping")
    print()


if __name__ == '__main__':
    main()
