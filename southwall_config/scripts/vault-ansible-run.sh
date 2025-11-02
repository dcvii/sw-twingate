#!/usr/bin/env bash
# Run Ansible playbooks using credentials from Vault
# Usage: ./vault-ansible-run.sh <playbook> [options]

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
    echo "Usage: $0 <playbook> [ansible-playbook options]"
    echo ""
    echo "Examples:"
    echo "  $0 ansible/playbooks/install-rustdesk.yml --limit brass,iron,gold"
    echo "  $0 ansible/playbooks/system-info.yml"
    echo "  $0 ansible/playbooks/gather-service-inventory.yml --check"
    exit 1
fi

PLAYBOOK=$1
shift  # Remove first argument, rest are ansible options

# Check Vault connection
if ! vault status &>/dev/null; then
    echo -e "${RED}Error: Cannot connect to Vault at ${VAULT_ADDR}${NC}"
    exit 1
fi

# Check if authenticated
if ! vault token lookup &>/dev/null; then
    echo -e "${YELLOW}Not authenticated to Vault. Please login:${NC}"
    vault login
fi

echo -e "${GREEN}✓ Connected to Vault${NC}"
echo ""

# Create temporary inventory with Vault-sourced credentials
TEMP_INVENTORY=$(mktemp).yml
trap "rm -f ${TEMP_INVENTORY}" EXIT

echo -e "${YELLOW}Generating dynamic inventory from Vault...${NC}"

# Generate inventory with credentials from Vault
cat > "${TEMP_INVENTORY}" <<'EOF'
---
all:
  children:
    ubuntu_servers:
      hosts:
EOF

# Add Ubuntu servers
for HOST in brass iron gold stinger; do
    IP=$(vault kv get -field=ip_address "kv/ansible/hosts/${HOST}" 2>/dev/null || echo "")
    if [[ -n "$IP" ]]; then
        USER=$(vault kv get -field=ansible_user "kv/ansible/hosts/${HOST}")
        SUDO_PASS=$(vault kv get -field=ansible_become_password "kv/ansible/hosts/${HOST}")
        SSH_KEY=$(vault kv get -field=key_path "kv/ansible/ssh_key")

        cat >> "${TEMP_INVENTORY}" <<EOF
        ${HOST}:
          ansible_host: ${IP}
          ansible_user: ${USER}
          ansible_ssh_private_key_file: ${SSH_KEY}
          ansible_become_password: "${SUDO_PASS}"
EOF
    fi
done

# Add macOS servers
cat >> "${TEMP_INVENTORY}" <<'EOF'
    macos_servers:
      hosts:
EOF

for HOST in mace kopis gladius; do
    IP=$(vault kv get -field=ip_address "kv/ansible/hosts/${HOST}" 2>/dev/null || echo "")
    if [[ -n "$IP" ]]; then
        USER=$(vault kv get -field=ansible_user "kv/ansible/hosts/${HOST}")
        SUDO_PASS=$(vault kv get -field=ansible_become_password "kv/ansible/hosts/${HOST}")
        SSH_KEY=$(vault kv get -field=key_path "kv/ansible/ssh_key")

        cat >> "${TEMP_INVENTORY}" <<EOF
        ${HOST}:
          ansible_host: ${IP}
          ansible_user: ${USER}
          ansible_ssh_private_key_file: ${SSH_KEY}
          ansible_become_password: "${SUDO_PASS}"
EOF
    fi
done

# Add common vars
cat >> "${TEMP_INVENTORY}" <<'EOF'
  vars:
    ansible_python_interpreter: /usr/bin/python3
    ansible_become: yes
    ansible_become_method: sudo
    ansible_become_user: root
    ansible_ssh_common_args: '-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'
EOF

echo -e "${GREEN}✓ Dynamic inventory generated${NC}"
echo ""

# Run Ansible playbook
echo -e "${YELLOW}Running playbook: ${PLAYBOOK}${NC}"
echo -e "${YELLOW}Options: $@${NC}"
echo ""

ansible-playbook -i "${TEMP_INVENTORY}" "${PLAYBOOK}" "$@"

echo ""
echo -e "${GREEN}✓ Playbook execution complete${NC}"
