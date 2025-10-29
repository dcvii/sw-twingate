#!/usr/bin/env python3
"""
Southwall Hardware Info Collection Script

Collects hardware information from Ubuntu and macOS systems.
Saves data to YAML snapshots in ~/southwall_control/inventory_snapshots/
"""

import subprocess
import platform
import json
import yaml
import socket
from datetime import datetime
from pathlib import Path
import argparse
import sys

def run_command(cmd, shell=False):
    """Run a command and return its output."""
    try:
        if isinstance(cmd, str) and not shell:
            cmd = cmd.split()
        
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            shell=shell
        )
        
        if result.returncode == 0:
            return result.stdout.strip()
        else:
            print(f"Warning: Command failed: {' '.join(cmd) if isinstance(cmd, list) else cmd}")
            print(f"Error: {result.stderr}")
            return None
    except Exception as e:
        print(f"Error running command {cmd}: {e}")
        return None

def collect_ubuntu_info():
    """Collect hardware info on Ubuntu systems."""
    info = {}
    
    # System info
    info['hostname'] = socket.gethostname()
    info['os'] = platform.system()
    info['os_release'] = platform.release()
    info['architecture'] = platform.machine()
    
    # CPU info
    cpu_info = run_command('lscpu')
    if cpu_info:
        info['cpu_raw'] = cpu_info
    
    # Memory info
    mem_info = run_command('cat /proc/meminfo')
    if mem_info:
        info['memory_raw'] = mem_info
    
    # Hardware info with lshw (requires sudo)
    lshw_info = run_command('sudo lshw -json')
    if lshw_info:
        try:
            info['hardware'] = json.loads(lshw_info)
        except json.JSONDecodeError:
            info['hardware_raw'] = lshw_info
    
    # Block devices
    lsblk_info = run_command('lsblk -J')
    if lsblk_info:
        try:
            info['block_devices'] = json.loads(lsblk_info)
        except json.JSONDecodeError:
            info['block_devices_raw'] = lsblk_info
    
    # DMI info (requires sudo)
    dmi_info = run_command('sudo dmidecode')
    if dmi_info:
        info['dmi_raw'] = dmi_info
    
    # Network interfaces
    ip_info = run_command('ip addr show')
    if ip_info:
        info['network_interfaces'] = ip_info
    
    return info

def collect_macos_info():
    """Collect hardware info on macOS systems."""
    info = {}
    
    # System info
    info['hostname'] = socket.gethostname()
    info['os'] = platform.system()
    info['os_release'] = platform.release()
    info['architecture'] = platform.machine()
    
    # System profiler info
    system_info = run_command('system_profiler SPHardwareDataType -json')
    if system_info:
        try:
            info['system_hardware'] = json.loads(system_info)
        except json.JSONDecodeError:
            info['system_hardware_raw'] = system_info
    
    # Storage info
    storage_info = run_command('system_profiler SPStorageDataType -json')
    if storage_info:
        try:
            info['storage'] = json.loads(storage_info)
        except json.JSONDecodeError:
            info['storage_raw'] = storage_info
    
    # Memory info
    memory_info = run_command('system_profiler SPMemoryDataType -json')
    if memory_info:
        try:
            info['memory'] = json.loads(memory_info)
        except json.JSONDecodeError:
            info['memory_raw'] = memory_info
    
    # Disk utility info
    diskutil_info = run_command('diskutil list -plist')
    if diskutil_info:
        info['diskutil_raw'] = diskutil_info
    
    # System control info
    sysctl_hw = run_command('sysctl hw')
    if sysctl_hw:
        info['sysctl_hw'] = sysctl_hw
    
    # Network interfaces
    ifconfig_info = run_command('ifconfig')
    if ifconfig_info:
        info['network_interfaces'] = ifconfig_info
    
    return info

def save_snapshot(data, hostname=None):
    """Save hardware info to YAML snapshot."""
    if not hostname:
        hostname = socket.gethostname()
    
    timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
    filename = f"{hostname}_{timestamp}.yaml"
    
    # Get the script's directory and find inventory_snapshots
    script_dir = Path(__file__).parent
    snapshots_dir = script_dir.parent / 'inventory_snapshots'
    snapshots_dir.mkdir(exist_ok=True)
    
    filepath = snapshots_dir / filename
    
    # Add metadata
    snapshot_data = {
        'metadata': {
            'collected_at': datetime.now().isoformat(),
            'hostname': hostname,
            'collector_version': '1.0.0'
        },
        'hardware_info': data
    }
    
    with open(filepath, 'w') as f:
        yaml.dump(snapshot_data, f, default_flow_style=False, indent=2)
    
    print(f"Hardware info saved to: {filepath}")
    return filepath

def main():
    parser = argparse.ArgumentParser(description='Collect hardware information for Southwall inventory')
    parser.add_argument('--hostname', help='Override hostname for output file')
    parser.add_argument('--output-dir', help='Override output directory')
    args = parser.parse_args()
    
    system = platform.system().lower()
    
    print(f"Collecting hardware info for {system} system...")
    
    if system == 'linux':
        # Check if it's Ubuntu
        distro_info = run_command('cat /etc/os-release')
        if distro_info and 'ubuntu' in distro_info.lower():
            data = collect_ubuntu_info()
        else:
            print("Warning: This script is optimized for Ubuntu. Collecting basic Linux info...")
            data = collect_ubuntu_info()  # Basic collection should work on most Linux
    elif system == 'darwin':
        data = collect_macos_info()
    else:
        print(f"Unsupported system: {system}")
        sys.exit(1)
    
    if not data:
        print("Failed to collect hardware information")
        sys.exit(1)
    
    filepath = save_snapshot(data, args.hostname)
    print(f"Collection complete. Data saved to {filepath}")

if __name__ == '__main__':
    main()

