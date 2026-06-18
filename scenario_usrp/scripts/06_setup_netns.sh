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

NS1="ue1"
NS2="ue2"
NS3="ue3"

if sudo ip netns list | grep -q "^${NS1}"; then
  echo "  Network namespace '${NS1}' already exists."
else
  sudo ip netns add "${NS1}"
  echo "  Created network namespace '${NS1}'."
fi
if sudo ip netns list | grep -q "^${NS2}"; then
  echo "  Network namespace '${NS2}' already exists."
else
  sudo ip netns add "${NS2}"
  echo "  Created network namespace '${NS2}'."
fi
if sudo ip netns list | grep -q "^${NS3}"; then
  echo "  Network namespace '${NS3}' already exists."
else
  sudo ip netns add "${NS3}"
  echo "  Created network namespace '${NS3}'."
fi

# Add the host route toward the UE subnet through the Open5GS UPF container
echo "  Adding host route for UE subnet (10.45.0.0/16) via Open5GS UPF (10.53.1.2)..."
sudo ip route replace 10.45.0.0/16 via 10.53.1.2 2>/dev/null || true

echo ""
echo "  Active namespaces:"
sudo ip netns list
