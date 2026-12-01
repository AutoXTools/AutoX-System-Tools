#!/bin/sh
# ==============================================================================
# AutoX System Tools - Centralized Runtime Shell Library (autox_lib.sh)
# Target Platform: Mazda Connect CMU FW 74.00.324
# Canonical Location: /tmp/mnt/data_persist/autox/lib/autox_lib.sh
# ==============================================================================

PATH=/bin:/usr/bin:/sbin:/usr/sbin:$PATH
export PATH

# Canonical AutoX Topologies
AUTOX_DIR="/tmp/mnt/data_persist/autox"
AUTOX_LIB_DIR="$AUTOX_DIR/lib"
AUTOX_PLUGINS_DIR="$AUTOX_DIR/plugins"
AUTOX_ENABLED_DIR="$AUTOX_PLUGINS_DIR/enabled"
AUTOX_LOG_DIR="$AUTOX_DIR/logs"
AUTOX_DATA_DIR="$AUTOX_DIR/data"
AUTOX_RECOVERY_DIR="$AUTOX_DIR/recovery"

# Runtime execution operates strictly inside /tmp/mnt/data_persist/autox (Zero USB probing)
AUTOX_USB_ROOT=""
USB_ROOT=""
AUTOX_USB_LOG_DIR=""
USB_LOG_DIR=""

# ------------------------------------------------------------------------------
# 1. Filesystem Remount Primitives (Single Sync Barrier, Zero Fallback Loops)
# ------------------------------------------------------------------------------
cmu_remount_rw() {
    mount -o remount,rw / 2>/dev/null || mount -o rw,remount / 2>/dev/null
    if [ -d "/tmp/mnt/data_persist" ]; then
        mount -o remount,rw /tmp/mnt/data_persist 2>/dev/null || mount -o rw,remount /tmp/mnt/data_persist 2>/dev/null
    fi
}

cmu_verify_persist_rw() {
    cmu_remount_rw
    mkdir -p "$AUTOX_RECOVERY_DIR" 2>/dev/null
    if touch "$AUTOX_DIR/.rw_probe" 2>/dev/null; then
        rm -f "$AUTOX_DIR/.rw_probe" 2>/dev/null
        return 0
    fi
    return 1
}

cmu_remount_ro() {
    sync
    mount -o remount,ro / 2>/dev/null || mount -o ro,remount / 2>/dev/null
}

# ------------------------------------------------------------------------------
# 2. Mazda Native Hardware Watchdog GPIO Primitives (Validated Single Path)
# ------------------------------------------------------------------------------
mazda_watchdog_disable() {
    if [ -f "/sys/class/gpio/Watchdog Disable/value" ]; then
        echo 1 > "/sys/class/gpio/Watchdog Disable/value" 2>/dev/null
    fi
}

mazda_watchdog_enable() {
    if [ -f "/sys/class/gpio/Watchdog Disable/value" ]; then
        echo 0 > "/sys/class/gpio/Watchdog Disable/value" 2>/dev/null
    fi
}

# ------------------------------------------------------------------------------
# 3. Process Concurrency & Lock Management
# ------------------------------------------------------------------------------
autox_acquire_lock() {
    _LOCK="${1:-/tmp/autox.lock}"
    if [ -f "$_LOCK" ]; then
        _PID=$(cat "$_LOCK" 2>/dev/null)
        if [ -n "$_PID" ] && kill -0 "$_PID" 2>/dev/null; then
            echo "[BUSY] Another process ($_PID) holds lock $_LOCK."
            exit 2
        fi
    fi
    echo "$$" > "$_LOCK"
}

autox_release_lock() {
    _LOCK="${1:-/tmp/autox.lock}"
    rm -f "$_LOCK" 2>/dev/null
}

# Compatibility aliases for legacy plugins
acquire_lock() {
    autox_acquire_lock "${LOCK_FILE:-/tmp/autox_${PLUGIN_ID:-plugin}.lock}"
}

release_lock() {
    autox_release_lock "${LOCK_FILE:-/tmp/autox_${PLUGIN_ID:-plugin}.lock}"
}

# ------------------------------------------------------------------------------
# 4. Dual-Vault Logging Subsystem (NAND Flash & USB with 51.2KB log rotation)
# ------------------------------------------------------------------------------
autox_log() {
    _PID_TAG="${1:-system}"
    _MESSAGE="$2"
    _TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "BOOT")
    _FORMATTED="[$_TIMESTAMP] $_MESSAGE"
    echo "$_FORMATTED"

    if [ -d "$AUTOX_LOG_DIR" ] && touch "$AUTOX_LOG_DIR/.wprobe" 2>/dev/null; then
        rm -f "$AUTOX_LOG_DIR/.wprobe" 2>/dev/null
        _NAND_LOG="$AUTOX_LOG_DIR/${_PID_TAG}_service.log"
        echo "$_FORMATTED" >> "$_NAND_LOG" 2>/dev/null
        if [ -f "$_NAND_LOG" ] && [ "$(wc -c < "$_NAND_LOG" 2>/dev/null || echo 0)" -gt 51200 ]; then
            tail -n 50 "$_NAND_LOG" > "$_NAND_LOG.tmp" 2>/dev/null && mv -f "$_NAND_LOG.tmp" "$_NAND_LOG" 2>/dev/null
        fi
    fi
}

# Compatibility alias for legacy plugin log_event() calls
log_event() {
    autox_log "${PLUGIN_ID:-${ID:-system}}" "$1"
}

# ------------------------------------------------------------------------------
# 5. Surgical File Backup, Deploy, Replace & Restore Primitives
# ------------------------------------------------------------------------------
autox_backup_file() {
    _SRC="$1"
    _ORG="${_SRC}.org"
    if [ -f "$_SRC" ] && [ ! -f "$_ORG" ]; then
        cp -p "$_SRC" "$_ORG" 2>/dev/null || cp "$_SRC" "$_ORG"
        autox_log "${PLUGIN_ID:-${ID:-system}}" "[BACKUP] Backing up original file: $_SRC -> $_ORG"
    fi
}

autox_restore_file() {
    _SRC="$1"
    _ORG="${_SRC}.org"
    if [ -f "$_ORG" ]; then
        mv -f "$_ORG" "$_SRC" 2>/dev/null || cp -f "$_ORG" "$_SRC"
        autox_log "${PLUGIN_ID:-${ID:-system}}" "[RESTORE] Restoring original file: $_ORG -> $_SRC"
    fi
}

autox_deploy_file() {
    _SRC="$1"
    _DEST="$2"
    _DIR=$(dirname "$_DEST")
    [ ! -d "$_DIR" ] && mkdir -p "$_DIR" 2>/dev/null
    cp -f "$_SRC" "$_DEST"
    autox_log "${PLUGIN_ID:-${ID:-system}}" "[FILE] Deployed file: $_DEST"
}

autox_replace_file() {
    _SRC="$1"
    _DEST="$2"
    autox_backup_file "$_DEST"
    cp -f "$_SRC" "$_DEST"
    autox_log "${PLUGIN_ID:-${ID:-system}}" "[REPLACE] Replaced file: $_DEST"
}

autox_remove_file() {
    _TARGET="$1"
    if [ -f "$_TARGET" ] || [ -h "$_TARGET" ]; then
        rm -f "$_TARGET" 2>/dev/null
        autox_log "${PLUGIN_ID:-${ID:-system}}" "[REMOVE] Removed file: $_TARGET"
    fi
}

# Compatibility aliases
backup_file() { autox_backup_file "$1"; }
restore_file() { autox_restore_file "$1"; }
deploy_file() { autox_deploy_file "$1" "$2"; }
replace_file() { autox_replace_file "$1" "$2"; }
remove_file() { autox_remove_file "$1"; }

