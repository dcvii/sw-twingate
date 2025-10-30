#!/bin/bash
#
# Deploy NetBox on Gold Server
#
# This script automates the complete NetBox deployment process:
# 1. Verifies prerequisites (Docker, Vault connectivity)
# 2. Retrieves secrets from Vault on iron
# 3. Generates environment files
# 4. Deploys NetBox via docker-compose
# 5. Waits for initialization
# 6. Verifies deployment
#
# Prerequisites:
#   - Docker and docker-compose installed on gold
#   - Vault running on iron (192.168.1.236:8200)
#   - NetBox secrets already configured in Vault
#   - Network connectivity to iron
#
# Usage on GOLD:
#   1. Copy this script to gold: scp scripts/deploy-netbox-on-gold.sh sixo@192.168.1.178:/tmp/
#   2. Copy southwall_config to gold: scp -r southwall_config sixo@192.168.1.178:~/
#   3. SSH to gold: ssh sixo@192.168.1.178
#   4. Run: bash /tmp/deploy-netbox-on-gold.sh
#

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Configuration
VAULT_ADDR='http://192.168.1.236:8200'
NETBOX_DIR="$HOME/southwall_config"
SCRIPT_DIR="$NETBOX_DIR/scripts"
ENV_DIR="$NETBOX_DIR/env"

echo -e "${GREEN}╔═══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║         NetBox Deployment on Gold Server                      ║${NC}"
echo -e "${GREEN}║         Twingate Southwall Project                            ║${NC}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to wait for service
wait_for_service() {
    local service_name=$1
    local max_wait=$2
    local check_command=$3

    echo -e "${BLUE}Waiting for $service_name to be ready (max ${max_wait}s)...${NC}"

    local elapsed=0
    while [ $elapsed -lt $max_wait ]; do
        if eval "$check_command" &>/dev/null; then
            echo -e "${GREEN}✓ $service_name is ready${NC}"
            return 0
        fi
        sleep 5
        elapsed=$((elapsed + 5))
        echo -n "."
    done

    echo -e "${RED}✗ $service_name failed to start within ${max_wait}s${NC}"
    return 1
}

echo -e "${BLUE}=== Step 1: Prerequisites Check ===${NC}"
echo ""

# Check if running on gold
HOSTNAME=$(hostname)
echo -e "Current hostname: ${YELLOW}$HOSTNAME${NC}"

# Check Docker
echo -n "Checking Docker... "
if command_exists docker; then
    DOCKER_VERSION=$(docker --version | awk '{print $3}' | tr -d ',')
    echo -e "${GREEN}✓ Found (v$DOCKER_VERSION)${NC}"
else
    echo -e "${RED}✗ Docker not found${NC}"
    echo "Install Docker: https://docs.docker.com/engine/install/ubuntu/"
    exit 1
fi

# Check docker-compose
echo -n "Checking docker-compose... "
if command_exists docker-compose; then
    COMPOSE_VERSION=$(docker-compose --version | awk '{print $4}' | tr -d ',v')
    echo -e "${GREEN}✓ Found (v$COMPOSE_VERSION)${NC}"
elif docker compose version &>/dev/null; then
    COMPOSE_VERSION=$(docker compose version --short)
    echo -e "${GREEN}✓ Found (Docker Compose plugin v$COMPOSE_VERSION)${NC}"
    # Create alias for docker-compose
    shopt -s expand_aliases
    alias docker-compose='docker compose'
else
    echo -e "${RED}✗ docker-compose not found${NC}"
    echo "Install: sudo apt-get install docker-compose"
    exit 1
fi

# Check Vault CLI
echo -n "Checking Vault CLI... "
if command_exists vault; then
    VAULT_VERSION=$(vault version | head -1 | awk '{print $2}' | tr -d 'v')
    echo -e "${GREEN}✓ Found (v$VAULT_VERSION)${NC}"
else
    echo -e "${YELLOW}⚠ Vault CLI not found, installing...${NC}"
    curl -fsSL https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
    echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
    sudo apt-get update && sudo apt-get install -y vault
    echo -e "${GREEN}✓ Vault CLI installed${NC}"
fi

# Check network connectivity to iron
echo -n "Checking connectivity to iron (Vault server)... "
if nc -zv 192.168.1.236 8200 &>/dev/null; then
    echo -e "${GREEN}✓ Can reach iron:8200${NC}"
else
    echo -e "${RED}✗ Cannot reach iron:8200${NC}"
    echo "Ensure iron is running and accessible"
    exit 1
fi

# Check NetBox directory
echo -n "Checking NetBox directory... "
if [ -d "$NETBOX_DIR" ]; then
    echo -e "${GREEN}✓ Found at $NETBOX_DIR${NC}"
else
    echo -e "${RED}✗ NetBox directory not found at $NETBOX_DIR${NC}"
    echo "Expected directory structure:"
    echo "  ~/southwall_config/"
    echo "  ~/southwall_config/docker-compose.yml"
    echo "  ~/southwall_config/scripts/"
    echo "  ~/southwall_config/env/"
    exit 1
fi

echo ""
echo -e "${BLUE}=== Step 2: Vault Connection ===${NC}"
echo ""

export VAULT_ADDR="$VAULT_ADDR"

# Test Vault connection
echo -n "Testing Vault connection... "
if vault status &>/dev/null; then
    echo -e "${GREEN}✓ Connected to Vault${NC}"
    vault status | grep -E "(Sealed|Version)" | sed 's/^/  /'
else
    echo -e "${RED}✗ Cannot connect to Vault at $VAULT_ADDR${NC}"
    exit 1
fi

# Get Vault token (prompt user)
echo ""
echo -e "${YELLOW}You need a Vault token to retrieve NetBox secrets.${NC}"
echo -e "${YELLOW}Options:${NC}"
echo "  1. Use the deployment token from Vault setup"
echo "  2. Login with root token (vault login)"
echo ""
read -p "Do you have a VAULT_TOKEN? (y/n): " has_token

if [[ "$has_token" == "y" || "$has_token" == "Y" ]]; then
    read -sp "Enter VAULT_TOKEN: " VAULT_TOKEN
    echo ""
    export VAULT_TOKEN
else
    echo -e "${BLUE}Logging in to Vault...${NC}"
    vault login
fi

# Verify token works
echo -n "Verifying Vault token... "
if vault token lookup &>/dev/null; then
    echo -e "${GREEN}✓ Token valid${NC}"
    TOKEN_POLICIES=$(vault token lookup -format=json | grep -o '"policies":\[.*\]' | head -1)
    echo -e "  Token policies: ${YELLOW}$TOKEN_POLICIES${NC}"
else
    echo -e "${RED}✗ Token invalid${NC}"
    exit 1
fi

# Check if NetBox secrets exist
echo -n "Checking NetBox secrets in Vault... "
if vault kv list kv/netbox/ &>/dev/null; then
    echo -e "${GREEN}✓ NetBox secrets found${NC}"
    vault kv list kv/netbox/ | sed 's/^/  /'
else
    echo -e "${RED}✗ NetBox secrets not found in Vault${NC}"
    echo "Run setup script first: bash /tmp/setup-vault-netbox-secrets.sh"
    exit 1
fi

echo ""
echo -e "${BLUE}=== Step 3: Generate Environment Files ===${NC}"
echo ""

cd "$NETBOX_DIR"

# Run generate script
if [ -f "$SCRIPT_DIR/generate-netbox-env.sh" ]; then
    echo -e "${BLUE}Running environment generation script...${NC}"
    bash "$SCRIPT_DIR/generate-netbox-env.sh"
else
    echo -e "${RED}✗ generate-netbox-env.sh not found${NC}"
    exit 1
fi

# Verify environment files were created
echo ""
echo -n "Verifying environment files... "
REQUIRED_FILES=("env/netbox.env" "env/postgres.env" "env/redis.env" "env/redis-cache.env")
ALL_EXIST=true

for file in "${REQUIRED_FILES[@]}"; do
    if [ ! -f "$file" ]; then
        echo -e "${RED}✗ Missing $file${NC}"
        ALL_EXIST=false
    fi
done

if [ "$ALL_EXIST" = true ]; then
    echo -e "${GREEN}✓ All environment files created${NC}"
    ls -lh env/*.env | sed 's/^/  /'
else
    echo -e "${RED}✗ Some environment files missing${NC}"
    exit 1
fi

echo ""
echo -e "${BLUE}=== Step 4: Deploy NetBox Stack ===${NC}"
echo ""

# Pull images first
echo -e "${BLUE}Pulling Docker images...${NC}"
docker-compose pull

# Stop any existing NetBox containers
if docker-compose ps | grep -q netbox; then
    echo -e "${YELLOW}Stopping existing NetBox containers...${NC}"
    docker-compose down
fi

# Start NetBox stack
echo -e "${BLUE}Starting NetBox stack...${NC}"
docker-compose up -d

echo ""
echo -e "${BLUE}=== Step 5: Waiting for Initialization ===${NC}"
echo ""

# Wait for PostgreSQL
wait_for_service "PostgreSQL" 60 "docker-compose exec -T postgres pg_isready -U netbox"

# Wait for Redis
wait_for_service "Redis" 30 "docker-compose exec -T redis redis-cli ping"

# Wait for Redis Cache
wait_for_service "Redis Cache" 30 "docker-compose exec -T redis-cache redis-cli ping"

# Wait for NetBox (takes longer - migrations, superuser creation)
echo -e "${BLUE}Waiting for NetBox to initialize (this may take 2-3 minutes)...${NC}"
echo -e "${YELLOW}Watching logs for completion signal...${NC}"
echo ""

# Follow logs until we see superuser creation or timeout
timeout 180s docker-compose logs -f netbox | grep -m 1 "Superuser created" || true

echo ""
wait_for_service "NetBox API" 60 "curl -f http://localhost:8000/api/"

echo ""
echo -e "${BLUE}=== Step 6: Verify Deployment ===${NC}"
echo ""

# Get container status
echo -e "${BLUE}Container Status:${NC}"
docker-compose ps

echo ""

# Check NetBox health
echo -e "${BLUE}NetBox Health Check:${NC}"
if curl -s http://localhost:8000/api/ | grep -q "netbox"; then
    echo -e "${GREEN}✓ NetBox API responding${NC}"
    API_VERSION=$(curl -s http://localhost:8000/api/ | grep -o '"api-version":"[^"]*"' | cut -d'"' -f4)
    echo -e "  API Version: ${YELLOW}$API_VERSION${NC}"
else
    echo -e "${RED}✗ NetBox API not responding${NC}"
fi

echo ""
echo -e "${GREEN}╔═══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║                  NetBox Deployment Complete!                  ║${NC}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Get credentials from environment file
SUPERUSER_NAME=$(grep SUPERUSER_NAME= env/netbox.env | cut -d= -f2)
SUPERUSER_PASSWORD=$(grep SUPERUSER_PASSWORD= env/netbox.env | cut -d= -f2)
SUPERUSER_API_TOKEN=$(grep SUPERUSER_API_TOKEN= env/netbox.env | cut -d= -f2)

# Display access information
echo -e "${YELLOW}═══ Access Information ═══${NC}"
echo ""
echo -e "${BLUE}Web Interface:${NC}"
echo -e "  URL: ${GREEN}http://192.168.1.178:8000${NC}"
echo -e "  URL: ${GREEN}http://$(hostname -I | awk '{print $1}'):8000${NC}"
echo -e "  Username: ${YELLOW}$SUPERUSER_NAME${NC}"
echo -e "  Password: ${YELLOW}$SUPERUSER_PASSWORD${NC}"
echo ""
echo -e "${BLUE}API Access:${NC}"
echo -e "  Endpoint: ${GREEN}http://192.168.1.178:8000/api/${NC}"
echo -e "  Token: ${YELLOW}$SUPERUSER_API_TOKEN${NC}"
echo ""
echo -e "${BLUE}Example API Request:${NC}"
cat <<EOF
  curl -H "Authorization: Token $SUPERUSER_API_TOKEN" \\
       http://192.168.1.178:8000/api/
EOF
echo ""
echo ""
echo -e "${YELLOW}═══ Useful Commands ═══${NC}"
echo ""
echo "View logs:"
echo "  docker-compose logs -f netbox"
echo ""
echo "Restart NetBox:"
echo "  docker-compose restart netbox"
echo ""
echo "Stop NetBox:"
echo "  docker-compose down"
echo ""
echo "Update NetBox:"
echo "  docker-compose pull"
echo "  docker-compose up -d"
echo ""
echo -e "${YELLOW}═══ Next Steps ═══${NC}"
echo ""
echo "1. Access NetBox web UI and verify login works"
echo "2. Configure NetBox:"
echo "   - Add sites, racks, device types"
echo "   - Import your device inventory"
echo "   - Configure IP address management"
echo ""
echo "3. Integrate with Ansible:"
echo "   - Store API token in Vault"
echo "   - Configure southwall_control/netbox/config.yaml"
echo "   - Test NetBox API client"
echo ""
echo "4. Deploy Twingate (next phase):"
echo "   - Create Twingate resource: southwall-netbox-8000"
echo "   - Restrict access to authorized users"
echo "   - Enable secure remote access"
echo ""
echo -e "${GREEN}Deployment complete at $(date)${NC}"
echo ""
