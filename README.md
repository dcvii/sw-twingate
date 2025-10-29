# TWINGATE Project Setup

This directory contains the configuration and control files for the TWINGATE project, which appears to be a "Southwall Homelab" environment. The setup is divided into two main parts: `southwall_config` and `southwall_control`.

## `southwall_config`

This directory contains the necessary files to set up and run a NetBox instance using Docker. NetBox is an IP address management (IPAM) and data center infrastructure management (DCIM) tool.

Before starting the stack, copy `southwall_config/env/netbox.env.example` to `southwall_config/env/netbox.env` and populate the placeholder values with your own secrets. Secrets should **never** be committed—`netbox.env` is now ignored by Git. If you use `direnv`, you can store the sensitive values in a local `.envrc` instead and let it write or template the file.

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

## Project Status

- **2025-10-28:** Successfully connected to the `iron` server via SSH at `192.168.1.236`.
- **2025-10-28:** Updated the `southwall_config/ansible/inventory/hosts.yml` file with the new IP address for the `iron` server.

## Next Steps

1.  Review the `southwall_control/README.md` file for detailed instructions on how to configure the control node and manage the homelab.
2.  Update the configuration files in `southwall_control` with your specific server and NetBox details.
3.  Start the NetBox instance using `docker-compose` from the `southwall_config` directory.
4.  Run the Ansible playbooks from the `southwall_control` directory to provision and manage your servers.
