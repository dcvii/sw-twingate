#!/usr/bin/env -S uv run --quiet --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#     "requests",
# ]
# ///
"""
NetBox Dynamic Inventory for Ansible

This script queries NetBox API and generates Ansible inventory dynamically.
It supports both --list and --host options required by Ansible.

Usage:
    # Test the script directly
    ./netbox_dynamic_inventory.py --list
    ./netbox_dynamic_inventory.py --host brass

    # Use with ansible commands
    ansible -i ansible/inventory/netbox_dynamic_inventory.py all --list-hosts
    ansible-inventory -i ansible/inventory/netbox_dynamic_inventory.py --list

Configuration:
    Set these environment variables:
    - NETBOX_URL: NetBox instance URL (default: http://192.168.1.131:8000)
    - NETBOX_TOKEN: NetBox API token (retrieve from Vault)
    - VAULT_ADDR: Vault address for token retrieval
    - VAULT_TOKEN: Vault token for authentication

Prerequisites:
    brew install uv
"""

import os
import sys
import json
import argparse
import subprocess
from typing import Dict, List, Any

try:
    import requests
except ImportError:
    print("Error: requests module not installed. Run: pip install requests", file=sys.stderr)
    sys.exit(1)


class NetBoxInventory:
    """NetBox Dynamic Inventory Generator for Ansible"""

    def __init__(self):
        # NetBox configuration
        self.netbox_url = os.environ.get('NETBOX_URL', 'http://192.168.1.131:8000')
        self.netbox_token = os.environ.get('NETBOX_TOKEN')

        # If token not in env, try to get it from Vault
        if not self.netbox_token:
            self.netbox_token = self._get_token_from_vault()

        if not self.netbox_token:
            print("Error: NETBOX_TOKEN not found in environment or Vault", file=sys.stderr)
            print("Set NETBOX_TOKEN or configure Vault access", file=sys.stderr)
            sys.exit(1)

        # Setup session
        self.session = requests.Session()
        self.session.headers.update({
            'Authorization': f'Token {self.netbox_token}',
            'Content-Type': 'application/json',
            'Accept': 'application/json'
        })

        # Inventory structure
        self.inventory = {
            '_meta': {
                'hostvars': {}
            }
        }

    def _get_token_from_vault(self) -> str:
        """Retrieve NetBox API token from Vault"""
        vault_addr = os.environ.get('VAULT_ADDR')
        vault_token = os.environ.get('VAULT_TOKEN')

        if not vault_addr or not vault_token:
            return None

        try:
            # Try to get token from Vault
            result = subprocess.run(
                ['vault', 'kv', 'get', '-field=token', 'kv/api-tokens/netbox'],
                capture_output=True,
                text=True,
                env={**os.environ, 'VAULT_ADDR': vault_addr, 'VAULT_TOKEN': vault_token}
            )

            if result.returncode == 0:
                return result.stdout.strip()
        except Exception as e:
            print(f"Warning: Could not retrieve token from Vault: {e}", file=sys.stderr)

        return None

    def _api_get(self, endpoint: str, params: dict = None) -> Dict:
        """Make GET request to NetBox API"""
        url = f"{self.netbox_url}/api/{endpoint}"

        try:
            response = self.session.get(url, params=params, timeout=10)
            response.raise_for_status()
            return response.json()
        except requests.exceptions.RequestException as e:
            print(f"Error fetching {endpoint}: {e}", file=sys.stderr)
            return {}

    def _get_all_pages(self, endpoint: str, params: dict = None) -> List[Dict]:
        """Get all results from paginated API endpoint"""
        results = []
        params = params or {}
        params['limit'] = 1000  # Maximum page size

        while True:
            data = self._api_get(endpoint, params)

            if 'results' in data:
                results.extend(data['results'])

                # Check if there's a next page
                if data.get('next'):
                    # Extract offset from next URL
                    next_url = data['next']
                    if 'offset=' in next_url:
                        offset = next_url.split('offset=')[1].split('&')[0]
                        params['offset'] = offset
                    else:
                        break
                else:
                    break
            else:
                break

        return results

    def generate_inventory(self) -> Dict:
        """Generate Ansible inventory from NetBox"""

        # Fetch all devices
        devices = self._get_all_pages('dcim/devices/')

        if not devices:
            print("Warning: No devices found in NetBox", file=sys.stderr)
            return self.inventory

        # Fetch all sites for grouping
        sites = self._get_all_pages('dcim/sites/')
        site_map = {site['id']: site['name'] for site in sites}

        # Fetch all device roles for grouping
        roles = self._get_all_pages('dcim/device-roles/')
        role_map = {role['id']: role['name'] for role in roles}

        # Fetch all platforms for OS info
        platforms = self._get_all_pages('dcim/platforms/')
        platform_map = {platform['id']: platform['name'] for platform in platforms}

        # Process each device
        for device in devices:
            hostname = device['name']

            # Get primary IP
            primary_ip = None
            if device.get('primary_ip'):
                primary_ip_data = device['primary_ip']
                # Extract IP address without CIDR
                primary_ip = primary_ip_data['address'].split('/')[0]

            # Skip devices without IP
            if not primary_ip:
                print(f"Warning: Device {hostname} has no primary IP, skipping", file=sys.stderr)
                continue

            # Get site name
            site_id = device.get('site', {}).get('id') if device.get('site') else None
            site_name = site_map.get(site_id, 'unknown_site')

            # Get role name
            role_id = device.get('device_role', {}).get('id') if device.get('device_role') else None
            role_name = role_map.get(role_id, 'unknown_role')

            # Get platform
            platform_id = device.get('platform', {}).get('id') if device.get('platform') else None
            platform_name = platform_map.get(platform_id, 'unknown_platform')

            # Determine ansible_user based on platform
            ansible_user = 'sixo'  # Default for Ubuntu
            if 'macos' in platform_name.lower() or 'darwin' in platform_name.lower():
                ansible_user = 'mdcb'

            # Build hostvars
            hostvars = {
                'ansible_host': primary_ip,
                'ansible_user': ansible_user,
                'ansible_ssh_private_key_file': '~/.ssh/id_rsa',
                'netbox_device_id': device['id'],
                'netbox_device_role': role_name,
                'netbox_site': site_name,
                'netbox_platform': platform_name,
            }

            # Add custom fields if present
            if device.get('custom_fields'):
                for key, value in device['custom_fields'].items():
                    if value is not None:
                        hostvars[f'netbox_custom_{key}'] = value

            # Add to hostvars
            self.inventory['_meta']['hostvars'][hostname] = hostvars

            # Create groups and add hosts
            # Group by site
            site_group = f"site_{site_name}"
            if site_group not in self.inventory:
                self.inventory[site_group] = {'hosts': []}
            self.inventory[site_group]['hosts'].append(hostname)

            # Group by role
            role_group = f"role_{role_name}"
            if role_group not in self.inventory:
                self.inventory[role_group] = {'hosts': []}
            self.inventory[role_group]['hosts'].append(hostname)

            # Group by platform
            platform_group = f"platform_{platform_name}"
            if platform_group not in self.inventory:
                self.inventory[platform_group] = {'hosts': []}
            self.inventory[platform_group]['hosts'].append(hostname)

            # Group by status
            status = device.get('status', {}).get('value', 'unknown')
            status_group = f"status_{status}"
            if status_group not in self.inventory:
                self.inventory[status_group] = {'hosts': []}
            self.inventory[status_group]['hosts'].append(hostname)

        # Create meta groups
        if 'site_southwall' in self.inventory:
            self.inventory['southwall'] = {
                'children': ['site_southwall']
            }

        # Create 'all' group children
        all_groups = [g for g in self.inventory.keys() if g not in ['_meta', 'all']]
        if all_groups:
            self.inventory['all'] = {
                'children': all_groups
            }

        return self.inventory

    def get_host(self, hostname: str) -> Dict:
        """Get hostvars for a specific host"""
        inventory = self.generate_inventory()
        return inventory['_meta']['hostvars'].get(hostname, {})


def main():
    parser = argparse.ArgumentParser(description='NetBox Dynamic Inventory for Ansible')
    parser.add_argument('--list', action='store_true', help='List all hosts')
    parser.add_argument('--host', help='Get variables for a specific host')

    args = parser.parse_args()

    inventory = NetBoxInventory()

    if args.list:
        # Return full inventory
        result = inventory.generate_inventory()
        print(json.dumps(result, indent=2))

    elif args.host:
        # Return hostvars for specific host
        result = inventory.get_host(args.host)
        print(json.dumps(result, indent=2))

    else:
        # No arguments - print help
        parser.print_help()
        sys.exit(1)


if __name__ == '__main__':
    main()
