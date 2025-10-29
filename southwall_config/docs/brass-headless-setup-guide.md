# Brass Server Headless Setup Guide

**Purpose:** Configure brass server for headless operation with SSH (port 22) and VNC access

## 🔧 Prerequisites
- Physical access to brass server initially
- Network connectivity to 192.168.1.30
- SSH key access configured

## 📋 Manual Setup Steps (If Ansible Can't Connect)

### 1. Initial Physical Setup
```bash
# Connect monitor and keyboard to brass
# Boot into Ubuntu
# Log in as sixo user

# Enable SSH service
sudo systemctl enable ssh
sudo systemctl start ssh

# Install required packages
sudo apt update
sudo apt install -y openssh-server x11vnc xvfb fluxbox xinit net-tools htop curl wget ufw
```

### 2. SSH Configuration (Port 22)
```bash
# Backup current SSH config
sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup

# Create new SSH configuration
sudo tee /etc/ssh/sshd_config << 'EOF'
# SSH Configuration for Brass Server - Headless Operation
Port 22
Protocol 2

# Authentication
PermitRootLogin no
PasswordAuthentication no
PermitEmptyPasswords no
ChallengeResponseAuthentication no
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys

# Security Settings
X11Forwarding yes
X11DisplayOffset 10
X11UseLocalhost no
PrintMotd no
AcceptEnv LANG LC_*
Subsystem sftp /usr/lib/openssh/sftp-server

# Connection Settings
ClientAliveInterval 120
ClientAliveCountMax 3
MaxAuthTries 3
MaxSessions 10

# Logging
SyslogFacility AUTH
LogLevel INFO
EOF

# Restart SSH service
sudo systemctl restart ssh
```

### 3. VNC Setup Scripts
```bash
# Create VNC startup script
sudo tee /usr/local/bin/start-vnc.sh << 'EOF'
#!/bin/bash
# VNC Startup Script for Brass Server

# Kill any existing VNC sessions
pkill -f x11vnc
pkill -f Xvfb

# Start virtual display
Xvfb :0 -screen 0 1920x1080x24 -ac +extension GLX +render -noreset &
sleep 2

# Set DISPLAY environment variable
export DISPLAY=:0

# Start window manager
fluxbox &
sleep 2

# Start VNC server
x11vnc -display :0 -forever -usepw -create -rfbport 5900 &

echo "VNC server started on display :0, port 5900"
echo "Connect with: vncviewer 192.168.1.30:5900"
EOF

sudo chmod +x /usr/local/bin/start-vnc.sh
```

### 4. VNC Password Setup
```bash
# Set VNC password for user
x11vnc -storepasswd
# Enter a secure password when prompted
```

### 5. VNC Systemd Service
```bash
# Create systemd service for VNC
sudo tee /etc/systemd/system/vnc-headless.service << 'EOF'
[Unit]
Description=VNC Headless Server
After=network.target

[Service]
Type=forking
User=sixo
Environment=USER=sixo
Environment=HOME=/home/sixo
ExecStart=/usr/local/bin/start-vnc.sh
ExecStop=/usr/bin/pkill -f x11vnc
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

# Enable VNC service
sudo systemctl daemon-reload
sudo systemctl enable vnc-headless
sudo systemctl start vnc-headless
```

### 6. Firewall Configuration
```bash
# Configure UFW firewall
sudo ufw --force reset
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp comment 'SSH'
sudo ufw allow 5900/tcp comment 'VNC'
sudo ufw allow 9100/tcp comment 'Node Exporter'
sudo ufw --force enable

# Check firewall status
sudo ufw status verbose
```

### 7. SSH Key Deployment
```bash
# Ensure SSH directory exists
mkdir -p ~/.ssh
chmod 700 ~/.ssh

# Add your public key to authorized_keys
# From your control machine (mace), copy the public key:
# ssh-copy-id -i ~/.ssh/id_rsa.pub sixo@192.168.1.30

# Or manually add the key:
# echo "your-public-key-here" >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

## 🚀 Automated Setup (Once SSH is Working)

Once SSH connectivity is established, run the Ansible playbook:

```bash
# From the control node (mace)
cd /Users/mdcb/southwall_config

# Test connectivity
ansible brass -m ping

# Run the headless setup playbook
ansible-playbook ansible/playbooks/brass-headless-setup.yml

# Apply standard software packages
ansible-playbook ansible/playbooks/software-standards.yml

# Apply system configuration
ansible-playbook ansible/playbooks/system-config.yml
```

## 🔍 Verification Steps

### SSH Access
```bash
# Test SSH connection from control node
ssh sixo@192.168.1.30

# Should connect without prompting for password
```

### VNC Access
```bash
# Check VNC service status
sudo systemctl status vnc-headless

# Test VNC connection from any machine with VNC viewer
vncviewer 192.168.1.30:5900
```

### Monitoring
```bash
# Check node_exporter status
curl http://192.168.1.30:9100/metrics | head -10

# Verify in Prometheus (if running)
# Navigate to Prometheus UI and check for brass target
```

### Firewall Verification
```bash
# Check firewall rules
sudo ufw status numbered

# Should show:
# [ 1] 22/tcp         ALLOW IN    SSH
# [ 2] 5900/tcp       ALLOW IN    VNC  
# [ 3] 9100/tcp       ALLOW IN    Node Exporter
```

## 🔧 Troubleshooting

### SSH Issues
- Verify SSH service: `sudo systemctl status ssh`
- Check SSH logs: `sudo journalctl -u ssh`
- Test local connection: `ssh localhost`

### VNC Issues
- Check VNC service: `sudo systemctl status vnc-headless`
- View VNC logs: `sudo journalctl -u vnc-headless`
- Manual start: `/usr/local/bin/start-vnc.sh`

### Network Issues
- Check IP configuration: `ip addr show`
- Test connectivity: `ping 192.168.1.1`
- Verify firewall: `sudo ufw status`

## 📊 Final Status

Once setup is complete, brass should be:
- ✅ Accessible via SSH on port 22
- ✅ Accessible via VNC on port 5900  
- ✅ Running node_exporter on port 9100
- ✅ Firewall configured and enabled
- ✅ Ready for Ansible automation

## 🎯 Integration with Homelab

After successful setup:
1. brass will appear in monitoring (Prometheus/Grafana)
2. brass can be managed via Ansible playbooks
3. brass will be part of the standardized homelab infrastructure
4. Remote access available without physical console
