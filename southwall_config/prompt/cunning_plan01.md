You are an expert DevOps assistant. I want you to configure my Mac workstation as the control node for managing my homelab called Southwall, which consists of:
- 4 Ubuntu bare-metal servers
- 2 macOS (Apple Silicon) servers

## Objectives:
1. Install and configure the following tools:
   - [ ] Ansible (for provisioning and config management)
   - [ ] NetBox CLI tools or API client (to manage inventory)
   - [ ] Prometheus-compatible tooling (node_exporter for Linux, alternatives for macOS)
   - [ ] Python + uv for scripting utilities
   - [ ] Optional: tool to pull `lshw`, `dmidecode`, `lsblk` from Linux machines and relevant hardware info from macOS

## Assumptions:
- My Mac runs macOS (Apple Silicon or Intel)
- I use Homebrew as my package manager
- I use Warp terminal and have Claude available as an assistant
- I have sudo access and basic Git/Python installed
- Target machines are reachable via SSH

## Tasks:
1. Use Homebrew to install Ansible, Python 3.12+, and `uv`
2. Create a directory structure under `~/southwall_control` like:

   ~/southwall_control/
   ├── ansible/
   │   ├── inventory/
   │   └── playbooks/
   ├── netbox/
   │   └── scripts/
   ├── metrics/
   │   ├── prometheus.yml
   │   └── exporters/
   ├── scripts/
   │   └── collect_hw_info.py
   └── ssh/
       └── deploy_keys/

3. For each Southwall server:
   - Check if any of my existing public SSH keys (from `~/.ssh/*.pub`) are authorized in `~/.ssh/authorized_keys`
   - If not, prompt me to confirm which key to use and replicate it to that server
   - If no key should be reused, generate a new SSH keypair and install it
   - Store metadata on key usage per server in `ssh/key_registry.yaml`

4. Initialize a Python environment (using `uv`) with `requests` and `pyyaml`
5. Set up NetBox API access for automation (token-based)
6. Create a cross-platform `collect_hw_info.py` script that:
   - Uses `lshw`, `lsblk`, and `dmidecode` on Ubuntu
   - Uses `system_profiler`, `sysctl`, and `diskutil` on macOS
   - Saves YAML snapshots to `~/southwall_control/inventory_snapshots/`

Please output one terminal command at a time and confirm after each successful step. Ask me to validate any server-specific info like IPs or credentials before proceeding.
