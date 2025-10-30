#!/bin/bash
#
# Create NetBox API Token with Write Permissions
#
# This script creates a new API token via NetBox's Django shell
# with full read/write permissions.
#
# Usage:
#   ssh sixo@192.168.1.131 'bash -s' < scripts/create-netbox-write-token.sh
#

echo "Creating NetBox API token with write permissions..."
echo ""

# Run Django shell command to create token
docker exec -i southwall_config-netbox-1 python /opt/netbox/netbox/manage.py shell <<'EOF'
from users.models import Token
from django.contrib.auth import get_user_model

User = get_user_model()

# Get the admin user
try:
    user = User.objects.get(username='admin')
    print(f"Found user: {user.username}")

    # Check for existing token
    existing_tokens = Token.objects.filter(user=user, write_enabled=True)

    if existing_tokens.exists():
        token = existing_tokens.first()
        print(f"Found existing write-enabled token")
        print(f"Token: {token.key}")
    else:
        # Create new token with write permissions
        token = Token.objects.create(
            user=user,
            write_enabled=True,
            description='API token for Ansible automation - created by sync script'
        )
        print(f"Created new write-enabled token")
        print(f"Token: {token.key}")

    print("")
    print("=" * 60)
    print("Add this token to Vault:")
    print("=" * 60)
    print("")
    print(f"vault kv put kv/api-tokens/netbox-write token={token.key}")
    print("")
    print("Or export directly:")
    print("")
    print(f"export NETBOX_TOKEN={token.key}")
    print("")

except User.DoesNotExist:
    print("Error: Admin user not found")
    print("Available users:")
    for u in User.objects.all():
        print(f"  - {u.username}")
EOF

echo ""
echo "Done!"
