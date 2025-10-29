#!/bin/bash
#
# Generate NetBox Environment File from Vault
# This script retrieves secrets from Vault and creates netbox.env for docker-compose
#
# Prerequisites:
#   - Vault accessible from deployment machine
#   - VAULT_ADDR set (can be remote via Twingate)
#   - VAULT_TOKEN set (netbox-readonly token)
#
# Usage:
#   export VAULT_ADDR='http://192.168.1.236:8200'  # Or via Twingate
#   export VAULT_TOKEN='hvs.CAESXXX...'  # Token from setup script
#   bash generate-netbox-env.sh
#

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}=== Generate NetBox Environment from Vault ===${NC}"
echo ""

# Check prerequisites
if [ -z "$VAULT_ADDR" ]; then
    echo -e "${RED}ERROR: VAULT_ADDR not set${NC}"
    echo "Set it with: export VAULT_ADDR='http://192.168.1.236:8200'"
    exit 1
fi

if [ -z "$VAULT_TOKEN" ]; then
    echo -e "${RED}ERROR: VAULT_TOKEN not set${NC}"
    echo "Set it with: export VAULT_TOKEN='hvs.YOUR_TOKEN_HERE'"
    exit 1
fi

# Test Vault connection
echo -e "${BLUE}Testing Vault connection...${NC}"
if ! vault status &>/dev/null; then
    echo -e "${RED}ERROR: Cannot connect to Vault at $VAULT_ADDR${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Connected to Vault${NC}"
echo ""

# Retrieve secrets from Vault
echo -e "${BLUE}Retrieving secrets from Vault...${NC}"

# Get config secrets
SECRET_KEY=$(vault kv get -field=secret_key kv/netbox/config)
SUPERUSER_EMAIL=$(vault kv get -field=superuser_email kv/netbox/config)
SUPERUSER_NAME=$(vault kv get -field=superuser_name kv/netbox/config)
SUPERUSER_PASSWORD=$(vault kv get -field=superuser_password kv/netbox/config)
SUPERUSER_API_TOKEN=$(vault kv get -field=superuser_api_token kv/netbox/config)

echo -e "${GREEN}  ✓ Retrieved config secrets${NC}"

# Get database secrets
DB_HOST=$(vault kv get -field=db_host kv/netbox/database)
DB_NAME=$(vault kv get -field=db_name kv/netbox/database)
DB_USER=$(vault kv get -field=db_user kv/netbox/database)
DB_PASSWORD=$(vault kv get -field=db_password kv/netbox/database)

echo -e "${GREEN}  ✓ Retrieved database secrets${NC}"

# Get Redis secrets
REDIS_HOST=$(vault kv get -field=redis_host kv/netbox/redis)
REDIS_DATABASE=$(vault kv get -field=redis_database kv/netbox/redis)
REDIS_PASSWORD=$(vault kv get -field=redis_password kv/netbox/redis)

echo -e "${GREEN}  ✓ Retrieved Redis secrets${NC}"

# Get Redis cache secrets
REDIS_CACHE_HOST=$(vault kv get -field=redis_cache_host kv/netbox/redis-cache)
REDIS_CACHE_DATABASE=$(vault kv get -field=redis_cache_database kv/netbox/redis-cache)
REDIS_CACHE_PASSWORD=$(vault kv get -field=redis_cache_password kv/netbox/redis-cache)

echo -e "${GREEN}  ✓ Retrieved Redis cache secrets${NC}"

# Get email secrets
EMAIL_SERVER=$(vault kv get -field=email_server kv/netbox/email)
EMAIL_PORT=$(vault kv get -field=email_port kv/netbox/email)
EMAIL_USERNAME=$(vault kv get -field=email_username kv/netbox/email)
EMAIL_PASSWORD=$(vault kv get -field=email_password kv/netbox/email)
EMAIL_FROM=$(vault kv get -field=email_from kv/netbox/email)
EMAIL_TIMEOUT=$(vault kv get -field=email_timeout kv/netbox/email)
EMAIL_USE_SSL=$(vault kv get -field=email_use_ssl kv/netbox/email)
EMAIL_USE_TLS=$(vault kv get -field=email_use_tls kv/netbox/email)

echo -e "${GREEN}  ✓ Retrieved email secrets${NC}"
echo ""

# Generate netbox.env file
ENV_FILE="env/netbox.env"

echo -e "${BLUE}Generating $ENV_FILE...${NC}"

cat > "$ENV_FILE" <<EOF
# NetBox Environment Configuration
# Generated from Vault: $(date)
# DO NOT commit this file to git!

# CORS
CORS_ORIGIN_ALLOW_ALL=True

# Database Configuration
DB_HOST=$DB_HOST
DB_NAME=$DB_NAME
DB_PASSWORD=$DB_PASSWORD
DB_USER=$DB_USER
DB_WAIT_DEBUG=1

# Email Configuration
EMAIL_FROM=$EMAIL_FROM
EMAIL_PASSWORD=$EMAIL_PASSWORD
EMAIL_PORT=$EMAIL_PORT
EMAIL_SERVER=$EMAIL_SERVER
EMAIL_TIMEOUT=$EMAIL_TIMEOUT
EMAIL_USERNAME=$EMAIL_USERNAME
EMAIL_USE_SSL=$EMAIL_USE_SSL
EMAIL_USE_TLS=$EMAIL_USE_TLS

# Login Configuration
LOGIN_REQUIRED=false

# Media
MEDIA_ROOT=/opt/netbox/netbox/media

# Metrics
METRICS_ENABLED=true

# Redis Cache Configuration
REDIS_CACHE_DATABASE=$REDIS_CACHE_DATABASE
REDIS_CACHE_HOST=$REDIS_CACHE_HOST
REDIS_CACHE_INSECURE_SKIP_TLS_VERIFY=false
REDIS_CACHE_PASSWORD=$REDIS_CACHE_PASSWORD
REDIS_CACHE_SSL=false

# Redis Configuration
REDIS_DATABASE=$REDIS_DATABASE
REDIS_HOST=$REDIS_HOST
REDIS_INSECURE_SKIP_TLS_VERIFY=false
REDIS_PASSWORD=$REDIS_PASSWORD
REDIS_SSL=false

# Security
SECRET_KEY=$SECRET_KEY

# Superuser Configuration
SKIP_SUPERUSER=false
SUPERUSER_API_TOKEN=$SUPERUSER_API_TOKEN
SUPERUSER_EMAIL=$SUPERUSER_EMAIL
SUPERUSER_NAME=$SUPERUSER_NAME
SUPERUSER_PASSWORD=$SUPERUSER_PASSWORD

# Webhooks
WEBHOOKS_ENABLED=true
EOF

chmod 600 "$ENV_FILE"
echo -e "${GREEN}✓ Generated $ENV_FILE (permissions: 600)${NC}"
echo ""

# Also generate postgres.env, redis.env, redis-cache.env
echo -e "${BLUE}Generating additional environment files...${NC}"

# PostgreSQL
cat > "env/postgres.env" <<EOF
POSTGRES_DB=$DB_NAME
POSTGRES_USER=$DB_USER
POSTGRES_PASSWORD=$DB_PASSWORD
EOF
chmod 600 "env/postgres.env"
echo -e "${GREEN}  ✓ Generated env/postgres.env${NC}"

# Redis
cat > "env/redis.env" <<EOF
REDIS_PASSWORD=$REDIS_PASSWORD
EOF
chmod 600 "env/redis.env"
echo -e "${GREEN}  ✓ Generated env/redis.env${NC}"

# Redis cache
cat > "env/redis-cache.env" <<EOF
REDIS_PASSWORD=$REDIS_CACHE_PASSWORD
EOF
chmod 600 "env/redis-cache.env"
echo -e "${GREEN}  ✓ Generated env/redis-cache.env${NC}"
echo ""

echo -e "${GREEN}=== Environment Files Ready ===${NC}"
echo ""
echo -e "${YELLOW}Files created:${NC}"
echo "  ✓ env/netbox.env"
echo "  ✓ env/postgres.env"
echo "  ✓ env/redis.env"
echo "  ✓ env/redis-cache.env"
echo ""
echo -e "${YELLOW}NetBox Superuser Login:${NC}"
echo "  URL: http://localhost:8000 (or your NetBox host)"
echo "  Username: $SUPERUSER_NAME"
echo "  Password: $SUPERUSER_PASSWORD"
echo "  API Token: $SUPERUSER_API_TOKEN"
echo ""
echo -e "${YELLOW}Next Steps:${NC}"
echo "  1. Review the generated env files"
echo "  2. Start NetBox:"
echo "     docker-compose up -d"
echo "  3. Wait for initialization (check logs):"
echo "     docker-compose logs -f netbox"
echo "  4. Access NetBox at http://localhost:8000"
echo ""
