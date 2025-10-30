#!/usr/bin/env -S uv run --quiet --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#     "requests",
#     "pyyaml",
# ]
# ///
"""
Sync Service Inventory to NetBox

This script reads service inventory snapshots from Ansible and creates
NetBox services for each device with port assignments.

Usage:
    ./scripts/sync-services-to-netbox.py

Prerequisites:
    - NETBOX_URL environment variable
    - NETBOX_TOKEN environment variable (write-enabled)
    - Service snapshots in inventory/service-snapshots/
"""

import os
import sys
import yaml
import requests
from pathlib import Path
from typing import Dict, List, Any

# Configuration
NETBOX_URL = os.environ.get('NETBOX_URL', 'http://192.168.1.131:8000')
NETBOX_TOKEN = os.environ.get('NETBOX_TOKEN')
SNAPSHOTS_DIR = Path('inventory/service-snapshots')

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


# Known service to port mappings
KNOWN_SERVICES = {
    '22': {'name': 'SSH', 'protocol': 'tcp', 'description': 'Secure Shell'},
    '80': {'name': 'HTTP', 'protocol': 'tcp', 'description': 'Web Server'},
    '443': {'name': 'HTTPS', 'protocol': 'tcp', 'description': 'Secure Web Server'},
    '5432': {'name': 'PostgreSQL', 'protocol': 'tcp', 'description': 'PostgreSQL Database'},
    '6379': {'name': 'Redis', 'protocol': 'tcp', 'description': 'Redis Cache'},
    '8000': {'name': 'NetBox', 'protocol': 'tcp', 'description': 'NetBox IPAM/DCIM'},
    '8200': {'name': 'Vault', 'protocol': 'tcp', 'description': 'HashiCorp Vault'},
    '3389': {'name': 'RDP', 'protocol': 'tcp', 'description': 'Remote Desktop'},
    '445': {'name': 'SMB', 'protocol': 'tcp', 'description': 'Samba File Sharing'},
    '3306': {'name': 'MySQL', 'protocol': 'tcp', 'description': 'MySQL Database'},
    '27017': {'name': 'MongoDB', 'protocol': 'tcp', 'description': 'MongoDB Database'},
    '9090': {'name': 'Prometheus', 'protocol': 'tcp', 'description': 'Prometheus Monitoring'},
    '3000': {'name': 'Grafana', 'protocol': 'tcp', 'description': 'Grafana Dashboard'},
}


class NetBoxServiceSync:
    """Sync service inventory to NetBox"""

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

    def _delete(self, endpoint: str) -> bool:
        """DELETE request to NetBox API"""
        url = f"{self.api_url}/{endpoint}"
        try:
            response = self.session.delete(url)
            response.raise_for_status()
            return True
        except requests.exceptions.RequestException as e:
            print(f"Error DELETE {endpoint}: {e}")
            return False

    def get_device_by_name(self, name: str) -> Dict:
        """Get device by name"""
        result = self._get('dcim/devices/', {'name': name})
        if result.get('results'):
            return result['results'][0]
        return {}

    def get_or_create_service_template(self, name: str, protocol: str, port: int) -> int:
        """Get or create a service template"""
        result = self._get('ipam/service-templates/', {'name': name})
        if result.get('results'):
            template_id = result['results'][0]['id']
            print(f"    ✓ Found service template: {name}")
            return template_id

        print(f"    + Creating service template: {name}")
        result = self._post('ipam/service-templates/', {
            'name': name,
            'protocol': protocol,
            'ports': [port]
        })
        return result.get('id')

    def clear_device_services(self, device_id: int, device_name: str):
        """Clear existing services for device"""
        result = self._get('ipam/services/', {'device_id': device_id})
        if result.get('results'):
            print(f"  Clearing {len(result['results'])} existing services for {device_name}")
            for service in result['results']:
                self._delete(f"ipam/services/{service['id']}/")

    def create_service(self, device_id: int, name: str, protocol: str, port: int, description: str = None):
        """Create a service for device"""
        data = {
            'device': device_id,
            'name': name,
            'protocol': protocol,
            'ports': [port]
        }
        if description:
            data['description'] = description

        result = self._post('ipam/services/', data)
        if result.get('id'):
            print(f"    + Created service: {name} on port {port}/{protocol}")
            return result['id']
        return None

    def update_device_custom_fields(self, device_id: int, custom_fields: dict):
        """Update device custom fields"""
        self._patch(f'dcim/devices/{device_id}/', {
            'custom_fields': custom_fields
        })


def load_service_snapshot(path: Path) -> Dict:
    """Load service snapshot YAML"""
    with open(path, 'r') as f:
        return yaml.safe_load(f)


def identify_service_from_port(port: str) -> Dict:
    """Identify service name from port number"""
    # Remove any whitespace and parse port
    port_clean = port.strip().split()[0] if ' ' in port else port.strip()

    if port_clean in KNOWN_SERVICES:
        return KNOWN_SERVICES[port_clean]

    # Unknown service
    return {
        'name': f'Service-{port_clean}',
        'protocol': 'tcp',
        'description': f'Unknown service on port {port_clean}'
    }


def main():
    print("=" * 60)
    print("Syncing Service Inventory to NetBox")
    print("=" * 60)
    print()

    if not SNAPSHOTS_DIR.exists():
        print(f"Error: Snapshots directory not found: {SNAPSHOTS_DIR}")
        print("Run: ansible-playbook playbooks/gather-service-inventory.yml")
        sys.exit(1)

    snapshot_files = list(SNAPSHOTS_DIR.glob('*-services.yml'))
    if not snapshot_files:
        print(f"Error: No service snapshots found in {SNAPSHOTS_DIR}")
        print("Run: ansible-playbook playbooks/gather-service-inventory.yml")
        sys.exit(1)

    print(f"Found {len(snapshot_files)} service snapshots\n")

    sync = NetBoxServiceSync()

    for snapshot_file in snapshot_files:
        print(f"Processing: {snapshot_file.name}")

        # Load snapshot
        snapshot = load_service_snapshot(snapshot_file)
        hostname = snapshot['hostname']

        # Get device from NetBox
        device = sync.get_device_by_name(hostname)
        if not device:
            print(f"  ⚠️  Device not found in NetBox: {hostname}")
            print(f"  Run: ./scripts/sync-ansible-to-netbox.py")
            continue

        device_id = device['id']
        print(f"  Device: {hostname} (ID: {device_id})")

        # Clear existing services (for fresh sync)
        sync.clear_device_services(device_id, hostname)

        # Process listening ports
        listening_ports = snapshot.get('listening_ports', [])
        print(f"  Found {len(listening_ports)} listening ports")

        services_created = 0
        for port_info in listening_ports:
            # Extract port number
            port = port_info.strip().split()[0] if ' ' in port_info else port_info.strip()

            # Skip if not a valid port
            try:
                port_num = int(port)
            except ValueError:
                continue

            # Identify service
            service_info = identify_service_from_port(port)

            # Create service in NetBox
            service_id = sync.create_service(
                device_id=device_id,
                name=service_info['name'],
                protocol=service_info['protocol'],
                port=port_num,
                description=service_info['description']
            )

            if service_id:
                services_created += 1

        # Update custom fields with additional info
        custom_fields = {}

        # Docker containers info
        docker_containers = snapshot.get('docker_containers', [])
        if docker_containers:
            custom_fields['docker_containers'] = len(docker_containers)

        # PostgreSQL info
        if snapshot.get('postgres_version'):
            custom_fields['postgres_version'] = snapshot['postgres_version'].strip()

        postgres_dbs = snapshot.get('postgres_databases', [])
        if postgres_dbs:
            db_list = [db.strip() for db in postgres_dbs if db.strip()]
            custom_fields['postgres_databases'] = ', '.join(db_list)

        print(f"  ✅ Created {services_created} services")
        print()

    print("=" * 60)
    print("✅ Service sync complete!")
    print("=" * 60)
    print()
    print("Next steps:")
    print("  1. View services: http://192.168.1.131:8000/ipam/services/")
    print("  2. View device details with services")
    print("  3. Create custom fields in NetBox UI for docker_containers, postgres_version, etc.")
    print()


if __name__ == '__main__':
    main()
