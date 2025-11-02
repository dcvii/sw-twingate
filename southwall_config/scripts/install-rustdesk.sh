#!/usr/bin/env bash
# Install RustDesk on Ubuntu servers
# Run this script to install RustDesk 1.2.3 on brass, iron, and gold

set -e

RUSTDESK_VERSION="1.2.3"
RUSTDESK_URL="https://github.com/rustdesk/rustdesk/releases/download/${RUSTDESK_VERSION}/rustdesk-${RUSTDESK_VERSION}-x86_64.deb"

SERVERS=("brass:192.168.1.30" "iron:192.168.1.236" "gold:192.168.1.178")

echo "========================================"
echo "RustDesk Installation Script"
echo "Version: ${RUSTDESK_VERSION}"
echo "========================================"
echo ""

for SERVER_INFO in "${SERVERS[@]}"; do
    IFS=':' read -r HOSTNAME IP <<< "$SERVER_INFO"

    echo "----------------------------------------"
    echo "Installing RustDesk on ${HOSTNAME} (${IP})"
    echo "----------------------------------------"

    # Check if already installed
    if ssh -o StrictHostKeyChecking=no sixo@${IP} "dpkg -l rustdesk 2>/dev/null | grep -q rustdesk"; then
        echo "✓ RustDesk is already installed on ${HOSTNAME}"
        ssh sixo@${IP} "rustdesk --version 2>/dev/null || echo 'Version check failed'"
        echo ""
        continue
    fi

    echo "Downloading RustDesk ${RUSTDESK_VERSION}..."
    ssh sixo@${IP} "wget -q ${RUSTDESK_URL} -O /tmp/rustdesk-${RUSTDESK_VERSION}-x86_64.deb"

    echo "Installing dependencies..."
    ssh sixo@${IP} "sudo apt-get update -qq && sudo apt-get install -y -qq \
        libxcb-randr0 libxdo3 libxfixes3 libxcb-shape0 libxcb-xfixes0 \
        libasound2 libsystemd0 curl libva-drm2 libva-x11-2 libvdpau1 \
        libgstreamer1.0-0 libgstreamer-plugins-base1.0-0"

    echo "Installing RustDesk..."
    ssh sixo@${IP} "sudo dpkg -i /tmp/rustdesk-${RUSTDESK_VERSION}-x86_64.deb || sudo apt-get install -f -y"

    echo "Enabling and starting RustDesk service..."
    ssh sixo@${IP} "sudo systemctl enable rustdesk && sudo systemctl start rustdesk"

    echo "Cleaning up..."
    ssh sixo@${IP} "rm -f /tmp/rustdesk-${RUSTDESK_VERSION}-x86_64.deb"

    echo "Verifying installation..."
    sleep 2
    ssh sixo@${IP} "systemctl status rustdesk --no-pager | head -10"

    echo "✓ RustDesk installed successfully on ${HOSTNAME}"
    echo ""
done

echo "========================================"
echo "Installation Complete!"
echo "========================================"
echo ""
echo "Next steps:"
echo "1. Test RustDesk connections from each server"
echo "2. Configure RustDesk passwords: ssh sixo@<ip> 'rustdesk --password <password>'"
echo "3. Get RustDesk IDs: ssh sixo@<ip> 'rustdesk --get-id'"
echo "4. Once tested and working, decommission NoMachine"
echo ""
echo "RustDesk ports (for Twingate/firewall config):"
echo "  - 21115-21119 (TCP/UDP) - Peer-to-peer connections"
echo ""
