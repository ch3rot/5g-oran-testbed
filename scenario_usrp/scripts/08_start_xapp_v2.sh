#!/bin/bash
# =============================================================================
# Deprecated: 08_start_xapp_v2.sh — Start network_monitor_xapp
# =============================================================================
# This script is deprecated because only one native version of the xApp is used.
# Running the unified native network_monitor_xapp instead.
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "Warning: 08_start_xapp_v2.sh is deprecated. Running 08_start_xapp.sh instead."
exec bash "${SCRIPT_DIR}/08_start_xapp.sh" "$@"
