#!/bin/bash
#
# Setup Vault with NetBox Secrets
# This script configures Vault on iron with all secrets needed for NetBox deployment
#
# Prerequisites:
#   - Vault installed and unsealed on iron (192.168.1.236)
#   - VAULT_ADDR set to http://127.0.0.1:8200
#   - Authenticated with root token or admin token
#
# Usage:
#   # Run on iron server
#   ssh sixo@192.168.1.236
#   export VAULT_ADDR='http://127.0.0.1:8200'
#   vault login  # Use root token
#   bash setup-vault-netbox-secrets.sh
#

set -e  # Exit on error

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}=== Vault Setup for NetBox Secrets ===${NC}"
echo ""

# Check if Vault is accessible
if ! vault status &>/dev/null; then
    echo -e "${RED}ERROR: Cannot connect to Vault${NC}"
    echo "Please ensure:"
    echo "  1. VAULT_ADDR is set: export VAULT_ADDR='http://127.0.0.1:8200'"
    echo "  2. You are authenticated: vault login"
    exit 1
fi

echo -e "${GREEN}✓ Vault is accessible${NC}"
echo ""

# Step 1: Enable KV v2 secrets engine
echo -e "${BLUE}[1/6] Enabling KV v2 secrets engine...${NC}"
if vault secrets list | grep -q "^kv/"; then
    echo -e "${YELLOW}  KV secrets engine already enabled${NC}"
else
    vault secrets enable -version=2 kv
    echo -e "${GREEN}  ✓ KV v2 secrets engine enabled${NC}"
fi
echo ""

# Step 2: Generate secure random passwords
echo -e "${BLUE}[2/6] Generating secure passwords...${NC}"

# Generate strong random passwords
DB_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)
EMAIL_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)
REDIS_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)
REDIS_CACHE_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)
SECRET_KEY=$(openssl rand -base64 64 | tr -d "=+/" | cut -c1-64)
SUPERUSER_PASSWORD=$(openssl rand -base64 24 | tr -d "=+/" | cut -c1-24)
SUPERUSER_API_TOKEN=$(openssl rand -hex 40)

echo -e "${GREEN}  ✓ Generated 7 secure passwords${NC}"
echo ""

# Step 3: Store NetBox secrets in Vault
echo -e "${BLUE}[3/6] Storing NetBox secrets in Vault...${NC}"

# Store main NetBox configuration
vault kv put kv/netbox/config \
    secret_key="$SECRET_KEY" \
    superuser_email="admin@southwall.local" \
    superuser_name="admin" \
    superuser_password="$SUPERUSER_PASSWORD" \
    superuser_api_token="$SUPERUSER_API_TOKEN"

echo -e "${GREEN}  ✓ Stored NetBox configuration secrets${NC}"

# Store database credentials
vault kv put kv/netbox/database \
    db_host="postgres" \
    db_name="netbox" \
    db_user="netbox" \
    db_password="$DB_PASSWORD"

echo -e "${GREEN}  ✓ Stored database credentials${NC}"

# Store Redis credentials
vault kv put kv/netbox/redis \
    redis_host="redis" \
    redis_database="0" \
    redis_password="$REDIS_PASSWORD"

echo -e "${GREEN}  ✓ Stored Redis credentials${NC}"

# Store Redis cache credentials
vault kv put kv/netbox/redis-cache \
    redis_cache_host="redis-cache" \
    redis_cache_database="1" \
    redis_cache_password="$REDIS_CACHE_PASSWORD"

echo -e "${GREEN}  ✓ Stored Redis cache credentials${NC}"

# Store email configuration
vault kv put kv/netbox/email \
    email_server="localhost" \
    email_port="25" \
    email_username="netbox" \
    email_password="$EMAIL_PASSWORD" \
    email_from="netbox@southwall.local" \
    email_timeout="5" \
    email_use_ssl="false" \
    email_use_tls="false"

echo -e "${GREEN}  ✓ Stored email configuration${NC}"
echo ""

# Step 4: Create policy for NetBox access (read-only for deployment)
echo -e "${BLUE}[4/6] Creating Vault policy for NetBox access...${NC}"

vault policy write netbox-readonly - <<EOF
# Policy for NetBox deployment to read secrets
path "kv/data/netbox/*" {
  capabilities = ["read", "list"]
}

path "kv/metadata/netbox/*" {
  capabilities = ["list"]
}
EOF

echo -e "${GREEN}  ✓ Created netbox-readonly policy${NC}"
echo ""

# Step 5: Create policy for admin access
echo -e "${BLUE}[5/6] Creating Vault policy for admin access...${NC}"

vault policy write admin - <<EOF
# Policy for administrators (full access)
path "kv/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

path "sys/policies/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

path "auth/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}
EOF

echo -e "${GREEN}  ✓ Created admin policy${NC}"
echo ""

# Step 6: Create tokens
echo -e "${BLUE}[6/6] Creating access tokens...${NC}"

# Create token for NetBox deployment (renewable, 720h = 30 days)
NETBOX_TOKEN=$(vault token create -policy=netbox-readonly -ttl=720h -period=720h -format=json | jq -r '.auth.client_token')

echo -e "${GREEN}  ✓ Created NetBox deployment token${NC}"
echo ""

# Summary
echo -e "${GREEN}=== Setup Complete ===${NC}"
echo ""
echo -e "${YELLOW}IMPORTANT: Save these values securely!${NC}"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${BLUE}NetBox Superuser Credentials:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "URL: http://[netbox-host]:8000"
echo "Username: admin"
echo "Password: $SUPERUSER_PASSWORD"
echo "API Token: $SUPERUSER_API_TOKEN"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${BLUE}Vault Token for NetBox Deployment:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Token: $NETBOX_TOKEN"
echo "Policy: netbox-readonly"
echo "TTL: 720h (30 days, auto-renewing)"
echo ""
echo "Set this on your deployment machine:"
echo "  export VAULT_TOKEN='$NETBOX_TOKEN'"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${BLUE}Vault Paths Created:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  kv/netbox/config        - NetBox secret key, superuser"
echo "  kv/netbox/database      - PostgreSQL credentials"
echo "  kv/netbox/redis         - Redis credentials"
echo "  kv/netbox/redis-cache   - Redis cache credentials"
echo "  kv/netbox/email         - Email configuration"
echo ""

# Save summary to file
SUMMARY_FILE="/tmp/vault-netbox-setup-$(date +%Y%m%d-%H%M%S).txt"
cat > "$SUMMARY_FILE" <<SUMMARY
Vault NetBox Setup Summary
Generated: $(date)

NetBox Superuser:
  Username: admin
  Password: $SUPERUSER_PASSWORD
  API Token: $SUPERUSER_API_TOKEN

Vault Token for Deployment:
  Token: $NETBOX_TOKEN
  Policy: netbox-readonly
  TTL: 720h (auto-renewing)

Vault Paths:
  kv/netbox/config
  kv/netbox/database
  kv/netbox/redis
  kv/netbox/redis-cache
  kv/netbox/email

To retrieve secrets:
  vault kv get kv/netbox/config
  vault kv get kv/netbox/database
  # etc...

SUMMARY

echo -e "${GREEN}✓ Summary saved to: $SUMMARY_FILE${NC}"
echo ""
echo -e "${YELLOW}Next Steps:${NC}"
echo "  1. Copy the NetBox deployment token above"
echo "  2. Use the script 'generate-netbox-env.sh' to create netbox.env"
echo "  3. Deploy NetBox with docker-compose"
echo ""
