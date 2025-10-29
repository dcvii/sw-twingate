# URGENT: Security Remediation Plan - Room 132

**Priority**: CRITICAL 🔴
**Date Created**: 2025-10-28
**Estimated Time**: 1-2 hours
**Risk Level**: HIGH - Active network exposure of critical services

---

## Executive Summary

During infrastructure audit for Twingate deployment, **three critical security vulnerabilities** were discovered with services exposed to 0.0.0.0 (all network interfaces), making them accessible from any network location:

1. **PostgreSQL database on gold** (port 5432) - Database exposed globally
2. **RDP services on brass** (ports 3389, 3390) - Remote desktop exposed globally
3. **Samba file sharing on brass** (ports 139, 445) - File shares exposed globally

**Immediate Action Required**: These services must be restricted to localhost or specific trusted IP ranges before proceeding with Twingate deployment.

---

## Vulnerability Details

### 1. PostgreSQL on Gold (192.168.1.178:5432) 🔴 CRITICAL

**Current State**:
```
0.0.0.0:5432  LISTEN  (PostgreSQL 17)
```

**Risk Assessment**:
- **Severity**: CRITICAL
- **Exposure**: Database accessible from any network
- **Attack Vectors**:
  - Brute force password attacks
  - Exploitation of PostgreSQL vulnerabilities
  - Data exfiltration
  - Unauthorized data modification
  - Potential for lateral movement

**Impact**:
- Complete database compromise possible
- Data breach risk
- Compliance violations (if regulated data present)

**Who Needs Access**:
- Local applications on gold (Apache, custom app on port 4000)
- Potentially remote applications (to be determined)

---

### 2. RDP Services on Brass (192.168.1.30:3389, 3390) 🔴 CRITICAL

**Current State**:
```
0.0.0.0:3389  LISTEN  (RDP primary)
0.0.0.0:3390  LISTEN  (RDP secondary/VNC)
```

**Risk Assessment**:
- **Severity**: CRITICAL
- **Exposure**: Remote desktop accessible from internet (if NAT forwarding exists)
- **Attack Vectors**:
  - RDP brute force attacks (extremely common)
  - BlueKeep and other RDP vulnerabilities
  - Man-in-the-middle attacks
  - Session hijacking
  - Ransomware deployment

**Impact**:
- Complete server takeover possible
- Lateral movement to other servers
- Data theft
- Ransomware infection risk
- User credential theft

**Who Needs Access**:
- System administrators for remote desktop access
- Should be protected by Twingate after remediation

---

### 3. Samba/SMB File Sharing on Brass (192.168.1.30:139, 445) 🔴 CRITICAL

**Current State**:
```
0.0.0.0:139   LISTEN  (NetBIOS)
0.0.0.0:445   LISTEN  (SMB/CIFS)
```

**Risk Assessment**:
- **Severity**: CRITICAL
- **Exposure**: File shares accessible from any network
- **Attack Vectors**:
  - EternalBlue and other SMB exploits
  - Brute force authentication
  - SMB relay attacks
  - Ransomware propagation
  - Unauthorized file access

**Impact**:
- File system compromise
- Data exfiltration
- Ransomware encryption
- Lateral movement to other Windows/Samba systems
- WannaCry-style worm propagation

**Who Needs Access**:
- Users on local network (192.168.1.0/24)
- Should be protected by Twingate for remote access

---

## Remediation Strategy

### Approach A: Immediate Lockdown (RECOMMENDED)

**Objective**: Immediately restrict all services to localhost or local network, then selectively open via Twingate.

**Rationale**: The immediate need is securing secrets management infrastructure (HashiCorp Vault on iron) for local job execution. Once Twingate is operational, we will have fine-grained, per-user, per-port access control with full audit logging for all services.

**Pros**:
- Fastest security improvement
- Zero external exposure
- Clean slate for Twingate deployment
- Enables safe Vault installation on iron
- Future: Granular access control via Twingate policies

**Cons**:
- May break existing remote access (if any)
- Requires coordination with users

**Timeline**: 30-60 minutes

### Twingate Fine-Grained Access Control (Post-Deployment)

Once Twingate is deployed, each service will have:
- **Per-user access policies** (e.g., only DBA team can access PostgreSQL)
- **Per-port granularity** (e.g., allow RDP:3389 but not Samba:445 for specific users)
- **Time-based restrictions** (optional - e.g., business hours only)
- **MFA enforcement** per resource
- **Complete audit logging** of all connection attempts
- **Zero Trust principles** - every connection authenticated and authorized

Example Twingate policies after deployment:
- `iron-vault-8200` → Admin team only, MFA required
- `gold-postgresql-5432` → DBA team + specific applications
- `brass-rdp-3389` → IT support team, business hours only
- `brass-smb-445` → File access users, read-only vs read-write groups

---

### Approach B: Gradual Restriction

**Objective**: Restrict to local network first, then deploy Twingate, then full lockdown.

**Pros**:
- Less disruptive to current users
- Allows for gradual testing

**Cons**:
- Services remain partially exposed during transition
- More complex rollout

**Timeline**: 2-3 hours

---

## Recommended Actions (Approach A - Immediate Lockdown)

### Phase 1: Pre-Flight Checks (5 minutes)

```bash
# Verify current service states
ansible -i ansible/inventory/hosts.yml gold -m shell -a "ss -tlnp | grep ':5432'"
ansible -i ansible/inventory/hosts.yml brass -m shell -a "ss -tlnp | grep -E ':(3389|3390|139|445)'"

# Verify no active connections that would be disrupted
ansible -i ansible/inventory/hosts.yml gold -m shell -a "ss -tn | grep ':5432' | grep ESTAB"
ansible -i ansible/inventory/hosts.yml brass -m shell -a "ss -tn | grep -E ':(3389|139|445)' | grep ESTAB"

# Check if firewall is active
ansible -i ansible/inventory/hosts.yml brass,gold -b -m shell -a "ufw status"
```

---

### Phase 2: PostgreSQL Lockdown on Gold (10 minutes)

#### Option 1: Firewall Rules (RECOMMENDED - Non-disruptive)

```bash
# Enable UFW if not already enabled
ansible -i ansible/inventory/hosts.yml gold -b -m shell -a "ufw --force enable"

# Allow SSH (ensure we don't lock ourselves out)
ansible -i ansible/inventory/hosts.yml gold -b -m shell -a "ufw allow 22/tcp comment 'SSH'"

# Block PostgreSQL from external networks, allow local only
ansible -i ansible/inventory/hosts.yml gold -b -m shell -a "ufw deny 5432/tcp comment 'Block external PostgreSQL'"

# Verify rules
ansible -i ansible/inventory/hosts.yml gold -b -m shell -a "ufw status numbered"

# Test PostgreSQL still works locally
ansible -i ansible/inventory/hosts.yml gold -m shell -a "psql -U postgres -h 127.0.0.1 -c 'SELECT version();' 2>&1 || echo 'Test complete'"
```

#### Option 2: PostgreSQL Configuration (More thorough, requires restart)

```bash
# Backup current config
ansible -i ansible/inventory/hosts.yml gold -b -m shell -a \
  "cp /etc/postgresql/17/main/postgresql.conf /etc/postgresql/17/main/postgresql.conf.backup-$(date +%Y%m%d)"

# Change listen_addresses to localhost only
ansible -i ansible/inventory/hosts.yml gold -b -m lineinfile -a \
  "path=/etc/postgresql/17/main/postgresql.conf \
   regexp='^listen_addresses' \
   line=\"listen_addresses = 'localhost'\" \
   backup=yes"

# Restart PostgreSQL
ansible -i ansible/inventory/hosts.yml gold -b -m systemd -a \
  "name=postgresql@17-main state=restarted"

# Verify listening on localhost only
ansible -i ansible/inventory/hosts.yml gold -m shell -a "ss -tlnp | grep postgres"
```

**RECOMMENDED**: Use **Option 1 (Firewall)** first for immediate protection without service restart.

---

### Phase 3: RDP/Samba Lockdown on Brass (15 minutes)

#### Enable UFW and Create Rules

```bash
# Enable UFW if not already enabled
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw --force enable"

# Allow SSH (ensure we don't lock ourselves out)
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw allow 22/tcp comment 'SSH'"

# Allow services only from local network (192.168.1.0/24)
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a \
  "ufw allow from 192.168.1.0/24 to any port 3389 proto tcp comment 'RDP local network only'"

ansible -i ansible/inventory/hosts.yml brass -b -m shell -a \
  "ufw allow from 192.168.1.0/24 to any port 3390 proto tcp comment 'RDP-alt local network only'"

ansible -i ansible/inventory/hosts.yml brass -b -m shell -a \
  "ufw allow from 192.168.1.0/24 to any port 139 proto tcp comment 'NetBIOS local network only'"

ansible -i ansible/inventory/hosts.yml brass -b -m shell -a \
  "ufw allow from 192.168.1.0/24 to any port 445 proto tcp comment 'SMB local network only'"

# Explicitly deny from all other sources
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw deny 3389/tcp"
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw deny 3390/tcp"
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw deny 139/tcp"
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw deny 445/tcp"

# Verify rules
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw status numbered"
```

---

### Phase 4: Verification (10 minutes)

```bash
# Verify PostgreSQL no longer exposed globally
ansible -i ansible/inventory/hosts.yml gold -m shell -a "ss -tlnp | grep ':5432'"
# Expected: Should show 127.0.0.1:5432 or firewall should block external access

# Verify RDP/Samba restricted to local network
ansible -i ansible/inventory/hosts.yml brass -m shell -a "ss -tlnp | grep -E ':(3389|3390|139|445)'"

# Test from control node (should be allowed - local network)
nc -zv 192.168.1.30 3389 || echo "Connection blocked (expected if UFW deny rule active)"

# Test PostgreSQL local access still works
ansible -i ansible/inventory/hosts.yml gold -m shell -a \
  "psql -U postgres -h 127.0.0.1 -l 2>&1 | head -5 || echo 'PostgreSQL check complete'"

# Verify Apache still works (should not be affected)
ansible -i ansible/inventory/hosts.yml gold -m shell -a "curl -s -o /dev/null -w '%{http_code}' http://localhost"
```

---

### Phase 5: Documentation & Monitoring (10 minutes)

```bash
# Document firewall rules
ansible -i ansible/inventory/hosts.yml brass,gold -b -m shell -a "ufw status verbose" > /tmp/firewall-rules-$(date +%Y%m%d).txt

# Create backup of firewall rules
ansible -i ansible/inventory/hosts.yml brass,gold -b -m shell -a "ufw status numbered > /root/ufw-backup-$(date +%Y%m%d).txt"

# Monitor logs for blocked attempts (optional)
ansible -i ansible/inventory/hosts.yml brass,gold -b -m shell -a \
  "tail -20 /var/log/ufw.log 2>/dev/null || echo 'UFW logging not enabled'"
```

---

## Alternative: Ansible Playbook Approach

Create a dedicated playbook for faster execution:

**File**: `ansible/playbooks/security-lockdown.yml`

```yaml
---
- name: Emergency Security Lockdown - Exposed Services
  hosts: brass,gold
  become: yes
  gather_facts: yes

  tasks:
    - name: Ensure UFW is installed
      apt:
        name: ufw
        state: present
        update_cache: yes

    - name: Enable UFW
      ufw:
        state: enabled

    - name: Allow SSH (prevent lockout)
      ufw:
        rule: allow
        port: '22'
        proto: tcp
        comment: 'SSH access'

    - name: Gold - Block PostgreSQL from external access
      ufw:
        rule: deny
        port: '5432'
        proto: tcp
        comment: 'Block external PostgreSQL'
      when: inventory_hostname == 'gold'

    - name: Brass - Allow RDP only from local network
      ufw:
        rule: allow
        port: '{{ item }}'
        proto: tcp
        from_ip: 192.168.1.0/24
        comment: 'Local network only'
      loop:
        - '3389'
        - '3390'
      when: inventory_hostname == 'brass'

    - name: Brass - Allow Samba only from local network
      ufw:
        rule: allow
        port: '{{ item }}'
        proto: tcp
        from_ip: 192.168.1.0/24
        comment: 'Local network only'
      loop:
        - '139'
        - '445'
      when: inventory_hostname == 'brass'

    - name: Brass - Deny RDP from external networks
      ufw:
        rule: deny
        port: '{{ item }}'
        proto: tcp
      loop:
        - '3389'
        - '3390'
        - '139'
        - '445'
      when: inventory_hostname == 'brass'

    - name: Reload UFW
      ufw:
        state: reloaded

    - name: Display UFW status
      command: ufw status verbose
      register: ufw_status
      changed_when: false

    - name: Show firewall rules
      debug:
        var: ufw_status.stdout_lines
```

**Execute**:
```bash
ansible-playbook -i ansible/inventory/hosts.yml ansible/playbooks/security-lockdown.yml
```

---

## Rollback Plan

If something breaks:

```bash
# Disable UFW entirely (emergency only)
ansible -i ansible/inventory/hosts.yml brass,gold -b -m shell -a "ufw disable"

# Remove specific rule by number
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw status numbered"
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw delete [NUMBER]"

# Restore PostgreSQL config from backup
ansible -i ansible/inventory/hosts.yml gold -b -m shell -a \
  "cp /etc/postgresql/17/main/postgresql.conf.backup-* /etc/postgresql/17/main/postgresql.conf"
ansible -i ansible/inventory/hosts.yml gold -b -m systemd -a "name=postgresql@17-main state=restarted"
```

---

## Post-Remediation Validation Checklist

- [ ] PostgreSQL on gold no longer accessible from external networks
- [ ] PostgreSQL on gold still accessible from localhost
- [ ] Apache on gold still functioning
- [ ] RDP on brass only accessible from 192.168.1.0/24
- [ ] Samba on brass only accessible from 192.168.1.0/24
- [ ] SSH access still working on all servers
- [ ] No active user connections disrupted
- [ ] Firewall rules documented and backed up
- [ ] User notification sent (if needed)

---

## Communication Plan

### Before Remediation
**To**: System administrators, active users of brass and gold
**Subject**: URGENT: Security maintenance - Brief service restrictions

"We are implementing immediate security hardening on brass and gold servers. Remote desktop and database access will be restricted to local network only. This change takes effect in 15 minutes. Please save your work. SSH access will remain available."

### After Remediation
**To**: Same audience
**Subject**: Security hardening complete - Access via Twingate coming soon

"Security restrictions are now in place. Services are only accessible from local network (192.168.1.0/24). We will be deploying Twingate for secure remote access within 24 hours."

---

## Next Steps After Remediation

1. ✅ **Verify all services secured** (run validation checklist)
2. ⏭️ **Deploy HashiCorp Vault on iron** (secrets management for agents)
   - Iron designated as secure secrets server
   - Native systemd installation (no Docker)
   - Will store credentials for local job execution
3. ⏭️ **Deploy Twingate connector** on gold (native systemd)
4. ⏭️ **Create Twingate resources** for:
   - brass RDP (3389, 3390)
   - gold PostgreSQL (5432)
   - brass Samba (445)
   - iron Vault (8200) - fine-grained access control
5. ⏭️ **Test remote access via Twingate** with pilot user
6. ⏭️ **Full production rollout** of Twingate access
7. ⏭️ **Fine-grained port control via Twingate**: Once Twingate is operational, all exposed services will have granular access control per-user, per-resource, with audit logging

---

## Risk Assessment

### If We Don't Fix This Now
- **High Risk**: Active vulnerability to network attacks
- **Compliance**: Potential violations (PCI-DSS, HIPAA, SOC2 if applicable)
- **Reputation**: Security breach could damage trust
- **Financial**: Ransomware, data breach costs

### If We Fix This Now
- **Low Risk**: May temporarily disrupt remote users (if any)
- **Mitigation**: Local network access remains, Twingate deployment follows immediately
- **Benefit**: Dramatically improved security posture

---

## Success Criteria

- ✅ PostgreSQL not accessible from external networks
- ✅ RDP/Samba restricted to local network or localhost
- ✅ No disruption to local network users
- ✅ All services still functional for legitimate use cases
- ✅ Ready for Twingate connector deployment
- ✅ Firewall rules documented and backed up

---

## Owner & Approvals

**Owner**: Infrastructure Team
**Approver**: Security Team / Mike (Office Owner)
**Notification Required**: System Administrators, Active Users

---

## Appendix: Quick Reference Commands

### Check current exposure:
```bash
ansible -i ansible/inventory/hosts.yml brass,gold -m shell -a "ss -tlnp | grep -E ':(5432|3389|3390|139|445)'"
```

### Quick lockdown (one-liner for emergency):
```bash
ansible -i ansible/inventory/hosts.yml gold -b -m shell -a "ufw --force enable && ufw allow 22/tcp && ufw deny 5432/tcp"
ansible -i ansible/inventory/hosts.yml brass -b -m shell -a "ufw --force enable && ufw allow 22/tcp && ufw deny 3389/tcp && ufw deny 3390/tcp && ufw deny 139/tcp && ufw deny 445/tcp"
```

### Verify fix:
```bash
ansible -i ansible/inventory/hosts.yml brass,gold -b -m shell -a "ufw status verbose"
```

---

**Document Version**: 1.0
**Last Updated**: 2025-10-28
**Status**: READY FOR EXECUTION
**Estimated Time to Complete**: 30-60 minutes
