# Twingate Southwall - Zero Trust Network Access

## What is This?

This is a **Twingate Connector** deployment that enables secure, zero-trust access to your isolated machines without exposing them to the public internet. Think of it as a modern, software-defined perimeter that replaces traditional VPNs.

## What Does Twingate Do?

Twingate creates a **Zero Trust Network Access (ZTNA)** solution that:

1. **Isolates your machines** - Resources are completely hidden from the internet
2. **Controls access** - Only authorized users/devices can reach specific resources
3. **No public exposure** - No open ports, no attack surface
4. **Split tunneling** - Only traffic to your resources goes through Twingate (not all traffic like traditional VPNs)
5. **Identity-based** - Access tied to user identity, not network location

## How It Works

```
[Your Device] <--encrypted--> [Twingate Cloud] <--encrypted--> [Twingate Connector] <--> [Your Isolated Machines]
```

1. **Connector** (this deployment): Runs on your network, bridges Twingate cloud to your local resources
2. **Twingate Cloud**: Orchestrates connections and enforces policies
3. **Twingate Client**: Installed on devices that need access to your machines

## Current Setup

This directory contains a Docker Compose configuration for deploying a Twingate Connector.

### Configuration File: `docker_compose.yml`

The connector:
- Runs as a Docker container (`twingate/connector:latest`)
- Requires network admin capabilities to route traffic
- Auto-restarts unless manually stopped
- Labels itself with the hostname for identification

### Required Configuration

You need to set:
1. **TWINGATE_NETWORK**: Your Twingate network name (format: `yourname.twingate.com`)
2. **TWINGATE_ACCESS_TOKEN**: Authentication token from Twingate Admin Console

## Getting Started with Twingate Free

### 1. Sign Up
- Go to https://www.twingate.com/
- Sign up for free tier (supports up to 5 users, unlimited resources)

### 2. Set Up Your Network
- Create your network (e.g., `southwall.twingate.com`)
- Navigate to **Settings > Connectors** in the Twingate Admin Console

### 3. Generate Connector Tokens
- Click "Add Connector"
- Choose "Docker" deployment method
- Copy the access token and refresh token (or use the provided docker-compose snippet)

### 4. Configure This Setup
Edit `docker_compose.yml` and replace:
```yaml
TWINGATE_NETWORK=southwall.twingate.com  # Your actual network
TWINGATE_ACCESS_TOKEN=<your-token>        # Token from admin console
```

**Security Note**: Consider using `.envrc` with direnv to manage secrets:
```bash
# .envrc
export TWINGATE_NETWORK="southwall.twingate.com"
export TWINGATE_ACCESS_TOKEN="your-access-token-here"
```

### 5. Deploy the Connector
```bash
docker-compose -f docker_compose.yml up -d
```

### 6. Add Resources
In Twingate Admin Console:
- Go to **Resources**
- Click "Add Resource"
- Specify which machines/services to expose (e.g., SSH on 192.168.1.100:22)
- Assign to your connector
- Set access policies (which users can reach this resource)

### 7. Install Twingate Client
On devices that need access:
- Download client from https://www.twingate.com/download
- Sign in with your Twingate account
- Connect to your network

## Use Cases

### Multiple Machine Isolation
Deploy one connector per location/network segment:
- **Home Lab**: Connector for your home machines
- **Remote Server**: Connector at cloud provider
- **Office**: Connector for office network

Each connector can serve multiple resources behind it.

### Example Architecture
```
Twingate Network: southwall.twingate.com
├── Connector: home-lab (this deployment)
│   ├── Resource: homeserver.local:22 (SSH)
│   ├── Resource: homeserver.local:80 (HTTP)
│   └── Resource: nas.local:445 (SMB)
├── Connector: cloud-us-west
│   └── Resource: 10.0.1.10:22 (SSH)
└── Connector: office
    └── Resource: 192.168.1.0/24 (full subnet)
```

## Commands

### Start Connector
```bash
docker-compose -f docker_compose.yml up -d
```

### Check Status
```bash
docker ps
docker logs twingate-connector
```

### Stop Connector
```bash
docker-compose -f docker_compose.yml down
```

### Update Connector
```bash
docker-compose -f docker_compose.yml pull
docker-compose -f docker_compose.yml up -d
```

## Twingate Free Tier Limits

- ✅ **5 users** included
- ✅ **Unlimited resources**
- ✅ **Unlimited connectors**
- ✅ **Unlimited networks**
- ✅ Core ZTNA features

Perfect for personal use, home labs, and small teams.

## Security Features

1. **No open ports**: Resources don't need public IPs or port forwarding
2. **Least privilege**: Grant access per-resource, per-user
3. **Audit logs**: See who accessed what and when
4. **Device posture**: Can require device checks before granting access
5. **MFA support**: Integrate with your identity provider

## Troubleshooting

### Connector not appearing online
- Check docker logs: `docker logs twingate-connector`
- Verify network name and token are correct
- Ensure outbound HTTPS (443) is allowed on your firewall

### Can't reach resources
- Verify resource is assigned to this connector in Admin Console
- Check access policy grants your user permission
- Ensure connector can reach the resource on your local network
- Try `docker exec -it twingate-connector ping <resource-ip>`

### DNS issues
- Connector needs to resolve local hostnames
- May need to configure custom DNS in docker-compose

## Next Steps

1. ✅ Configure your network name and token in `docker_compose.yml`
2. ✅ Deploy the connector with Docker Compose
3. ✅ Add your first resource in Twingate Admin Console
4. ✅ Install Twingate Client on your device
5. ✅ Test access to your isolated machine

## Resources

- [Twingate Documentation](https://docs.twingate.com/)
- [Connector Setup Guide](https://docs.twingate.com/docs/connectors)
- [Docker Deployment](https://docs.twingate.com/docs/connector-docker)
- [Admin Console](https://southwall.twingate.com/admin) (replace with your network)

---

**Last Updated**: 2025-10-28
**Project**: Southwall - Twingate Zero Trust Access
