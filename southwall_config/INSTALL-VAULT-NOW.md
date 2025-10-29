# Install Vault on Iron - Quick Start

**Status**: Ready to execute
**Server**: iron (192.168.1.236)
**Time Required**: ~5-10 minutes
**Script Location**: `/tmp/install-vault-iron.sh` (already uploaded)

---

## Step 1: SSH to Iron and Run Installation

Open a terminal and run:

```bash
ssh sixo@192.168.1.236
```

Once connected, run the installation script:

```bash
bash /tmp/install-vault-iron.sh
```

**What will happen**:
- It will prompt for your sudo password
- Install HashiCorp repository and GPG keys
- Install Vault via apt
- Create configuration directories
- Set up Vault configuration file
- Takes ~3-5 minutes depending on internet speed

---

## Step 2: Enable and Start Vault Service

After installation completes:

```bash
sudo systemctl enable vault
sudo systemctl start vault
sudo systemctl status vault
```

**Expected output**: Should show "active (running)" in green

---

## Step 3: Set Environment Variable

```bash
export VAULT_ADDR='http://127.0.0.1:8200'
```

**Tip**: Add this to your `~/.bashrc` to make it permanent:
```bash
echo "export VAULT_ADDR='http://127.0.0.1:8200'" >> ~/.bashrc
```

---

## Step 4: Initialize Vault (CRITICAL - DO THIS CAREFULLY!)

```bash
vault operator init
```

**EXTREMELY IMPORTANT**:
- This command outputs 5 unseal keys and 1 root token
- **SAVE THESE IMMEDIATELY** in a secure location (password manager, secure note)
- You **CANNOT retrieve these later** if lost
- You need 3 of the 5 unseal keys every time Vault restarts

**Example output you'll see**:
```
Unseal Key 1: Abc123...xyz789
Unseal Key 2: Def456...uvw012
Unseal Key 3: Ghi789...rst345
Unseal Key 4: Jkl012...opq678
Unseal Key 5: Mno345...lmn901

Initial Root Token: hvs.CAESIAbc...xyz

Vault initialized with 5 key shares and a key threshold of 3...
```

**Action**: Copy all 5 keys and the root token to a secure location NOW.

---

## Step 5: Unseal Vault (Run 3 Times)

Vault starts in a "sealed" state. You must unseal it with 3 different keys:

```bash
vault operator unseal
# Paste Unseal Key 1, press Enter

vault operator unseal
# Paste Unseal Key 2, press Enter

vault operator unseal
# Paste Unseal Key 3, press Enter
```

After the 3rd unseal, check status:

```bash
vault status
```

**Expected output**: Should show `Sealed: false`

---

## Step 6: Login with Root Token

```bash
vault login
# Paste the root token when prompted
```

**Success**: You should see "Success! You are now authenticated."

---

## Step 7: Verify Installation

```bash
# Check Vault version
vault version

# Check server status
vault status

# List available secrets engines
vault secrets list

# Access the UI (from iron or via browser)
# Open: http://127.0.0.1:8200/ui
```

---

## Quick Test: Store Your First Secret

```bash
# Enable KV secrets engine (if not already enabled)
vault secrets enable -version=2 kv

# Store a test secret
vault kv put kv/test/hello message="Vault is working!"

# Read it back
vault kv get kv/test/hello

# Get just the message field
vault kv get -field=message kv/test/hello
```

**Expected output**: Should show `Vault is working!`

---

## Troubleshooting

### If Vault won't start:
```bash
sudo journalctl -u vault -n 50 --no-pager
```

### If you get "connection refused":
```bash
# Check if Vault is listening
ss -tlnp | grep 8200

# Restart Vault
sudo systemctl restart vault
```

### If you lost unseal keys:
Unfortunately, there's no recovery. Vault data is permanently inaccessible. You'll need to:
1. Stop Vault: `sudo systemctl stop vault`
2. Delete data: `sudo rm -rf /opt/vault/data/*`
3. Restart and re-initialize: `sudo systemctl start vault && vault operator init`

---

## What's Next After Installation

1. ✅ **Vault is running and unsealed**
2. ⏭️ Create policies for automation agents
3. ⏭️ Store your first real secrets (Ansible passwords, SSH keys, etc.)
4. ⏭️ Create tokens for scripts and agents
5. ⏭️ Proceed with security remediation (firewall rules)
6. ⏭️ Deploy Twingate for remote Vault access

---

## Important Reminders

- **Unseal keys**: Save them securely. You need 3 of 5 to unseal after any restart.
- **Root token**: Save it securely. Use it to create other tokens with limited permissions.
- **Never commit secrets to git**: Always use Vault API to retrieve secrets programmatically.
- **Vault seals on restart**: This is by design for security. You must manually unseal (or configure auto-unseal).

---

**Ready to proceed?** Just SSH to iron and run the script!

```bash
ssh sixo@192.168.1.236
bash /tmp/install-vault-iron.sh
```

Good luck! 🔐
