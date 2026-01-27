#!/bin/bash
set -e

# This script configures an LXC container with a specific UID/GID mapping
# and a shared mount point using identifiers like mp0, mp1, etc.

# --- Sourcing and Validation ---
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

if [ -f "$SCRIPT_DIR/../.env" ]; then
  source "$SCRIPT_DIR/../.env"
else
  echo "Error: .env file not found. Please create one."
  exit 1
fi

LXC_ID="$1"
MP_KEY="$2"

if [ -z "$LXC_ID" ] || [ -z "$MP_KEY" ]; then
  echo "Usage: $0 <LXC_ID> <MP_KEY>"
  echo "Example: $0 102 mp0"
  echo "Example: $0 102 mp1"
  exit 1
fi

# Validate that MP_KEY starts with 'mp' followed by a number
if ! [[ "$MP_KEY" =~ ^mp[0-9]+$ ]]; then
   echo "Error: MP_KEY must follow the pattern mp0, mp1, mp2... (current value: $MP_KEY)"
   exit 1
fi

if ! pct status "$LXC_ID" &>/dev/null; then
  echo "Error: LXC with ID '$LXC_ID' does not exist."
  exit 1
fi

echo "--- Configuring Mount Point ${MP_KEY} for LXC $LXC_ID ---"
echo "Host Path:  $SHARED_NFS_HOST_PATH"
echo "Guest Path: $SHARED_NFS_GUEST_PATH"

# --- Main Logic ---

# 1. Stop the container
echo "Stopping LXC $LXC_ID (if running)..."
pct stop "$LXC_ID" || true

# 2. Modify LXC config file (Refresh ID Mappings)
LXC_CONF="/etc/pve/lxc/${LXC_ID}.conf"
echo "Refreshing ID mappings in: $LXC_CONF"

# Remove any existing idmap entries to ensure clean state
sed -i '/^lxc.idmap:/d' "$LXC_CONF"

# Append idmap entries
cat <<EOF >> "$LXC_CONF"
lxc.idmap: u 0 100000 1000
lxc.idmap: g 0 100000 1000
lxc.idmap: u 1000 ${PUID} 1
lxc.idmap: g 1000 ${PGID} 1
lxc.idmap: u 1001 101001 64535
lxc.idmap: g 1001 101001 64535
EOF

# 3. Add the mount point using pct set
# Remove the specific mp entry manually first to ensure cleanliness
sed -i "/^${MP_KEY}:/d" "$LXC_CONF"

echo "Setting ${MP_KEY} using 'pct set'..."
# Use indirect variable notation to pass the --mpX flag to pct set
pct set "$LXC_ID" --"$MP_KEY" "${SHARED_NFS_HOST_PATH},mp=${SHARED_NFS_GUEST_PATH}"

echo "Mount point ${MP_KEY} configured."

# 4. Start the container
echo "Starting LXC $LXC_ID..."
pct start "$LXC_ID"

echo "--- LXC $LXC_ID configuration complete. ---"
