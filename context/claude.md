# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Purpose

This repository serves two distinct purposes:

1. **Twingate Southwall** (root): A Twingate Connector deployment for Zero Trust Network Access (ZTNA)
2. **AI in the Terminal Guide** (doc/ai-in-the-terminal): Comprehensive documentation companion for NetworkChuck's video on terminal-based AI tools

## Project Architecture

### Twingate Connector (Root)

This is an infrastructure deployment project, not a development codebase. The primary artifact is `docker_compose.yml`, which deploys a Twingate Connector that:

- Acts as a bridge between Twingate's cloud service and local network resources
- Enables zero-trust access to isolated machines without public internet exposure
- Runs as a Docker container with network admin capabilities (NET_ADMIN)
- Requires configuration of TWINGATE_NETWORK and TWINGATE_ACCESS_TOKEN

**Architecture Flow:**
```
[User Device + Twingate Client] <-> [Twingate Cloud] <-> [Connector (this)] <-> [Isolated Machines]
```

### AI in the Terminal Guide (doc/ai-in-the-terminal)

A documentation repository organized as a companion guide for a video tutorial. It has its own git repository and is independent from the root project. Contains comprehensive guides for using Gemini CLI, Claude Code, Codex, and opencode in terminal workflows.

## Common Commands

### Twingate Connector Management

```bash
# Deploy the connector
docker-compose -f docker_compose.yml up -d

# Check status
docker ps
docker logs twingate-connector

# Stop connector
docker-compose -f docker_compose.yml down

# Update connector to latest version
docker-compose -f docker_compose.yml pull
docker-compose -f docker_compose.yml up -d

# Test connectivity to a resource from within the connector
docker exec -it twingate-connector ping <resource-ip>
```

### Configuration

Before deployment, edit `docker_compose.yml` to set:
- TWINGATE_NETWORK: Your Twingate network (e.g., southwall.twingate.com)
- TWINGATE_ACCESS_TOKEN: Token from Twingate Admin Console

**Security Note:** Tokens should be managed via environment variables or `.envrc` with direnv, not committed to the repository.

## Repository Structure

```
.
├── docker_compose.yml          # Twingate Connector configuration
├── README.md                   # Main project documentation
├── agents/                     # Empty directory (reserved for future use)
├── context/                    # Empty directory (reserved for future use)
├── prompt/                     # Status reports and project tracking
│   └── status_*.md            # Historical project status snapshots
└── doc/
    └── ai-in-the-terminal/    # Independent git repository with its own .git
        ├── README.md          # Guide structure and overview
        └── docs/              # Detailed guides (01-16)
```

## Key Concepts

### Zero Trust Network Access (ZTNA)

This deployment implements ZTNA principles:
- Resources are completely hidden from the internet (no open ports)
- Access is identity-based, not network location-based
- Least privilege access per-resource, per-user
- Split tunneling (only traffic to managed resources goes through Twingate)

### Twingate Free Tier Limits

- 5 users included
- Unlimited resources, connectors, and networks
- Suitable for personal use, home labs, and small teams

## Common Issues

### Connector not appearing online
- Check logs: `docker logs twingate-connector`
- Verify TWINGATE_NETWORK and TWINGATE_ACCESS_TOKEN are correct
- Ensure outbound HTTPS (port 443) is allowed

### Cannot reach resources
- Verify resource is assigned to this connector in Twingate Admin Console
- Check access policy grants your user permission
- Ensure connector can reach the resource: `docker exec -it twingate-connector ping <resource-ip>`

### DNS resolution issues
- Connector needs to resolve local hostnames
- May need to configure custom DNS servers in docker-compose environment

## Important Notes

- This is an infrastructure deployment project, not a software development codebase
- No build, test, or compile steps are required
- Changes to docker_compose.yml require container restart to take effect
- The connector requires NET_ADMIN capability for IP forwarding and traffic routing
- All configuration happens via environment variables in docker_compose.yml
- The doc/ai-in-the-terminal directory is a separate project with its own git repository

---

## Project History

### Status Report - Twingate Southwall Analysis

**Date**: 2025-10-28 16:27 PST
**Project**: Twingate Southwall - Zero Trust Network Access

#### Completed Tasks

##### ✅ Analysis of Twingate Setup
- Reviewed `docker_compose.yml` configuration
- Identified this as a Twingate Connector deployment for Zero Trust Network Access

##### ✅ Created Comprehensive README
- Documented what Twingate does and how it works
- Explained the connector's role in the architecture
- Provided step-by-step setup guide for Twingate Free tier
- Included use cases for isolating multiple machines
- Added commands for deployment and management
- Documented free tier limits (5 users, unlimited resources/connectors)
- Added troubleshooting section
- Included security best practices with `.envrc` for secrets management

#### Key Findings

##### What This Setup Does
Your `docker_compose.yml` deploys a **Twingate Connector** that:
1. Acts as a bridge between Twingate's cloud service and your local network
2. Enables zero-trust access to isolated machines without exposing them to the internet
3. Requires configuration of network name and access tokens
4. Runs with network admin capabilities for traffic routing

##### Architecture
```
[Your Device + Twingate Client] ↔ [Twingate Cloud] ↔ [This Connector] ↔ [Your Isolated Machines]
```

##### Next Steps for User
1. Sign up for Twingate Free (if not already done)
2. Generate connector tokens from Twingate Admin Console
3. Configure `docker_compose.yml` with actual network name and tokens
4. Deploy with: `docker-compose -f docker_compose.yml up -d`
5. Add resources (machines) via Twingate Admin Console
6. Install Twingate Client on devices needing access

#### Files Modified/Created
- ✅ Created: `README.md` - Comprehensive documentation
- ✅ Created: `prompt/status_2025-10-28_1627.md` - This status report

#### Status
**COMPLETE** - Documentation ready for deployment
