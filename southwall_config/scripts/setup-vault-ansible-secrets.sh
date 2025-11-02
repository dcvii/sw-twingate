#!/usr/bin/env bash
# Store Ansible SSH and sudo credentials in Vault
# This allows automated operations without manual password entry

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Vault configuration
VAULT_ADDR="${VAULT_ADDR:-http://192.168.1.236:8200}"
export VAULT_ADDR

echo -e "${GREEN}============================================================${NC}"
echo -e "${GREEN}Ansible Credentials Setup for Vault${NC}"
echo -e "${GREEN}============================================================${NC}"
echo ""
echo -e "Vault address: ${YELLOW}${VAULT_ADDR}${NC}"
echo ""

# Check Vault connection
if ! vault status &>/dev/null; then
    echo -e "${RED}Error: Cannot connect to Vault at ${VAULT_ADDR}${NC}"
    echo "Ensure Vault is running and accessible"
    exit 1
fi

# Check if authenticated
if ! vault token lookup &>/dev/null; then
    echo -e "${YELLOW}Not authenticated to Vault. Please login:${NC}"
    vault login
fi

echo -e "${GREEN}✓ Connected to Vault${NC}"
echo ""

# Store SSH private key
echo -e "${YELLOW}Storing SSH credentials...${NC}"

SSH_PRIVATE_KEY_PATH="${HOME}/.ssh/id_rsa"
SSH_PUBLIC_KEY_PATH="${HOME}/.ssh/id_rsa.pub"

if [[ ! -f "${SSH_PRIVATE_KEY_PATH}" ]]; then
    echo -e "${RED}Error: SSH private key not found at ${SSH_PRIVATE_KEY_PATH}${NC}"
    exit 1
fi

echo "Reading SSH private key from ${SSH_PRIVATE_KEY_PATH}"
SSH_PRIVATE_KEY=$(cat "${SSH_PRIVATE_KEY_PATH}")
SSH_PUBLIC_KEY=$(cat "${SSH_PUBLIC_KEY_PATH}")

vault kv put kv/ansible/ssh_key \
    private_key="${SSH_PRIVATE_KEY}" \
    public_key="${SSH_PUBLIC_KEY}" \
    key_path="${SSH_PRIVATE_KEY_PATH}" \
    comment="SSH key for Ansible automation (mdcb@mace)"

echo -e "${GREEN}✓ SSH keys stored in kv/ansible/ssh_key${NC}"
echo ""

# Store sudo passwords for each Ubuntu server
echo -e "${YELLOW}Setting up sudo passwords for Ubuntu servers...${NC}"
echo ""
echo "You'll be prompted to enter the sudo password for user 'sixo' on each server."
echo "This is the password used when running: sudo <command>"
echo ""

SERVERS=("brass:192.168.1.30" "iron:192.168.1.236" "gold:192.168.1.178" "stinger:192.168.1.131")

for SERVER_INFO in "${SERVERS[@]}"; do
    IFS=':' read -r HOSTNAME IP <<< "$SERVER_INFO"

    echo -e "${YELLOW}Enter sudo password for ${HOSTNAME} (sixo@${IP}):${NC}"
    read -s SUDO_PASSWORD
    echo ""

    vault kv put "kv/ansible/hosts/${HOSTNAME}" \
        hostname="${HOSTNAME}" \
        ip_address="${IP}" \
        ansible_user="sixo" \
        ansible_become_password="${SUDO_PASSWORD}" \
        ansible_ssh_private_key_file="${SSH_PRIVATE_KEY_PATH}"

    echo -e "${GREEN}✓ Stored credentials for ${HOSTNAME}${NC}"
done

echo ""

# Store macOS server credentials
echo -e "${YELLOW}Setting up sudo passwords for macOS servers...${NC}"
echo ""

MACOS_SERVERS=("mace:192.168.1.226" "kopis:192.168.1.182" "gladius:192.168.1.136")

for SERVER_INFO in "${MACOS_SERVERS[@]}"; do
    IFS=':' read -r HOSTNAME IP <<< "$SERVER_INFO"

    echo -e "${YELLOW}Enter sudo password for ${HOSTNAME} (mdcb@${IP}):${NC}"
    read -s SUDO_PASSWORD
    echo ""

    vault kv put "kv/ansible/hosts/${HOSTNAME}" \
        hostname="${HOSTNAME}" \
        ip_address="${IP}" \
        ansible_user="mdcb" \
        ansible_become_password="${SUDO_PASSWORD}" \
        ansible_ssh_private_key_file="${SSH_PRIVATE_KEY_PATH}"

    echo -e "${GREEN}✓ Stored credentials for ${HOSTNAME}${NC}"
done

echo ""
echo -e "${GREEN}============================================================${NC}"
echo -e "${GREEN}✓ All credentials stored successfully!${NC}"
echo -e "${GREEN}============================================================${NC}"
echo ""
echo "Credentials stored in Vault:"
echo "  - kv/ansible/ssh_key (SSH private/public keys)"
echo "  - kv/ansible/hosts/brass (sudo password)"
echo "  - kv/ansible/hosts/iron (sudo password)"
echo "  - kv/ansible/hosts/gold (sudo password)"
echo "  - kv/ansible/hosts/stinger (sudo password)"
echo "  - kv/ansible/hosts/mace (sudo password)"
echo "  - kv/ansible/hosts/kopis (sudo password)"
echo "  - kv/ansible/hosts/gladius (sudo password)"
echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo "1. Create Ansible lookup plugin to read from Vault"
echo "2. Update playbooks to use Vault for credentials"
echo "3. Test automated operations"
echo ""
echo -e "${YELLOW}To retrieve a password:${NC}"
echo "  vault kv get -field=ansible_become_password kv/ansible/hosts/brass"
echo ""
echo -e "${YELLOW}To retrieve SSH key:${NC}"
echo "  vault kv get -field=private_key kv/ansible/ssh_key"
echo ""
