# Southwall Homelab Setup Status

**Current Date:** June 11, 2025  
**Location:** kopis (control node)

## ✅ COMPLETED SETUP

### Infrastructure Discovery
- **6 servers catalogued** in `ssh/key_registry.yaml`:
  - **Ubuntu servers:** gold (192.168.1.178), iron (192.168.1.229), brass (192.168.1.30), stinger (192.168.1.131)
  - **macOS servers:** kopis (192.168.1.182), gladius (192.168.1.136)
- **SSH connectivity verified** to kopis successfully
- **Directory structure** fully organized

### Tools and Infrastructure
- **Python environment:** 3.12.10 with uv package manager
- **Hardware collection script:** Working and tested on kopis
- **Node exporter:** Installed and running on kopis (http://localhost:9100/metrics)
- **Ansible:** Installed (2.18.6)
- **Git repository:** Active with commit history

### Configuration Files Created
- **Ansible inventory:** `ansible/inventory/hosts.ini` with all 6 servers
- **Ansible configuration:** `ansible.cfg` with SSH settings
- **Prometheus config:** `metrics/prometheus.yml` with all server targets
- **Monitoring playbook:** `ansible/playbooks/setup-monitoring.yml`
- **System info playbook:** `ansible/playbooks/system-info.yml`

### Data Collection
- **Hardware snapshots:** Available for control-node and kopis
- **SSH key registry:** Complete with deployment tracking
- **Server inventory:** All 6 servers documented with IPs and users

## 🔄 IN PROGRESS / NEXT STEPS

### Immediate Actions Needed

1. **Fix Ansible Inventory Parsing**
   - The current inventory files aren't being parsed correctly by Ansible
   - Need to debug and fix the YAML/INI format issues
   - Test connectivity to all 6 servers

2. **Deploy Node Exporter to All Servers**
   ```bash
   cd /Users/mdcb/southwall_config
   ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/setup-monitoring.yml
   ```

3. **Collect Hardware Information from All Servers**
   ```bash
   ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/system-info.yml
   ```

4. **Verify SSH Key Deployment**
   - Test SSH connectivity to all servers
   - Update key registry with actual deployment status

### Configuration Tasks

5. **NetBox Integration Setup**
   - Configure `netbox/config.yaml` with NetBox instance details
   - Test NetBox API connectivity
   - Sync hardware inventory to NetBox

6. **Prometheus Monitoring Setup**
   - Install Prometheus locally or on a dedicated server
   - Configure Prometheus to scrape all node exporters
   - Set up basic alerting rules

7. **Ansible Playbook Development**
   - Create system update playbooks
   - Develop security configuration playbooks
   - Add Docker/container management playbooks

### Advanced Setup

8. **Backup Strategy Implementation**
   - Create backup playbooks
   - Set up automated backup schedules
   - Test restore procedures

9. **Security Hardening**
   - SSH hardening playbooks
   - Firewall configuration
   - User access management

10. **Grafana Dashboard Setup**
    - Install Grafana
    - Create homelab monitoring dashboards
    - Set up alerting

## 🛠️ CURRENT WORKING STATE

### What Works Right Now
- **Hardware collection script:** `uv run scripts/collect_hw_info.py --hostname <server>`
- **Node exporter on kopis:** http://localhost:9100/metrics
- **SSH access to kopis:** Verified working
- **Python environment:** Ready for scripting

### What Needs Attention
- **Ansible inventory parsing:** Not working yet
- **Multi-server connectivity:** Needs testing
- **NetBox integration:** Needs API configuration
- **Prometheus setup:** Needs installation and config

## 📋 PRIORITY TASKS FOR NEXT SESSION

1. **[HIGH]** Fix Ansible inventory parsing issue
2. **[HIGH]** Test SSH connectivity to all 6 servers
3. **[MEDIUM]** Deploy node_exporter to all servers
4. **[MEDIUM]** Set up Prometheus monitoring
5. **[LOW]** Configure NetBox integration

## 🔧 COMMANDS FOR IMMEDIATE USE

### Test Individual Server Connectivity
```bash
# Test kopis (current machine)
ssh -o ConnectTimeout=5 -i ~/.ssh/id_ed25519 mdcb@192.168.1.182 'echo "Connection successful"'

# Test gold (Ubuntu)
ssh -o ConnectTimeout=5 -i ~/.ssh/id_ed25519 sixo@192.168.1.178 'echo "Connection successful"'

# Test iron (Ubuntu)
ssh -o ConnectTimeout=5 -i ~/.ssh/id_rsa sixo@192.168.1.229 'echo "Connection successful"'
```

### Collect Hardware Info
```bash
cd /Users/mdcb/southwall_config
uv run scripts/collect_hw_info.py --hostname <server_name>
```

### Check Node Exporter Status
```bash
curl http://localhost:9100/metrics | head -10
brew services list | grep node_exporter
```

---

**Summary:** The foundation is solid! All servers are identified, tools are installed, and the basic infrastructure is ready. The main blocker is fixing the Ansible inventory parsing, after which we can rapidly deploy monitoring and complete the automation setup.

