#!/bin/bash
# =============================================================================
# 06_setup_netns.sh — Create UE network namespace (one-time setup)
# =============================================================================
# Creates the "ue1" network namespace used by srsUE to isolate the UE's
# virtual network interface (tun_srsue) from the host network.
#
# This only needs to be run ONCE. The namespace persists across reboots
# until explicitly deleted.
#
# To check: sudo ip netns list
# To delete: sudo ip netns del ue1
# =============================================================================

NS="ue1"

if sudo ip netns list | grep -q "^${NS}"; then
  echo "  Network namespace '${NS}' already exists."
else
  sudo ip netns add "${NS}"
  echo "  Created network namespace '${NS}'."
fi

# Add the host route toward the UE subnet through the Open5GS UPF container
echo "  Adding host route for UE subnet (10.45.0.0/16) via Open5GS UPF (10.53.1.2)..."
sudo ip route replace 10.45.0.0/16 via 10.53.1.2 2>/dev/null || true

echo ""
echo "  Active namespaces:"
sudo ip netns list
