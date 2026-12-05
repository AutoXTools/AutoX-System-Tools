#!/bin/sh
# ==============================================================================
# AutoX USB Autorun & Collision-Free Daemon Orchestrator
# Target: Mazda Connect CMU (FW v55-v74 / Linux ARM i.MX6)
# ==============================================================================

# Ensure standard system binary search paths for terminal and background daemon shells
PATH=/bin:/usr/bin:/sbin:/usr/sbin:$PATH
export PATH

# 1. Remount CMU root and persistent storage partitions read-write
mount -o remount,rw / 2>/dev/null || mount -o rw,remount / 2>/dev/null
mount -o remount,rw /tmp/mnt/data_persist 2>/dev/null || mount -o rw,remount /tmp/mnt/data_persist 2>/dev/null

case "$0" in
    /*) SCRIPT_DIR="${0%/*}" ;;
    */*) SCRIPT_DIR="$(cd "${0%/*}" 2>/dev/null && pwd)" ;;
    *) SCRIPT_DIR="$(pwd)" ;;
esac
[ -z "$SCRIPT_DIR" ] && SCRIPT_DIR="$(pwd)"

# Remount USB drive read-write with open permissions
mount -o remount,rw "$SCRIPT_DIR" 2>/dev/null
mount -o remount,rw,umask=000 "$SCRIPT_DIR" 2>/dev/null

# 2. Prime status communication bus (RAM only; zero NAND writes prior to Install confirmation)
_TS=$(date +%s 2>/dev/null || echo "0")
echo "$_TS UNINSTALL STATUS 0 AutoX USB Mounted. Ready for installation." > /tmp/autox_com_bus.tmp 2>/dev/null
mv -f /tmp/autox_com_bus.tmp /tmp/autox_com_bus 2>/dev/null

# 3. Dispatch directly to autoxrun.sh on USB (Handles interactive jci-dialogs or explicit CLI actions)
if [ -f "$SCRIPT_DIR/autox/autoxrun.sh" ]; then
    echo "$$ AutoX USB Session Active ($SCRIPT_DIR)" > /tmp/autox_usb_session.pid 2>/dev/null
    echo "[AutoX Autorun] Dispatching execution to autoxrun.sh..." > /dev/kmsg 2>/dev/null || true
    exec /bin/sh "$SCRIPT_DIR/autox/autoxrun.sh" "$@"
fi

echo "[AutoX Autorun] ERROR: autox/autoxrun.sh not found on USB drive ($SCRIPT_DIR)." > /dev/kmsg 2>/dev/null || true
exit 1