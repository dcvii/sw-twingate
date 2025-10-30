# NetBox Deployment Guide - Ready to Execute

**Status**: ✅ All prerequisites met - Ready for deployment
**Target Server**: gold (192.168.1.178)
**Date**: 2025-10-29

---

## Pre-Deployment Status Check

### ✅ Prerequisites Confirmed

1. **Vault Operational on iron**
   - ✅ Vault 1.21.0 running and unsealed
   - ✅ Listening on 192.168.1.236:8200
   - ✅ NetBox secrets configured in Vault:
     - `kv/netbox/config` (SECRET_KEY, superuser credentials)
     - `kv/netbox/database` (PostgreSQL credentials)
     - `kv/netbox/redis` (Redis credentials)
     - `kv/netbox/redis-cache` (Redis cache credentials)
     - `kv/netbox/email` (Email configuration)

2. **Gold Server Ready**
   - ✅ Target: 192.168.1.178 (most powerful server)
   - ✅ Hardware: i7-1165G7, 32GB RAM, 938GB disk
   - ✅ OS: Ubuntu 24.04 LTS
   - ✅ SSH access: sixo@192.168.1.178
   - ✅ Network: Stable connectivity to iron

3. **Deployment Files Ready**
   - ✅ `docker-compose.yml` - NetBox stack definition
   - ✅ `scripts/deploy-netbox-on-gold.sh` - Automated deployment script
   - ✅ `scripts/generate-netbox-env.sh` - Environment file generator
   - ✅ `env/netbox.env.example` - Configuration template

---

## Deployment Process

### Option A: Automated Deployment (Recommended)

This single script handles everything automatically.

#### Step 1: Transfer Files to Gold

From your control machine:

```bash
# From TWINGATE/southwall directory
cd /Users/mdcb/devcode/TWINGATE/southwall

# Copy entire southwall_config directory to gold
scp -r southwall_config sixo@192.168.1.178:~/

# Copy deployment script to /tmp for easy access
scp southwall_config/scripts/deploy-netbox-on-gold.sh sixo@192.168.1.178:/tmp/
```

#### Step 2: SSH to Gold

```bash
ssh sixo@192.168.1.178
```

#### Step 3: Run Deployment Script

```bash
# Make script executable (if needed)
chmod +x /tmp/deploy-netbox-on-gold.sh

# Run deployment
bash /tmp/deploy-netbox-on-gold.sh
```

**The script will**:
1. ✓ Check prerequisites (Docker, Vault CLI, connectivity)
2. ✓ Connect to Vault on iron
3. ✓ Retrieve all NetBox secrets from Vault
4. ✓ Generate 4 environment files (netbox, postgres, redis, redis-cache)
5. ✓ Pull NetBox Docker images
6. ✓ Start NetBox stack (postgres, redis, redis-cache, netbox)
7. ✓ Wait for initialization (migrations, superuser creation)
8. ✓ Verify deployment health
9. ✓ Display access credentials

**Estimated Time**: 5-10 minutes (mostly Docker image pulling and initialization)

---

### Option B: Manual Deployment (Step-by-Step)

If you prefer to see each step explicitly:

#### Step 1: Prepare Gold Server

```bash
# SSH to gold
ssh sixo@192.168.1.178

# Verify Docker is installed
docker --version
docker-compose --version

# If Docker not installed:
# curl -fsSL https://get.docker.com | sudo bash
# sudo usermod -aG docker $USER
# logout and login again

# Create workspace
mkdir -p ~/netbox-deploy
cd ~/netbox-deploy
```

#### Step 2: Transfer NetBox Configuration

From control machine:
```bash
# Transfer southwall_config
scp -r southwall_config/* sixo@192.168.1.178:~/netbox-deploy/
```

#### Step 3: Install Vault CLI on Gold (if not present)

```bash
# On gold
curl -fsSL https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt-get update && sudo apt-get install -y vault
```

#### Step 4: Connect to Vault and Generate Environment Files

```bash
# On gold
cd ~/netbox-deploy

# Set Vault address
export VAULT_ADDR='http://192.168.1.236:8200'

# Login to Vault (use deployment token or root token)
vault login

# Generate environment files
bash scripts/generate-netbox-env.sh
```

**You should see**:
```
✓ Retrieved config secrets
✓ Retrieved database secrets
✓ Retrieved Redis secrets
✓ Retrieved Redis cache secrets
✓ Retrieved email secrets

Files created:
  ✓ env/netbox.env
  ✓ env/postgres.env
  ✓ env/redis.env
  ✓ env/redis-cache.env
```

#### Step 5: Deploy NetBox

```bash
# On gold, in ~/netbox-deploy
docker-compose up -d
```

#### Step 6: Watch Initialization

```bash
# Follow logs
docker-compose logs -f netbox

# Wait for message like:
# "Superuser created successfully"
# "NetBox initialization complete"
```

#### Step 7: Verify Deployment

```bash
# Check container status
docker-compose ps

# Test API
curl http://localhost:8000/api/

# Get credentials
grep SUPERUSER_ env/netbox.env
```

---

## Expected Output

When successful, you'll see:

```
╔═══════════════════════════════════════════════════════════════╗
║                  NetBox Deployment Complete!                  ║
╚═══════════════════════════════════════════════════════════════╝

═══ Access Information ═══

Web Interface:
  URL: http://192.168.1.178:8000
  Username: admin
  Password: [your-generated-password]

API Access:
  Endpoint: http://192.168.1.178:8000/api/
  Token: [your-generated-token]
```

---

## Post-Deployment Verification

### 1. Web UI Access

From any machine on your network:
1. Open browser to: `http://192.168.1.178:8000`
2. Login with credentials from output
3. Verify you see NetBox dashboard

### 2. API Access Test

```bash
# Replace TOKEN with your actual token from output
curl -H "Authorization: Token YOUR_TOKEN_HERE" \
     http://192.168.1.178:8000/api/

# Should return JSON with API version and endpoints
```

### 3. Check Container Health

```bash
# On gold
docker-compose ps

# All containers should show "Up" status:
# - netbox
# - netbox-worker
# - netbox-housekeeping
# - postgres
# - redis
# - redis-cache
```

---

## Troubleshooting

### Issue: Cannot connect to Vault

```bash
# Test connectivity from gold to iron
nc -zv 192.168.1.236 8200

# SSH to iron and check Vault status
ssh sixo@192.168.1.236 "vault status"

# Verify Vault is unsealed
# If sealed, unseal with 3 keys:
# vault operator unseal [key1]
# vault operator unseal [key2]
# vault operator unseal [key3]
```

### Issue: Docker not installed on gold

```bash
# Install Docker
curl -fsSL https://get.docker.com | sudo bash

# Add user to docker group
sudo usermod -aG docker sixo

# Logout and login again for group to take effect
exit
ssh sixo@192.168.1.178
```

### Issue: Environment files not generated

```bash
# Verify Vault token is valid
vault token lookup

# Verify secrets exist in Vault
vault kv list kv/netbox/

# If secrets missing, run setup on iron:
# ssh sixo@192.168.1.236
# vault login
# bash /tmp/setup-vault-netbox-secrets.sh
```

### Issue: NetBox container won't start

```bash
# Check logs
docker-compose logs netbox postgres redis

# Common issues:
# - Database not ready: wait 30s and check again
# - Invalid environment: regenerate env files
# - Port 8000 in use: stop conflicting service

# Restart clean
docker-compose down
docker-compose up -d
```

---

## Security Notes

### Current Security Posture

**Before Twingate Deployment**:
- ⚠️ NetBox accessible on local network (192.168.1.0/24)
- ⚠️ Port 8000 open to any machine on network
- ✅ Environment files secured (600 permissions)
- ✅ Secrets stored in Vault (not in files)
- ✅ PostgreSQL within Docker network only

**After Twingate Deployment (Next Phase)**:
- ✅ NetBox only accessible via Twingate
- ✅ Per-user access control
- ✅ MFA enforcement
- ✅ Zero trust access
- ✅ Complete audit trail

### Immediate Security Actions

1. **Firewall Rules** (if NetBox needs external protection before Twingate):
   ```bash
   # On gold - restrict NetBox to local network only
   sudo ufw allow from 192.168.1.0/24 to any port 8000 proto tcp
   sudo ufw deny 8000/tcp
   ```

2. **Environment File Protection**:
   ```bash
   # Verify permissions
   ls -la ~/netbox-deploy/env/
   # Should be: -rw------- (600)
   ```

3. **Save Credentials Securely**:
   - Store superuser password in password manager
   - Store API token in Vault: `vault kv put kv/api-tokens/netbox token="..."`
   - Do NOT commit env files to git (already in .gitignore)

---

## What's Deployed

### Container Stack

| Container | Purpose | Port | Dependencies |
|-----------|---------|------|--------------|
| postgres | PostgreSQL 17 database | 5432 (internal) | None |
| redis | Session storage | 6379 (internal) | None |
| redis-cache | Cache storage | 6379 (internal) | None |
| netbox | Main NetBox application | 8000 → 8080 | postgres, redis, redis-cache |
| netbox-worker | Background tasks (RQ worker) | N/A | postgres, redis, netbox |
| netbox-housekeeping | Cleanup tasks | N/A | postgres, redis, netbox |

### Volumes

- `netbox-media-files` - User-uploaded media (images, files)
- `netbox-static-files` - Static assets (CSS, JS, fonts)
- `netbox-postgres-data` - PostgreSQL database files
- `netbox-redis-data` - Redis session data

### Networks

- `default` - Internal Docker network for all containers

---

## Next Steps After Successful Deployment

### Immediate (First Hour)

1. **Login and Explore**
   - Access web UI
   - Review default settings
   - Familiarize with interface

2. **Initial Configuration**
   - Settings → System → Site name/URL
   - Settings → Authentication (consider enabling 2FA)
   - Settings → API → Review token settings

3. **Import Initial Data**
   - Add your first site (Room 132)
   - Add rack layout
   - Add device types (brass, iron, gold)
   - Add devices with IPs

### Short Term (This Week)

4. **Integrate with Ansible**
   - Configure `southwall_control/netbox/config.yaml` with API details
   - Test NetBox client: `python southwall_control/netbox/scripts/netbox_client.py`
   - Sync hardware inventory from Ansible facts

5. **Security Remediation** (Priority 1)
   - Execute firewall rules on brass (close RDP, Samba)
   - Execute firewall rules on gold (close PostgreSQL)
   - Verify with: `ansible -i southwall_config/ansible/inventory/hosts.yml all -b -m shell -a "ufw status"`

6. **Deploy Twingate** (Priority 2)
   - Generate connector tokens from southwall.twingate.com
   - Install Twingate connector on gold (native systemd)
   - Create Twingate resources:
     - `southwall-netbox-8000` → 192.168.1.178:8000
     - `iron-vault-8200` → 192.168.1.236:8200
   - Configure access policies
   - Test access via Twingate client

### Long Term (This Month)

7. **Comprehensive Infrastructure Documentation**
   - Complete device inventory in NetBox
   - Document all IP allocations
   - Map network topology
   - Create circuit records
   - Document cable connections

8. **Automation Integration**
   - Store all service credentials in Vault
   - Create Ansible playbooks that read from NetBox
   - Automate inventory sync (NetBox ← Ansible facts)
   - Set up NetBox webhooks for change notifications

---

## Reference

### Connection Details

| Component | Address | Purpose |
|-----------|---------|---------|
| iron (Vault) | 192.168.1.236:8200 | Secrets management |
| gold (NetBox) | 192.168.1.178:8000 | IPAM/DCIM |
| brass | 192.168.1.30 | Desktop services |

### Documentation Files

- `VAULT-NETBOX-SETUP.md` - Vault + NetBox integration guide
- `STATUS-REPORT-2025-10-28.md` - Comprehensive session report
- `inventory/room132-servers.md` - Server specifications
- `security/URGENT-security-remediation-plan.md` - Security fixes
- `docs/iron-vault-setup-guide.md` - Vault installation guide

### Useful Commands

```bash
# On gold - manage NetBox
cd ~/netbox-deploy  # or ~/southwall_config
docker-compose ps                    # Container status
docker-compose logs -f netbox        # Watch logs
docker-compose restart netbox        # Restart NetBox
docker-compose down                  # Stop all containers
docker-compose up -d                 # Start all containers

# Backup NetBox database
docker-compose exec -T postgres pg_dump -U netbox netbox > netbox-backup-$(date +%Y%m%d).sql

# Restore NetBox database
docker-compose exec -T postgres psql -U netbox netbox < netbox-backup-20251029.sql
```

---

## Ready to Deploy?

### Quick Pre-Flight Checklist

- [ ] SSH access to gold confirmed: `ssh sixo@192.168.1.178`
- [ ] Vault accessible from gold: `nc -zv 192.168.1.236 8200`
- [ ] Vault token or root access available
- [ ] southwall_config directory copied to gold
- [ ] deploy-netbox-on-gold.sh script ready

### Execute Deployment

**When you're ready, run these commands:**

```bash
# From your control machine
cd /Users/mdcb/devcode/TWINGATE/southwall
scp -r southwall_config sixo@192.168.1.178:~/
scp southwall_config/scripts/deploy-netbox-on-gold.sh sixo@192.168.1.178:/tmp/

# SSH to gold
ssh sixo@192.168.1.178

# Run deployment
bash /tmp/deploy-netbox-on-gold.sh
```

**Sit back and watch the automated deployment!** ☕

The script will guide you through each step and provide clear status updates.

---

**Created**: 2025-10-29
**For**: Twingate Southwall - Room 132 Infrastructure
**Status**: ✅ Ready for immediate deployment
**Estimated Time**: 5-10 minutes
