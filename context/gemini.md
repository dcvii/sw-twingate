# TWINGATE Project Setup

This directory contains the configuration and control files for the TWINGATE project, which appears to be a "Southwall Homelab" environment. The setup is divided into two main parts: `southwall_config` and `southwall_control`.

## `southwall_config`

This directory contains the necessary files to set up and run a NetBox instance using Docker. NetBox is an IP address management (IPAM) and data center infrastructure management (DCIM) tool.

To start the NetBox instance, you can run the following command from the `southwall_config` directory:

```bash
docker-compose up -d
```

## `southwall_control`

This directory contains the Ansible playbooks and other scripts for managing the servers in the Southwall Homelab. It is designed to be the central control point for the entire infrastructure.

Before you can use the Ansible playbooks, you will need to:

1.  **Configure the Ansible inventory:** The inventory file (`southwall_control/ansible/inventory/hosts.yml`) needs to be updated with the hostnames and IP addresses of your servers.
2.  **Set up SSH access:** The `southwall_control/README.md` file provides detailed instructions on how to set up SSH key management.
3.  **Configure NetBox integration:** The `southwall_control/netbox/config.yaml` file needs to be updated with the URL and API token for your NetBox instance.

## `ANSIBLE`

This directory contains Ansible-related tutorials and examples. It is not directly part of the Southwall Homelab setup, but it may be a useful reference.

## Project Status (Latest Update 2025-10-28 Evening)

**Session Complete**: Infrastructure validated, Vault deployed, NetBox prepared

- **2025-10-28 Evening**: Successfully validated 3 Ubuntu servers (brass, iron, gold) via Ansible
- **2025-10-28 Evening**: Updated `iron` server IP from 192.168.1.38 to 192.168.1.236 in inventory
- **2025-10-28 Evening**: Deployed HashiCorp Vault 1.21.0 on iron (native systemd, operational)
- **2025-10-28 Evening**: Configured Vault with NetBox secrets (7 passwords generated)
- **2025-10-28 Evening**: Identified 3 critical security vulnerabilities (PostgreSQL, RDP, Samba exposed)
- **2025-10-28 Evening**: Created comprehensive remediation plan with firewall rules
- **2025-10-28 Evening**: Designated gold as NetBox host (deployment ready for morning)

**Server Roles Finalized**:
- **iron** (192.168.1.236): Vault secrets server (dedicated)
- **gold** (192.168.1.178): Application server + Twingate connector + NetBox host
- **brass** (192.168.1.30): Desktop services (RDP, file sharing)

## Next Steps

1.  Review the `southwall_control/README.md` file for detailed instructions on how to configure the control node and manage the homelab.
2.  Update the configuration files in `southwall_control` with your specific server and NetBox details.
3.  Start the NetBox instance using `docker-compose` from the `southwall_config` directory.
4.  Run the Ansible playbooks from the `southwall_control` directory to provision and manage your servers.