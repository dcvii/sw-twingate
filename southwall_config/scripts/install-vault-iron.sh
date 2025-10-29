#!/bin/bash
#
# HashiCorp Vault Installation Script for Iron Server
# Purpose: Install Vault natively (systemd) for secrets management
# Target: iron (192.168.1.236) - Ubuntu 24.04 LTS
# Installation Method: Official HashiCorp repository
#
# Usage:
#   # Option 1: Run locally on iron
#   ./install-vault-iron.sh
#
#   # Option 2: Run remotely via SSH
#   ssh sixo@192.168.1.236 'bash -s' < install-vault-iron.sh
#
#   # Option 3: Copy and execute
#   scp install-vault-iron.sh sixo@192.168.1.236:/tmp/
#   ssh sixo@192.168.1.236 'bash /tmp/install-vault-iron.sh'
#

set -e  # Exit on error
set -u  # Exit on undefined variable

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== HashiCorp Vault Installation for Iron ===${NC}"
echo ""
echo "Target Server: iron (192.168.1.236)"
echo "Installation Method: Native systemd service"
echo "Vault Version: Latest stable from HashiCorp repository"
echo ""

# Check if running as root or with sudo
if [[ $EUID -ne 0 ]]; then
   echo -e "${YELLOW}This script requires sudo privileges.${NC}"
   echo "It will prompt for your password when needed."
   SUDO='sudo'
else
   SUDO=''
fi

# Step 1: Install prerequisites
echo -e "${GREEN}[1/8] Installing prerequisites...${NC}"
$SUDO apt-get update -qq
$SUDO apt-get install -y wget gpg curl lsb-release software-properties-common

# Step 2: Add HashiCorp GPG key
echo -e "${GREEN}[2/8] Adding HashiCorp GPG key...${NC}"
wget -O- https://apt.releases.hashicorp.com/gpg | \
  $SUDO gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

# Step 3: Add HashiCorp repository
echo -e "${GREEN}[3/8] Adding HashiCorp repository...${NC}"
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
  $SUDO tee /etc/apt/sources.list.d/hashicorp.list

# Step 4: Update package list
echo -e "${GREEN}[4/8] Updating package lists...${NC}"
$SUDO apt-get update -qq

# Step 5: Install Vault
echo -e "${GREEN}[5/8] Installing HashiCorp Vault...${NC}"
$SUDO apt-get install -y vault

# Step 6: Verify installation
echo -e "${GREEN}[6/8] Verifying Vault installation...${NC}"
vault version

# Step 7: Create Vault configuration directory
echo -e "${GREEN}[7/8] Creating Vault configuration...${NC}"
$SUDO mkdir -p /etc/vault.d
$SUDO mkdir -p /opt/vault/data
$SUDO chown -R vault:vault /opt/vault

# Step 8: Create Vault configuration file
echo -e "${GREEN}[8/8] Writing Vault configuration file...${NC}"
$SUDO tee /etc/vault.d/vault.hcl > /dev/null <<'EOF'
# Vault Configuration for Iron Server
# Purpose: Secrets management for local job execution
# Storage: Integrated storage (Raft)

ui = true

storage "raft" {
  path    = "/opt/vault/data"
  node_id = "iron"
}

listener "tcp" {
  address       = "127.0.0.1:8200"
  tls_disable   = 1
  # Note: TLS disabled for localhost-only access
  # Will be secured via Twingate for remote access
}

api_addr = "http://127.0.0.1:8200"
cluster_addr = "https://127.0.0.1:8201"

# Disable mlock for development (enable in production)
disable_mlock = true

# Log level
log_level = "Info"

# Telemetry disabled for minimal resource usage
telemetry {
  disable_hostname = true
}
EOF

echo ""
echo -e "${GREEN}=== Vault Installation Complete ===${NC}"
echo ""
echo "Vault has been installed and configured on iron."
echo ""
echo -e "${YELLOW}IMPORTANT NEXT STEPS:${NC}"
echo ""
echo "1. Enable and start Vault service:"
echo "   sudo systemctl enable vault"
echo "   sudo systemctl start vault"
echo ""
echo "2. Check Vault status:"
echo "   sudo systemctl status vault"
echo "   vault status"
echo ""
echo "3. Initialize Vault (IMPORTANT - Save the keys!):"
echo "   export VAULT_ADDR='http://127.0.0.1:8200'"
echo "   vault operator init"
echo ""
echo "4. Unseal Vault (use keys from init):"
echo "   vault operator unseal"
echo ""
echo "5. Authenticate with root token:"
echo "   vault login"
echo ""
echo -e "${YELLOW}SECURITY NOTES:${NC}"
echo "- Vault is configured to listen on 127.0.0.1:8200 (localhost only)"
echo "- Remote access will be via Twingate (coming soon)"
echo "- Save your unseal keys and root token in a SECURE location"
echo "- Never commit secrets to git"
echo "- Consider using Vault auto-unseal for production"
echo ""
echo "Configuration file: /etc/vault.d/vault.hcl"
echo "Data directory: /opt/vault/data"
echo "Service: vault.service"
echo ""
echo -e "${GREEN}Installation log saved. Ready for initialization!${NC}"
