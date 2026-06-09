#!/bin/bash
# =============================================================================
# 06_setup_netns_multi.sh — Create network namespaces for all three UEs
# =============================================================================
# Run this once prior to launching the UEs.
# =============================================================================

for NS in ue1 ue2 ue3; do
  if sudo ip netns list | grep -q "^${NS}"; then
    echo "  Network namespace '${NS}' already exists."
  else
    sudo ip netns add "${NS}"
    echo "  Created network namespace '${NS}'."
  fi
done

# Add the host route toward the UE subnet through the Open5GS UPF container
echo "  Adding host route for UE subnet (10.45.0.0/16) via Open5GS UPF (10.53.1.2)..."
sudo ip route replace 10.45.0.0/16 via 10.53.1.2 2>/dev/null || true

echo ""
echo "  Active namespaces:"
sudo ip netns list
