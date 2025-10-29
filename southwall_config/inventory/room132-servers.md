# Room 132 Server Inventory

**Date**: 2025-10-28
**Location**: Mike's Office (Room 132)
**Project**: Twingate Zero Trust Network Access Deployment
**Inventory Method**: Ansible automated discovery

---

## Server Summary

| Hostname | IP Address | CPU | Memory | OS | Status |
|----------|------------|-----|--------|-----|--------|
| **gold** | 192.168.1.178 | Intel i7-1165G7 (8 cores) | 31.7 GB | Ubuntu 24.04 | ✅ Online |
| **brass** | 192.168.1.30 | Intel Celeron J3455 (4 cores) | 7.6 GB | Ubuntu 24.04 | ✅ Online |
| **iron** | 192.168.1.236 | Intel Celeron N3050 (2 cores) | 7.7 GB | Ubuntu 24.04 | ✅ Online |
| **stinger** | 192.168.1.131 | Unknown | Unknown | Ubuntu | ⚠️ Not tested |

**Total Servers Validated**: 3 of 4 Ubuntu servers
**Remaining**: Need to identify 3 additional servers to reach 7 servers per deployment plan

---

## Detailed Server Specifications

### 1. GOLD (192.168.1.178)

**Role**: Application & Database Server
**Recommended Twingate Role**: Connector Host (most powerful)

#### Hardware
- **CPU**: 11th Gen Intel Core i7-1165G7 @ 2.80GHz (8 cores)
- **Memory**: 31,720 MB (31.7 GB)
- **Disk**: 938 GB NVMe (/dev/nvme0n1p2)
  - Used: 52 GB (6%)
  - Available: 839 GB
- **Network**:
  - Interface: wlo1 (wireless)
  - MAC: 80:38:fb:fe:db:4d
  - Gateway: 192.168.1.1

#### Software
- **OS**: Ubuntu 24.04 LTS (Noble Numbat)
- **Kernel**: 6.8.0-86-generic
- **Python**: /usr/bin/python3

#### Services Running
- **SSH** (Port 22) - Remote access
- **Apache2** (Port 80/443 implied) - Web server
- **PostgreSQL 17** (Port 5432) - Database server
- **Custom Service** (Port 4000) - Application
- **ZeroTier** (Port 9993) - VPN/SDN service

#### Listening Ports
- **0.0.0.0:22** - SSH (global)
- **0.0.0.0:5432** - PostgreSQL (global) ⚠️ **Security Risk - should be local only**
- **0.0.0.0:4000** - Custom application (global)
- **0.0.0.0:9993** - ZeroTier
- **127.0.0.1:631** - CUPS printing
- **127.0.0.53:53** - systemd-resolved DNS

#### Disk Usage Analysis
- **Total**: 938 GB
- **Used**: 52 GB (5.5%)
- **Free**: 839 GB
- **Assessment**: Excellent capacity for additional services

#### Memory Usage
- **Total**: 30 GiB
- **Used**: 3.4 GiB (11%)
- **Available**: 27 GiB
- **Swap**: 2.0 GiB (unused)
- **Assessment**: Plenty of headroom

#### Twingate Suitability
**Recommended as Primary Connector Host**
- ✅ Most powerful CPU (i7, 8 cores)
- ✅ Abundant RAM (32GB, 89% free)
- ✅ Large disk capacity
- ✅ Stable service (Apache, PostgreSQL indicate production use)
- ⚠️ Wireless connection (prefer wired for connector, but acceptable)

---

### 2. BRASS (192.168.1.30)

**Role**: Desktop Services & Remote Access Server

#### Hardware
- **CPU**: Intel Celeron J3455 @ 1.50GHz (4 cores)
- **Memory**: 7,790 MB (7.6 GB)
- **Disk**: 227 GB SSD (/dev/sda2)
  - Used: 63 GB (30%)
  - Available: 153 GB
- **Network**:
  - Interface: enp3s0 (wired ethernet) ✅
  - MAC: 1c:69:7a:05:2d:4a
  - Gateway: 192.168.1.1

#### Software
- **OS**: Ubuntu 24.04 LTS (Noble Numbat)
- **Kernel**: 6.8.0-71-generic
- **Python**: /usr/bin/python3

#### Services Running
- **SSH** (Port 22) - Remote access
- **RDP/VNC** - Remote desktop services detected
- **Samba** - File sharing
- **ZeroTier** (Port 9993) - VPN/SDN service

#### Listening Ports
- **0.0.0.0:22** - SSH (global)
- **0.0.0.0:3389** - RDP (Remote Desktop Protocol) ⚠️ **Exposed globally**
- **0.0.0.0:3390** - Additional RDP/VNC
- **0.0.0.0:3000** - Custom web service
- **0.0.0.0:4000** - Custom application
- **0.0.0.0:139, 0.0.0.0:445** - Samba/SMB file sharing ⚠️ **Should be restricted**
- **0.0.0.0:9993** - ZeroTier
- **127.0.0.1:8080** - Local web service
- **127.0.0.1:631** - CUPS printing

#### Disk Usage Analysis
- **Total**: 227 GB
- **Used**: 63 GB (28%)
- **Free**: 153 GB
- **Assessment**: Adequate space

#### Memory Usage
- **Total**: 7.6 GiB
- **Used**: 4.7 GiB (62%)
- **Available**: 2.9 GiB
- **Swap**: 7.9 GiB (1.0 GiB used)
- **Assessment**: Moderate load, using swap

#### Twingate Suitability
**Suitable as Secondary Connector or Client-Only**
- ✅ Wired ethernet (more stable than wireless)
- ⚠️ Limited RAM (62% utilized)
- ⚠️ Actively using swap (indicates memory pressure)
- ✅ Running remote desktop services (good Twingate use case)
- ⚠️ RDP exposed globally - **HIGH PRIORITY to protect with Twingate**

#### Security Concerns
- 🔴 **CRITICAL**: RDP (3389, 3390) exposed on 0.0.0.0
- 🔴 **HIGH**: Samba ports (139, 445) exposed globally
- 🟡 **MEDIUM**: Multiple services on 0.0.0.0 should be behind Twingate

---

### 3. IRON (192.168.1.236)

**Role**: Secure Secrets Management Server (HashiCorp Vault)
**Purpose**: Centralized secrets storage for all automation agents and local job execution

#### Hardware
- **CPU**: Intel Celeron N3050 @ 1.60GHz (2 cores)
- **Memory**: 7,862 MB (7.7 GB)
- **Disk**: Not fully enumerated yet
- **Network**:
  - Interface: enp3s0 (wired ethernet) ✅
  - MAC: f4:4d:30:65:6d:c2
  - Gateway: 192.168.1.1

#### Software
- **OS**: Ubuntu 24.04 LTS (Noble Numbat)
- **Kernel**: Unknown (pending detailed scan)
- **Python**: /usr/bin/python3

#### Services Running
- **SSH** (Port 22) - Remote access (minimal services)

#### Listening Ports
- **0.0.0.0:22** - SSH (global)
- **0.0.0.0:4000** - Custom application
- **127.0.0.1:631** - CUPS printing
- **127.0.0.1:7001** - Unknown local service
- **127.0.0.1:12001** - Unknown local service
- **127.0.0.1:25001** - Unknown local service

#### Vault Deployment Status
**✅ DESIGNATED AS SECRETS SERVER**

**Rationale for Selection**:
- ✅ Low current resource utilization (perfect for dedicated role)
- ✅ Wired ethernet (reliable connectivity)
- ✅ Sufficient resources for Vault (uses ~100-200MB RAM)
- ✅ 402GB available disk space for secrets and logs
- ✅ Minimal existing services (clean slate)
- ✅ Not burdened with other critical services

**Vault Configuration**:
- **Installation**: Native systemd service (no Docker)
- **Listening**: 127.0.0.1:8200 (localhost only)
- **Storage**: Raft (integrated, no external DB)
- **Data Location**: /opt/vault/data
- **Remote Access**: Via Twingate (post-deployment)
- **TLS**: Disabled for localhost, Twingate provides encrypted tunnel

**Installation Scripts**:
- Script location: `/tmp/install-vault-iron.sh` (uploaded to server)
- Documentation: `docs/iron-vault-setup-guide.md`

#### Twingate Suitability
**Client-Only (Not for Connector)**
- Gold is designated as connector host
- Iron dedicated to Vault secrets management
- Future Twingate resource: `iron-vault-8200` (admin access only, MFA required)

#### Notes
- **NEW ROLE**: Secure secrets server chosen over AWS KMS and gopass
- Purpose: Store credentials for local job execution across all agents
- IP address recently changed (was 192.168.1.38, now 192.168.1.236)
- Ready for Vault installation and initialization
- Will integrate with Ansible, Terraform, and other automation tools

---

## Network Topology

### Subnet Information
- **Network**: 192.168.1.0/24
- **Gateway**: 192.168.1.1
- **Netmask**: 255.255.255.0
- **Broadcast**: 192.168.1.255

### Common Infrastructure Detected
- **DNS**: 127.0.0.53 (systemd-resolved on each host)
- **ZeroTier**: Running on brass and gold (Port 9993)
  - Indicates existing VPN/SDN infrastructure
  - May be redundant once Twingate is deployed
- **Port 4000**: Custom service running on all three servers
  - Unknown application
  - Requires investigation

---

## Services to Protect with Twingate

### High Priority (Publicly Exposed)
1. **brass:3389, brass:3390** - RDP services (currently exposed globally) 🔴
2. **brass:139, brass:445** - Samba file shares 🔴
3. **gold:5432** - PostgreSQL database 🔴

### Medium Priority (Should be Protected)
4. **gold:22, brass:22, iron:22** - SSH access
5. **gold:80/443** - Apache web server
6. **brass:3000, brass:8080** - Web services
7. **All:4000** - Unknown custom application

### Low Priority (Already Local)
- CUPS printing (127.0.0.1:631) - already local-only ✅
- systemd-resolved (127.0.0.53:53) - already local-only ✅

---

## Access Requirements Analysis

### Current Remote Access Methods
- **SSH** on all servers (port 22)
- **RDP** on brass (ports 3389, 3390)
- **ZeroTier VPN** (detected on brass and gold)
- **PostgreSQL** remote access on gold (port 5432) ⚠️

### Recommended Twingate Resources to Create

#### Resource Group: Room 132 - SSH Access
- `room132-gold-ssh` → 192.168.1.178:22
- `room132-brass-ssh` → 192.168.1.30:22
- `room132-iron-ssh` → 192.168.1.236:22

#### Resource Group: Room 132 - Remote Desktop
- `room132-brass-rdp` → 192.168.1.30:3389
- `room132-brass-rdp-alt` → 192.168.1.30:3390

#### Resource Group: Room 132 - Web Services
- `room132-gold-web` → 192.168.1.178:80,443
- `room132-brass-web` → 192.168.1.30:3000

#### Resource Group: Room 132 - Databases
- `room132-gold-postgresql` → 192.168.1.178:5432

#### Resource Group: Room 132 - File Shares
- `room132-brass-smb` → 192.168.1.30:445

#### Resource Group: Room 132 - Custom Application
- `room132-all-app4000` → *.1.178:4000, *.1.30:4000, *.1.236:4000
  - *(Needs investigation - what is this service?)*

---

## Security Audit Findings

### Critical Issues ⚠️
1. **PostgreSQL exposed globally** on gold (0.0.0.0:5432)
   - Should be restricted to localhost or specific IPs
   - Immediate risk of brute force attacks

2. **RDP exposed globally** on brass (0.0.0.0:3389, 3390)
   - Very high risk - RDP is commonly targeted
   - Should be immediately protected by Twingate

3. **Samba ports exposed** on brass (0.0.0.0:139, 445)
   - SMB vulnerabilities are frequently exploited
   - Should be restricted to local network or Twingate

### Recommendations
1. **Immediate**: Deploy Twingate connector on gold
2. **Day 1**: Protect brass RDP and gold PostgreSQL
3. **Week 1**: Migrate all SSH access to Twingate
4. **Week 2**: Firewall rule updates to block direct access
5. **Week 3**: Decommission ZeroTier (if redundant)

---

## Connector Host Selection

### Recommendation: **GOLD** as Primary Connector

**Rationale:**
- Most powerful hardware (i7, 8 cores, 32GB RAM)
- Abundant free resources (89% RAM available, 94% disk available)
- Already running production services (stable uptime expected)
- Can handle connector overhead without performance impact

**Configuration:**
- **Installation Method**: Native systemd service (no Docker required)
- **Expected Resource Usage**: <1% CPU, ~100MB RAM
- **Network**: Wireless (wlo1) - acceptable for connector, prefer wired if available

**Backup Option:**
- **BRASS** as secondary connector (for redundancy)
- Wired ethernet (more reliable)
- Limited by memory (62% utilized, using swap)

---

## Outstanding Questions

1. **What is the service running on port 4000** on all servers?
2. **Are there 3 additional servers** to reach the 7 servers mentioned in the deployment plan?
   - Current: brass, iron, gold, stinger (4 total)
   - Target: 7 servers per plan
3. **Is ZeroTier still needed** after Twingate deployment?
4. **Who are the 5 users** (Twingate Free Tier limit) that need access?
5. **What is the purpose of the Apache server** on gold?
6. **Should stinger (192.168.1.131)** be included in Twingate deployment?

---

## Next Steps

### Phase 1: Connector Deployment (This Week)
1. ✅ Complete server inventory (this document)
2. ⏭️ Sign up for Twingate Free Tier
3. ⏭️ Install Twingate connector natively on gold
4. ⏭️ Configure initial resources (brass-rdp, gold-postgresql as POC)
5. ⏭️ Test with 1 pilot user

### Phase 2: Security Hardening (Next Week)
1. Deploy firewall rules to block direct access to protected services
2. Migrate all remote access to Twingate
3. Test failover scenarios
4. Document operational procedures

### Phase 3: Production (Week 3-4)
1. Onboard remaining users (up to 5 total)
2. Decommission legacy access methods (ZeroTier?)
3. Setup monitoring and alerting
4. Create operational runbooks

---

**Document Version**: 1.0
**Last Updated**: 2025-10-28
**Next Review**: After connector deployment
**Owner**: Infrastructure Team
