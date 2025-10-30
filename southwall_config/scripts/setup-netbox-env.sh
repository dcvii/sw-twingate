#!/bin/bash
#
# Setup NetBox Environment Variables
#
# This script retrieves NetBox credentials from Vault and exports them
# as environment variables for use with Ansible dynamic inventory.
#
# Usage:
#   source scripts/setup-netbox-env.sh
#
# Prerequisites:
#   - Vault CLI installed
#   - VAULT_ADDR set or passed as argument
#   - VAULT_TOKEN set or valid vault login
#

# Don't use set -e when sourced, as it will exit the user's shell on error
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Script is being executed, not sourced
    set -e
fi

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Configuration
VAULT_ADDR="${VAULT_ADDR:-http://192.168.1.236:8200}"
NETBOX_URL="${NETBOX_URL:-http://192.168.1.131:8000}"

echo -e "${GREEN}Setting up NetBox environment variables...${NC}"
echo ""

# Check if vault CLI exists
if ! command -v vault &> /dev/null; then
    echo -e "${RED}Error: vault CLI not found${NC}"
    echo "Install with: brew install hashicorp/tap/vault"
    return 1 2>/dev/null || exit 1
fi

# Set Vault address
export VAULT_ADDR="$VAULT_ADDR"
echo -e "Vault address: ${YELLOW}$VAULT_ADDR${NC}"

# Check Vault connection
if ! vault status &>/dev/null; then
    echo -e "${RED}Error: Cannot connect to Vault at $VAULT_ADDR${NC}"
    echo "Ensure Vault is running and accessible"
    return 1 2>/dev/null || exit 1
fi

# Check if authenticated
if ! vault token lookup &>/dev/null; then
    echo -e "${YELLOW}Not authenticated to Vault${NC}"
    echo "Please login:"
    vault login
fi

echo -e "${GREEN}✓ Connected to Vault${NC}"
echo ""

# Retrieve NetBox API token from Vault
echo -e "Retrieving NetBox API token from Vault..."

# Try write-enabled token first (for API automation)
NETBOX_TOKEN=$(vault kv get -field=token kv/api-tokens/netbox-write 2>/dev/null)

if [ -z "$NETBOX_TOKEN" ]; then
    echo -e "${YELLOW}Write token not found, trying superuser token...${NC}"
    NETBOX_TOKEN=$(vault kv get -field=superuser_api_token kv/netbox/config 2>/dev/null)
fi

if [ -z "$NETBOX_TOKEN" ]; then
    echo -e "${RED}Error: Could not retrieve NetBox token from Vault${NC}"
    echo "Expected paths:"
    echo "  - kv/api-tokens/netbox-write (field: token) - write-enabled token"
    echo "  - kv/netbox/config (field: superuser_api_token) - read-only token"
    return 1 2>/dev/null || exit 1
fi

echo -e "${GREEN}✓ Retrieved NetBox API token${NC}"

# Export environment variables
export NETBOX_URL="$NETBOX_URL"
export NETBOX_TOKEN="$NETBOX_TOKEN"

echo ""
echo -e "${GREEN}Environment variables set:${NC}"
echo -e "  ${YELLOW}VAULT_ADDR${NC}=${VAULT_ADDR}"
echo -e "  ${YELLOW}NETBOX_URL${NC}=${NETBOX_URL}"
echo -e "  ${YELLOW}NETBOX_TOKEN${NC}=<hidden> (${#NETBOX_TOKEN} characters)"
echo ""
echo -e "${GREEN}You can now use NetBox dynamic inventory with Ansible:${NC}"
echo ""
echo -e "  # List all hosts from NetBox"
echo -e "  ansible-inventory -i ansible/inventory/netbox_dynamic_inventory.py --list"
echo ""
echo -e "  # Test connection to NetBox hosts"
echo -e "  ansible -i ansible/inventory/netbox_dynamic_inventory.py all -m ping"
echo ""
echo -e "  # Run playbook with NetBox inventory"
echo -e "  ansible-playbook -i ansible/inventory/netbox_dynamic_inventory.py playbooks/system-info.yml"
echo ""
