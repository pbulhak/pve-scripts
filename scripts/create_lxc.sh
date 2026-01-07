#!/bin/bash

# Source the environment variables from the .env file
if [ -f ../.env ]; then
  source ../.env
else
  echo "Error: .env file not found. Please create one based on .env.example."
  exit 1
fi

echo "Starting LXC creation (ID: $LXC_ID, Hostname: $HOSTNAME)..."

# 1. Check if the LXC already exists
if pct status $LXC_ID &>/dev/null; then
    echo "LXC $LXC_ID ($HOSTNAME) already exists. Skipping creation."
else
    # 2. Check if the template file exists (local check on Proxmox host)
    if [ ! -f "$TEMPLATE_PATH" ]; then
        echo "Error: LXC template file '$TEMPLATE_PATH' not found."
        echo "Please ensure the NAS share is mounted and the path is correct."
        exit 1
    fi

    # 3. Create the LXC container
    echo "Creating LXC $LXC_ID with template $TEMPLATE_PATH..."
    pct create $LXC_ID "$TEMPLATE_PATH" \
        --hostname $HOSTNAME \
        --memory $MEMORY \
        --swap $SWAP \
        --rootfs $STORAGE_POOL:$DISK_SIZE \
        --cores $CORE_COUNT \
        --net0 name=eth0,bridge=$BRIDGE,ip=$IP_ADDRESS,gw=$GATEWAY \
        --nameserver $DNS_SERVER \
        --onboot 1 # Start automatically on boot

    if [ $? -eq 0 ]; then
        echo "LXC $LXC_ID ($HOSTNAME) created successfully."
        echo "You might want to set a root password for the new LXC: 'pct enter $LXC_ID && passwd'"
        echo "Then start it: 'pct start $LXC_ID'"
    else
        echo "Error: Failed to create LXC $LXC_ID."
        exit 1
    fi
fi

echo "LXC creation script finished."
