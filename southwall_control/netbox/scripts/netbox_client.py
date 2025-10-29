#!/usr/bin/env python3
"""
NetBox API Client for Southwall

Provides utilities for managing inventory in NetBox.
"""

import os
import sys
from pathlib import Path
import yaml
import argparse
from datetime import datetime

try:
    import pynetbox
except ImportError:
    print("Error: pynetbox not installed. Run: uv add pynetbox")
    sys.exit(1)

class SouthwallNetBoxClient:
    def __init__(self, url=None, token=None, config_file=None):
        """
        Initialize NetBox client.
        
        Args:
            url: NetBox URL
            token: API token
            config_file: Path to config file with URL and token
        """
        if config_file:
            self.load_config(config_file)
        else:
            self.url = url or os.getenv('NETBOX_URL')
            self.token = token or os.getenv('NETBOX_TOKEN')
        
        if not self.url or not self.token:
            raise ValueError("NetBox URL and token must be provided via parameters, config file, or environment variables")
        
        self.nb = pynetbox.api(self.url, token=self.token)
    
    def load_config(self, config_file):
        """Load configuration from YAML file."""
        with open(config_file, 'r') as f:
            config = yaml.safe_load(f)
        
        self.url = config.get('url')
        self.token = config.get('token')
        
        if not self.url or not self.token:
            raise ValueError("Config file must contain 'url' and 'token' fields")
    
    def test_connection(self):
        """Test connection to NetBox."""
        try:
            status = self.nb.status()
            print(f"✅ Connected to NetBox {status['netbox-version']}")
            return True
        except Exception as e:
            print(f"❌ Failed to connect to NetBox: {e}")
            return False
    
    def list_devices(self, site=None, role=None):
        """List devices in NetBox."""
        filters = {}
        if site:
            filters['site'] = site
        if role:
            filters['role'] = role
        
        devices = self.nb.dcim.devices.filter(**filters)
        return list(devices)
    
    def create_device(self, name, device_type, site, role, **kwargs):
        """Create a new device in NetBox."""
        device_data = {
            'name': name,
            'device_type': device_type,
            'site': site,
            'device_role': role,
            **kwargs
        }
        
        try:
            device = self.nb.dcim.devices.create(device_data)
            print(f"✅ Created device: {device.name}")
            return device
        except Exception as e:
            print(f"❌ Failed to create device {name}: {e}")
            return None
    
    def import_hardware_snapshot(self, snapshot_file):
        """Import hardware info from a snapshot file."""
        with open(snapshot_file, 'r') as f:
            snapshot = yaml.safe_load(f)
        
        hw_info = snapshot.get('hardware_info', {})
        metadata = snapshot.get('metadata', {})
        
        hostname = metadata.get('hostname') or hw_info.get('hostname')
        
        if not hostname:
            print(f"❌ No hostname found in snapshot {snapshot_file}")
            return None
        
        print(f"📦 Processing hardware snapshot for {hostname}")
        
        # Extract key information
        device_info = {
            'hostname': hostname,
            'os': hw_info.get('os'),
            'architecture': hw_info.get('architecture'),
            'collected_at': metadata.get('collected_at')
        }
        
        # OS-specific processing
        if hw_info.get('os') == 'Darwin':
            # macOS processing
            if 'system_hardware' in hw_info:
                sys_hw = hw_info['system_hardware']
                # Extract model, memory, etc.
            device_info['os_type'] = 'macOS'
        
        elif hw_info.get('os') == 'Linux':
            # Ubuntu/Linux processing
            device_info['os_type'] = 'Linux'
            if 'cpu_raw' in hw_info:
                # Parse CPU info
                pass
        
        return device_info
    
    def sync_southwall_inventory(self, snapshots_dir):
        """Sync all hardware snapshots to NetBox."""
        snapshots_path = Path(snapshots_dir)
        
        if not snapshots_path.exists():
            print(f"❌ Snapshots directory not found: {snapshots_dir}")
            return
        
        yaml_files = list(snapshots_path.glob('*.yaml'))
        
        if not yaml_files:
            print(f"❌ No YAML files found in {snapshots_dir}")
            return
        
        print(f"📋 Found {len(yaml_files)} snapshot files")
        
        for snapshot_file in yaml_files:
            print(f"\n🔄 Processing {snapshot_file.name}...")
            device_info = self.import_hardware_snapshot(snapshot_file)
            
            if device_info:
                print(f"   Device: {device_info['hostname']}")
                print(f"   OS: {device_info.get('os_type', 'Unknown')}")
                print(f"   Architecture: {device_info.get('architecture', 'Unknown')}")
                # Here you would actually create/update the device in NetBox
                # based on your specific NetBox setup

def create_sample_config():
    """Create a sample NetBox configuration file."""
    config = {
        'url': 'https://your-netbox-instance.com',
        'token': 'your-api-token-here',
        'default_site': 'southwall',
        'default_tenant': 'homelab'
    }
    
    config_dir = Path.home() / 'southwall_control' / 'netbox'
    config_file = config_dir / 'config.yaml'
    
    with open(config_file, 'w') as f:
        yaml.dump(config, f, default_flow_style=False, indent=2)
    
    print(f"✅ Sample config created at {config_file}")
    print("📝 Please edit this file with your actual NetBox URL and API token")
    return config_file

def main():
    parser = argparse.ArgumentParser(description='NetBox API client for Southwall')
    parser.add_argument('--config', help='Path to NetBox config file')
    parser.add_argument('--url', help='NetBox URL')
    parser.add_argument('--token', help='NetBox API token')
    
    subparsers = parser.add_subparsers(dest='command', help='Available commands')
    
    # Test connection
    subparsers.add_parser('test', help='Test NetBox connection')
    
    # List devices
    list_parser = subparsers.add_parser('list', help='List devices')
    list_parser.add_argument('--site', help='Filter by site')
    list_parser.add_argument('--role', help='Filter by role')
    
    # Sync inventory
    sync_parser = subparsers.add_parser('sync', help='Sync hardware snapshots to NetBox')
    sync_parser.add_argument('--snapshots-dir', 
                           default=str(Path.home() / 'southwall_control' / 'inventory_snapshots'),
                           help='Directory containing hardware snapshots')
    
    # Create sample config
    subparsers.add_parser('init-config', help='Create sample configuration file')
    
    args = parser.parse_args()
    
    if args.command == 'init-config':
        create_sample_config()
        return
    
    if not args.command:
        parser.print_help()
        return
    
    try:
        client = SouthwallNetBoxClient(
            url=args.url,
            token=args.token,
            config_file=args.config
        )
        
        if args.command == 'test':
            client.test_connection()
        
        elif args.command == 'list':
            devices = client.list_devices(site=args.site, role=args.role)
            print(f"Found {len(devices)} devices:")
            for device in devices:
                print(f"  - {device.name} ({device.device_type})")
        
        elif args.command == 'sync':
            client.sync_southwall_inventory(args.snapshots_dir)
    
    except ValueError as e:
        print(f"❌ Configuration error: {e}")
        print("\n💡 Run 'python netbox_client.py init-config' to create a sample config")
        print("💡 Or set NETBOX_URL and NETBOX_TOKEN environment variables")
    except Exception as e:
        print(f"❌ Error: {e}")

if __name__ == '__main__':
    main()

