#!/usr/bin/env bash
# SSH to servers using credentials from Vault
# Usage: ./vault-ssh.sh <hostname> [command]

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Vault configuration
VAULT_ADDR="${VAULT_ADDR:-http://192.168.1.236:8200}"
export VAULT_ADDR

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <hostname> [command]"
    echo ""
    echo "Available hosts:"
    echo "  Ubuntu: brass, iron, gold, stinger"
    echo "  macOS:  mace, kopis, gladius"
    echo ""
    echo "Examples:"
    echo "  $0 brass                              # Interactive SSH session"
    echo "  $0 brass 'ls -la'                    # Run single command"
    echo "  $0 brass 'sudo systemctl status sshd' # Run command with sudo"
    exit 1
fi

HOSTNAME=$1
COMMAND="${2:-}"

# Check Vault connection
if ! vault status &>/dev/null; then
    echo -e "${RED}Error: Cannot connect to Vault at ${VAULT_ADDR}${NC}"
    exit 1
fi

# Retrieve credentials from Vault
echo -e "${YELLOW}Retrieving credentials for ${HOSTNAME} from Vault...${NC}"

IP=$(vault kv get -field=ip_address "kv/ansible/hosts/${HOSTNAME}" 2>/dev/null)
USER=$(vault kv get -field=ansible_user "kv/ansible/hosts/${HOSTNAME}" 2>/dev/null)
SUDO_PASS=$(vault kv get -field=ansible_become_password "kv/ansible/hosts/${HOSTNAME}" 2>/dev/null)

if [[ -z "$IP" ]]; then
    echo -e "${RED}Error: Host ${HOSTNAME} not found in Vault${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Credentials retrieved${NC}"
echo -e "  Host: ${HOSTNAME}"
echo -e "  IP: ${IP}"
echo -e "  User: ${USER}"
echo ""

# Execute SSH command
if [[ -z "$COMMAND" ]]; then
    # Interactive session
    echo -e "${YELLOW}Opening interactive SSH session to ${USER}@${IP}...${NC}"
    ssh -o StrictHostKeyChecking=no "${USER}@${IP}"
else
    # Run command
    if [[ "$COMMAND" == sudo* ]]; then
        # Command requires sudo - pass password via stdin
        echo -e "${YELLOW}Running command with sudo: ${COMMAND}${NC}"
        echo "$SUDO_PASS" | ssh -o StrictHostKeyChecking=no -t "${USER}@${IP}" "sudo -S ${COMMAND#sudo }"
    else
        # Regular command
        echo -e "${YELLOW}Running command: ${COMMAND}${NC}"
        ssh -o StrictHostKeyChecking=no "${USER}@${IP}" "$COMMAND"
    fi
fi
