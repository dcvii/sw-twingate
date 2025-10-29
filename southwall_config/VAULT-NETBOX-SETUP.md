# Vault + NetBox Setup Guide

**Quick Reference** for setting up Vault secrets and deploying NetBox

---

## NetBox Secrets Required

NetBox requires **7 different passwords/secrets** for secure operation:

### 1. **NetBox Configuration**
- `SECRET_KEY` - Django secret key (64 chars)
- `SUPERUSER_NAME` - Admin username (default: admin)
- `SUPERUSER_EMAIL` - Admin email
- `SUPERUSER_PASSWORD` - Admin password for web UI
- `SUPERUSER_API_TOKEN` - Admin API token for programmatic access

### 2. **Database (PostgreSQL)**
- `DB_HOST` - postgres (container name)
- `DB_NAME` - netbox
- `DB_USER` - netbox
- `DB_PASSWORD` - Strong random password

### 3. **Redis (Session Storage)**
- `REDIS_HOST` - redis (container name)
- `REDIS_PASSWORD` - Strong random password

### 4. **Redis Cache**
- `REDIS_CACHE_HOST` - redis-cache (container name)
- `REDIS_CACHE_PASSWORD` - Strong random password

### 5. **Email Configuration** (Optional)
- `EMAIL_PASSWORD` - SMTP password

---

## Step-by-Step Setup

### Step 1: Setup Vault with NetBox Secrets

SSH to iron and run the setup script:

```bash
# SSH to iron (Vault server)
ssh sixo@192.168.1.236

# Set Vault address
export VAULT_ADDR='http://127.0.0.1:8200'

# Login with root token
vault login

# Run the setup script
bash /tmp/setup-vault-netbox-secrets.sh
```

**This script will**:
1. Enable KV v2 secrets engine
2. Generate 7 secure random passwords
3. Store all secrets in Vault at `kv/netbox/*`
4. Create policies (`netbox-readonly`, `admin`)
5. Generate a deployment token
6. Display summary with credentials

**⚠️ IMPORTANT**: Save the output! It contains:
- NetBox superuser password
- NetBox API token
- Vault deployment token

---

### Step 2: Generate NetBox Environment Files

On your deployment machine (where docker-compose runs):

```bash
# Set Vault address (use iron's IP or via Twingate later)
export VAULT_ADDR='http://192.168.1.236:8200'

# Set the deployment token (from Step 1 output)
export VAULT_TOKEN='hvs.CAESXXX...'

# Run the generation script
bash scripts/generate-netbox-env.sh
```

**This script will**:
1. Connect to Vault on iron
2. Retrieve all secrets from `kv/netbox/*`
3. Generate 4 environment files:
   - `env/netbox.env`
   - `env/postgres.env`
   - `env/redis.env`
   - `env/redis-cache.env`

---

### Step 3: Deploy NetBox

```bash
# Start NetBox stack
docker-compose up -d

# Watch initialization logs
docker-compose logs -f netbox

# Wait for "NetBox initialized" message (1-2 minutes)
```

---

### Step 4: Access NetBox

**Web UI**:
- URL: `http://localhost:8000` (or your server IP)
- Username: `admin` (from Vault output)
- Password: (from Vault output - saved in Step 1)

**API Access**:
- Endpoint: `http://localhost:8000/api/`
- Token: (from Vault output - saved in Step 1)

---

## Quick Commands

### Retrieve Secrets from Vault (Manual)

```bash
export VAULT_ADDR='http://192.168.1.236:8200'
vault login  # or set VAULT_TOKEN

# View all NetBox secrets
vault kv list kv/netbox/

# Get specific secret
vault kv get kv/netbox/config
vault kv get kv/netbox/database

# Get just one field
vault kv get -field=superuser_password kv/netbox/config
vault kv get -field=db_password kv/netbox/database
```

### Rotate a Password

```bash
# Generate new password
NEW_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)

# Update in Vault
vault kv patch kv/netbox/database db_password="$NEW_PASSWORD"

# Regenerate env files
bash scripts/generate-netbox-env.sh

# Restart NetBox
docker-compose restart netbox postgres
```

### Create Additional Tokens

```bash
# For another user/service
vault token create -policy=netbox-readonly -ttl=720h -period=720h

# For admin access
vault token create -policy=admin -ttl=168h
```

---

## Vault Paths Structure

```
kv/
└── netbox/
    ├── config              # NetBox secret key, superuser credentials
    ├── database            # PostgreSQL connection details
    ├── redis               # Redis session storage credentials
    ├── redis-cache         # Redis cache credentials
    └── email               # Email/SMTP configuration
```

---

## Security Best Practices

### ✅ DO

- ✅ Use generated random passwords (32+ characters)
- ✅ Store Vault token securely (password manager)
- ✅ Use read-only tokens for deployment (`netbox-readonly` policy)
- ✅ Rotate passwords periodically
- ✅ Backup Vault data directory (`/opt/vault/data`)
- ✅ Keep `.env` files in `.gitignore`
- ✅ Use Twingate for remote Vault access

### ❌ DON'T

- ❌ Commit `env/*.env` files to git
- ❌ Share root token publicly
- ❌ Use weak passwords
- ❌ Expose Vault to public internet without Twingate
- ❌ Use admin token for regular operations

---

## Troubleshooting

### Cannot Connect to Vault

```bash
# Check Vault is running on iron
ssh sixo@192.168.1.236 "vault status"

# Check network connectivity
nc -zv 192.168.1.236 8200

# Verify VAULT_ADDR
echo $VAULT_ADDR

# Verify VAULT_TOKEN
echo $VAULT_TOKEN | cut -c1-10  # Show first 10 chars only
```

### Secrets Not Found

```bash
# List available paths
vault kv list kv/

# Check if netbox paths exist
vault kv list kv/netbox/

# Re-run setup if needed
bash scripts/setup-vault-netbox-secrets.sh
```

### NetBox Won't Start

```bash
# Check environment files exist
ls -la env/

# Verify file permissions
chmod 600 env/*.env

# Check docker-compose logs
docker-compose logs netbox postgres redis

# Regenerate env files
bash scripts/generate-netbox-env.sh
docker-compose down
docker-compose up -d
```

---

## Files Created

### On Iron (Vault Server)
- `/tmp/setup-vault-netbox-secrets.sh` - Initial Vault setup script
- `/tmp/vault-netbox-setup-YYYYMMDD-HHMMSS.txt` - Setup summary

### On Deployment Machine
- `scripts/setup-vault-netbox-secrets.sh` - Vault setup script
- `scripts/generate-netbox-env.sh` - Environment generation script
- `env/netbox.env` - Generated NetBox configuration
- `env/postgres.env` - Generated PostgreSQL configuration
- `env/redis.env` - Generated Redis configuration
- `env/redis-cache.env` - Generated Redis cache configuration

---

## Next Steps After NetBox is Running

1. **Configure NetBox**:
   - Add sites, racks, devices
   - Import IP addresses
   - Set up DCIM structure

2. **Integrate with Ansible**:
   - Store NetBox API token in Vault
   - Use `southwall_control/netbox/scripts/netbox_client.py`
   - Sync inventory automatically

3. **Deploy Twingate**:
   - Install connector on gold
   - Create resource for NetBox: `southwall-netbox-8000`
   - Create resource for Vault: `iron-vault-8200`
   - Remote access via Twingate only

4. **Store Additional Secrets**:
   - Ansible sudo passwords: `kv/ansible/hosts`
   - SSH keys: `kv/ssh/keys`
   - API tokens: `kv/api-tokens/*`

---

## Reference

- **Vault on iron**: http://192.168.1.236:8200
- **Vault UI**: http://192.168.1.236:8200/ui
- **NetBox** (after deployment): http://localhost:8000
- **NetBox API**: http://localhost:8000/api/

---

**Created**: 2025-10-28
**For**: Southwall Homelab Infrastructure
**Vault Version**: 1.21.0
**NetBox**: Latest (via docker-compose)
