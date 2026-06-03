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
  echo "  Network namespace '${NS}' already exists — nothing to do."
else
  sudo ip netns add "${NS}"
  echo "  Created network namespace '${NS}'."
fi

echo ""
echo "  Active namespaces:"
sudo ip netns list
