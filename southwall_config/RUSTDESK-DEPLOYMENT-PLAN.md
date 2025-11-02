# RustDesk Deployment Plan

**Date**: 2025-11-01
**Objective**: Replace NoMachine NX with RustDesk on all Ubuntu servers
**Status**: ⏳ In Progress

---

## Current State

### RustDesk Installation Status

| Server | IP | RustDesk Status | NoMachine Status | Action Required |
|--------|-----|-----------------|------------------|-----------------|
| **stinger** | 192.168.1.131 | ✅ Installed (v1.2.3) | ❓ Unknown | None - Already done |
| **brass** | 192.168.1.30 | ❌ Not installed | ✅ Running (port 4000) | Install RustDesk |
| **iron** | 192.168.1.236 | ❌ Not installed | ✅ Running (port 4000) | Install RustDesk |
| **gold** | 192.168.1.178 | ❌ Not installed | ✅ Running (port 4000) | Install RustDesk |

### RustDesk on Stinger

**Version**: 1.2.3
**Service**: rustdesk.service (active, enabled)
**Ports**: 21119/udp
**Started**: 2025-10-29 15:36:37 (running for 2 days)

---

## Installation Instructions

### Option 1: Automated Installation (Ansible)

**Playbook Created**: `ansible/playbooks/install-rustdesk.yml`

```bash
# Install on brass, iron, and gold
ansible-playbook -i ansible/inventory/hosts.yml ansible/playbooks/install-rustdesk.yml --limit brass,iron,gold
```

**Note**: Requires Ansible vault password for encrypted host variables.

### Option 2: Manual Installation via SSH

Run these commands on each server (brass, iron, gold):

```bash
# 1. SSH to server
ssh sixo@192.168.1.30  # brass
# ssh sixo@192.168.1.236  # iron
# ssh sixo@192.168.1.178  # gold

# 2. Download RustDesk
wget https://github.com/rustdesk/rustdesk/releases/download/1.2.3/rustdesk-1.2.3-x86_64.deb -O /tmp/rustdesk.deb

# 3. Install dependencies
sudo apt-get update
sudo apt-get install -y libxcb-randr0 libxdo3 libxfixes3 libxcb-shape0 \
    libxcb-xfixes0 libasound2 libsystemd0 curl libva-drm2 libva-x11-2 \
    libvdpau1 libgstreamer1.0-0 libgstreamer-plugins-base1.0-0

# 4. Install RustDesk
sudo dpkg -i /tmp/rustdesk.deb
sudo apt-get install -f -y  # Fix any dependency issues

# 5. Enable and start service
sudo systemctl enable rustdesk
sudo systemctl start rustdesk

# 6. Verify installation
systemctl status rustdesk
rustdesk --version

# 7. Set password for remote access
rustdesk --password YOUR_SECURE_PASSWORD

# 8. Get connection ID
rustdesk --get-id

# 9. Clean up
rm /tmp/rustdesk.deb
```

### Option 3: Automated Script

```bash
# Run the installation script
./scripts/install-rustdesk.sh
```

**Note**: This script requires passwordless sudo or will prompt for password on each server.

---

## RustDesk Configuration

### After Installation

1. **Set Passwords** (on each server):
   ```bash
   ssh sixo@<server-ip> "rustdesk --password <secure-password>"
   ```

2. **Get Connection IDs** (on each server):
   ```bash
   ssh sixo@<server-ip> "rustdesk --get-id"
   ```
   Save these IDs for connecting from RustDesk clients.

3. **Test Connections**:
   - Install RustDesk client on your workstation
   - Connect to each server using ID and password
   - Test remote desktop functionality
   - Verify performance and responsiveness

### RustDesk Ports

**Default Configuration** (using public RustDesk relay servers):
- **21115-21119** (TCP/UDP) - Peer-to-peer connections
- **21116** (TCP) - NAT traversal
- **21117** (TCP) - Relay server connection
- **21118** (TCP) - WebSocket support
- **21119** (UDP) - Discovery service

**For Twingate Integration**:
- Create Twingate resources for RustDesk ports
- Allow only authenticated users to access RustDesk ports
- Or set up a self-hosted RustDesk server (optional, more advanced)

---

## Testing Plan

### Phase 1: Installation & Initial Testing (Week 1)

1. ✅ Verify RustDesk installed on stinger
2. ⏳ Install RustDesk on brass, iron, gold
3. ⏳ Set passwords on all servers
4. ⏳ Test connections from workstation to all servers
5. ⏳ Compare performance with NoMachine

### Phase 2: Parallel Operation (Week 2)

1. Run both RustDesk and NoMachine in parallel
2. Use RustDesk for primary remote desktop access
3. Keep NoMachine as fallback
4. Document any issues or limitations
5. Verify RustDesk meets all use cases

### Phase 3: Decommission NoMachine (Week 3)

**Only proceed if RustDesk testing is successful!**

1. Stop NoMachine service on all servers
2. Disable NoMachine from auto-start
3. Uninstall NoMachine package
4. Close port 4000 in firewall rules
5. Update Twingate resources (if applicable)
6. Update documentation

---

## NoMachine Decommission Plan

**Timeline**: Execute after RustDesk has been tested and proven reliable for 1-2 weeks

### Pre-Decommission Checklist

- [ ] RustDesk installed on all servers (brass, iron, gold, stinger)
- [ ] RustDesk tested from primary workstations
- [ ] All remote desktop use cases verified working via RustDesk
- [ ] Performance acceptable (no lag, good responsiveness)
- [ ] Failover plan documented (in case RustDesk issues occur)

### Decommission Steps

#### 1. Stop NoMachine Services

```bash
# On each server (brass, iron, gold)
sudo systemctl stop nxserver
sudo systemctl disable nxserver
```

Or via Ansible:

```bash
ansible ubuntu_servers -i ansible/inventory/hosts.yml \
    -m systemd -a "name=nxserver state=stopped enabled=no" \
    --limit brass,iron,gold --become
```

#### 2. Uninstall NoMachine

```bash
# On each server
sudo apt-get remove --purge nomachine
sudo apt-get autoremove -y

# Remove configuration files
sudo rm -rf /usr/NX
sudo rm -rf /etc/NX
```

Or via Ansible:

```bash
ansible ubuntu_servers -i ansible/inventory/hosts.yml \
    -m apt -a "name=nomachine state=absent purge=yes" \
    --limit brass,iron,gold --become
```

#### 3. Close Port 4000 in Firewall

Add to security remediation plan:

```bash
# Brass
sudo ufw deny 4000/tcp comment "NoMachine decommissioned"
sudo ufw deny 4000/udp comment "NoMachine decommissioned"

# Iron
sudo ufw deny 4000/tcp comment "NoMachine decommissioned"
sudo ufw deny 4000/udp comment "NoMachine decommissioned"

# Gold
sudo ufw deny 4000/tcp comment "NoMachine decommissioned"
sudo ufw deny 4000/udp comment "NoMachine decommissioned"
```

#### 4. Update Documentation

- Update server inventory (`inventory/room132-servers.md`)
- Update security plan to remove port 4000 references
- Update Twingate resource list (if NX was protected)
- Update this document with decommission completion date

#### 5. Verify Cleanup

```bash
# Verify NoMachine is not running
ansible ubuntu_servers -i ansible/inventory/hosts.yml \
    -m shell -a "ss -tulnp | grep 4000 || echo 'Port 4000 not in use'"

# Verify NoMachine package removed
ansible ubuntu_servers -i ansible/inventory/hosts.yml \
    -m shell -a "dpkg -l | grep nomachine || echo 'NoMachine not installed'"
```

---

## RustDesk vs NoMachine Comparison

| Feature | RustDesk | NoMachine |
|---------|----------|-----------|
| **License** | Open Source (GPL) | Proprietary (Free tier) |
| **Performance** | Good (H.264/VP9) | Excellent (NX protocol) |
| **Ease of Use** | Very simple | Moderate complexity |
| **Ports** | 21115-21119 | 4000-4011 |
| **NAT Traversal** | Built-in (uses relay) | Requires port forwarding |
| **Security** | End-to-end encryption | Encrypted (proprietary) |
| **Self-Hosted Server** | Optional | Optional |
| **Cross-Platform** | Yes (Linux, Mac, Windows) | Yes (Linux, Mac, Windows) |
| **Mobile Clients** | Yes (iOS, Android) | Yes (iOS, Android) |
| **Resource Usage** | Low | Low-Moderate |
| **Clipboard Sync** | Yes | Yes |
| **File Transfer** | Yes | Yes |

---

## Twingate Integration

### Protecting RustDesk with Twingate

**Option 1: Protect RustDesk Ports** (Recommended)

Create Twingate resources for RustDesk services:

```yaml
Resources to Create:
  - name: "room132-brass-rustdesk"
    address: "192.168.1.30"
    ports: ["21115-21119"]
    protocols: ["tcp", "udp"]

  - name: "room132-iron-rustdesk"
    address: "192.168.1.236"
    ports: ["21115-21119"]
    protocols: ["tcp", "udp"]

  - name: "room132-gold-rustdesk"
    address: "192.168.1.178"
    ports: ["21115-21119"]
    protocols: ["tcp", "udp"]

  - name: "room132-stinger-rustdesk"
    address: "192.168.1.131"
    ports: ["21115-21119"]
    protocols: ["tcp", "udp"]
```

Then lock down RustDesk ports with UFW:

```bash
# Only allow RustDesk from local network (before Twingate)
sudo ufw allow from 192.168.1.0/24 to any port 21115:21119 proto tcp
sudo ufw allow from 192.168.1.0/24 to any port 21115:21119 proto udp

# Or fully block external access (force Twingate only)
sudo ufw deny 21115:21119/tcp comment "RustDesk - Twingate only"
sudo ufw deny 21115:21119/udp comment "RustDesk - Twingate only"
```

**Option 2: Self-Hosted RustDesk Server** (Advanced)

Deploy your own RustDesk relay server:
- More control over connections
- No dependency on public relay servers
- Can be protected entirely behind Twingate
- Requires additional server for relay

---

## Benefits of Switching to RustDesk

1. **Open Source**: Full transparency, community support
2. **Modern Protocol**: Better performance over modern networks
3. **Simpler Setup**: Less complex than NoMachine
4. **Better NAT Support**: Works better behind firewalls/NAT
5. **Active Development**: Regular updates and improvements
6. **No Account Required**: Direct ID-based connections
7. **Lightweight**: Lower resource usage on both client and server

---

## Rollback Plan

If RustDesk doesn't meet requirements:

1. **Keep NoMachine installed** during testing phase
2. **Document any issues** with RustDesk during testing
3. **If rollback needed**:
   ```bash
   # Re-enable NoMachine
   sudo systemctl enable nxserver
   sudo systemctl start nxserver

   # Remove RustDesk
   sudo systemctl stop rustdesk
   sudo systemctl disable rustdesk
   sudo apt-get remove --purge rustdesk
   ```

---

## Next Steps

1. **Install RustDesk** on brass, iron, and gold (use Option 2: Manual Installation)
2. **Configure passwords** and get connection IDs
3. **Test connections** from your workstation
4. **Run parallel** with NoMachine for 1-2 weeks
5. **Evaluate performance** and user experience
6. **Decommission NoMachine** if RustDesk meets all requirements
7. **Close port 4000** in firewall rules
8. **Update Twingate resources** for RustDesk ports

---

**Created**: 2025-11-01
**Status**: Ready for installation phase
**Owner**: Infrastructure Team
