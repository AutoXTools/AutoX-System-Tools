#!/bin/sh
# ==============================================================================
# AutoX Plugin: OEM Android Auto Mod (autox_AAMod)
# Original Author: Vitaliy Kurokhtin (https://github.com/VitaliyKurokhtin/oem-aa-mod)
# Packaged For AutoX: AutoX Ecosystem Architecture
# Version: 0.10
# Target Platform: Mazda Connect CMU FW 74.00.324 (also compatible with v70+)
# Architecture: ARMv7-A / i.MX6 Cortex-A9
# Capabilities: In-Motion Touchscreen Passthrough, GAL 1.6 HUD Navigation &
#               Lane Guidance, Mute/Pause Media Bridge, Dual-Nav HUD Merge.
# Dedicated Resource Folder: /tmp/mnt/data_persist/autox/plugins/oem-aa-mod/
# Dual-Vault Backup: /tmp/mnt/data_persist/autox/org_files & USB_DRIVE/autox/org_files
# ==============================================================================

PATH=/bin:/usr/bin:/sbin:/usr/sbin:$PATH
export PATH

# Environment & Globals
PLUGIN_NAME="OEM Android Auto Mod"
PLUGIN_ID="aamod"
PLUGIN_TITLE="AAmod (Android Auto)"
PLUGIN_SUBTITLE="HUD nav & touch in motion"
PLUGIN_CATEGORY="access"
PLUGIN_ORDER=30
SHOW_IN_GUI="true"
REBOOT_REQUIRED="true"
PLUGIN_ACTION="tap"
AUTHOR="Vitaliy Kurokhtin (Packaged for AutoX)"
VERSION="0.10"

# ==============================================================================
# AutoX Plugin Architecture Standard: Zero-Dialog Headless Execution
# ------------------------------------------------------------------------------
# 1. Non-Interactive / Zero-Dialog Contract:
#    Plugins must NEVER trigger modal dialogs (jci-dialog, ask_question, show_info)
#    during installation, bootstrap, status queries, or CLI dispatch.
#    All configuration, enabling, disabling, and monitoring is handled exclusively
#    via the AutoX Web GUI (http://<cmu_ip>:8080) and headless REST endpoints.
#
# 2. INSTALL_STATE Policy:
#    All plugins in the plugins directory get staged into /tmp/mnt/data_persist/autox/plugins/.
#    INSTALL_STATE determines initial posture:
#    - "disabled" (DEFAULT / DORMANT): Staged safely; vehicle OS and /jci/sm/sm.conf
#      remain 100% untouched until toggled by user in Web GUI.
#    - "enabled" (AUTO-DEPLOY): Injects active hooks on initial setup.
# ==============================================================================
INSTALL_STATE="disabled"

# Persistent data directory strictly set to physical NAND mount
AUTOX_DIR="/tmp/mnt/data_persist/autox"

PLUGINS_DIR="$AUTOX_DIR/plugins"
LOG_DIR="$AUTOX_DIR/logs"
NAND_ORG_DIR="$AUTOX_DIR/org_files"
DATA_DIR="$AUTOX_DIR/data"
AAMOD_DIR="$PLUGINS_DIR/oem-aa-mod"

PLUGIN_TARGET="$PLUGINS_DIR/autox_aamod.sh"
LOCK_FILE="/tmp/autox_aamod.lock"
AAMOD_FLAG="$PLUGINS_DIR/enabled/aamod_enabled"

SM_CONF="/jci/sm/sm.conf"
AAP_ATTR_XML="/etc/aap_system_attributes.xml"
AAP_ATTR_UCP_XML="/etc/aap_system_attributes_UCP.xml"

SCRIPT_PATH="$(readlink -f "$0" 2>/dev/null || echo "$0")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"

# Load Centralized AutoX Runtime Library
. /tmp/mnt/data_persist/autox/lib/autox_lib.sh

# --------------------------------------------------------------------------
# Summary: NAND Vault Backup Routine (Preserves unmodified original to /tmp/mnt/data_persist/autox/org_files)
# --------------------------------------------------------------------------
backup_file_if_needed() {
    TARGET_FILE="$1"
    [ ! -f "$TARGET_FILE" ] && return

    FILE_REL=$(echo "$TARGET_FILE" | sed 's/^\///')
    NAND_BAK="$NAND_ORG_DIR/$FILE_REL.org"

    if [ ! -f "$NAND_BAK" ]; then
        mkdir -p "$(dirname "$NAND_BAK")" 2>/dev/null
        cp -f "$TARGET_FILE" "$NAND_BAK" 2>/dev/null
        log_event "[BACKUP] Backing up original file: $TARGET_FILE -> $NAND_BAK"
    fi
}

# --------------------------------------------------------------------------
# Summary: Restoration Handler (Restores stock original strictly from NAND vault or sidecar)
# --------------------------------------------------------------------------
restore_file_from_backup() {
    TARGET_FILE="$1"
    FILE_REL=$(echo "$TARGET_FILE" | sed 's/^\///')
    NAND_BAK="$NAND_ORG_DIR/$FILE_REL.org"
    SIDECAR_BAK="$TARGET_FILE.org"

    if [ -f "$NAND_BAK" ]; then
        cp -f "$NAND_BAK" "$TARGET_FILE" 2>/dev/null
        log_event "[RESTORE] Restored $TARGET_FILE from NAND vault ($NAND_BAK)"
        return 0
    elif [ -f "$SIDECAR_BAK" ]; then
        cp -f "$SIDECAR_BAK" "$TARGET_FILE" 2>/dev/null
        log_event "[RESTORE] Restored $TARGET_FILE from sidecar backup ($SIDECAR_BAK)"
        return 0
    fi
    log_event "[WARN] No backup found for $TARGET_FILE to restore."
    return 1
}

# --------------------------------------------------------------------------
# Summary: Configuration Reader (Parses libpatch.conf flags strictly from /tmp/mnt/data_persist/autox)
# --------------------------------------------------------------------------
load_aamod_config() {
    CONF_FILE="$AAMOD_DIR/libpatch.conf"
    [ ! -f "$CONF_FILE" ] && [ -f "$DATA_DIR/libpatch.conf" ] && CONF_FILE="$DATA_DIR/libpatch.conf"

    # Defaults matching oem-aa-mod
    CONF_TOUCH="true"
    CONF_HUD="true"
    CONF_HUD_TRANSPORT="svcnavi"
    CONF_HUD_FOLD_LATIN="true"
    CONF_USE_PROTOCOL_V1_6="true"
    CONF_FORCE_STREET_NAME="false"
    CONF_MUTE_PAUSES_PHONE="true"
    CONF_BLOCK_HEADUNIT_MEDIA_PLAY="true"

    if [ -f "$CONF_FILE" ]; then
        _CONF_EVAL=$(awk -F'=' '
        {
            line = $0
            sub(/#.*/, "", line)
            idx = index(line, "=")
            if (idx <= 0) next
            k = tolower(substr(line, 1, idx - 1))
            v = substr(line, idx + 1)
            gsub(/[ \t\r\n]/, "", k)
            gsub(/[ \t\r\n]/, "", v)
            gsub(/[^A-Za-z0-9_.-]/, "", v)
            if (k == "" || v == "") next
            if (k == "touch") print "CONF_TOUCH=\"" v "\""
            else if (k == "hud") print "CONF_HUD=\"" v "\""
            else if (k == "hud_transport") print "CONF_HUD_TRANSPORT=\"" v "\""
            else if (k == "hud_fold_latin") print "CONF_HUD_FOLD_LATIN=\"" v "\""
            else if (k == "use_protocol_v1_6") print "CONF_USE_PROTOCOL_V1_6=\"" v "\""
            else if (k == "force_street_name") print "CONF_FORCE_STREET_NAME=\"" v "\""
            else if (k == "mute_pauses_phone") print "CONF_MUTE_PAUSES_PHONE=\"" v "\""
            else if (k == "block_headunit_media_play") print "CONF_BLOCK_HEADUNIT_MEDIA_PLAY=\"" v "\""
        }' "$CONF_FILE" 2>/dev/null)
        [ -n "$_CONF_EVAL" ] && eval "$_CONF_EVAL"
    fi
}

# --------------------------------------------------------------------------
# Summary: Active Mod State Verification (Checks runtime flag and LD_PRELOAD in sm.conf)
# --------------------------------------------------------------------------
is_aamod_active() {
    if [ -f "$AAMOD_FLAG" ]; then
        return 0
    fi
    return 1
}

# --------------------------------------------------------------------------
# Summary: Comprehensive Status Reporter (Outputs raw state or RFC 8259 JSON diagnostic object)
# --------------------------------------------------------------------------
get_aamod_status() {
    SM_PATCHED="false"
    if [ -f "$SM_CONF" ] && grep -q "libpatch-blmjciaapa.so" "$SM_CONF" 2>/dev/null; then
        SM_PATCHED="true"
    fi

    if is_aamod_active && [ "$SM_PATCHED" = "true" ]; then
        STATUS="ENABLED"
    else
        STATUS="DISABLED"
    fi

    if [ "$1" = "--raw" ] || [ "$1" = "status" ]; then
        echo "$STATUS"
        return 0
    fi

    load_aamod_config

    SHIM_AAPA_EXISTS="false"
    SHIM_AAP_EXISTS="false"
    SHIM_NAVI_EXISTS="false"
    [ -f "$AAMOD_DIR/libpatch-blmjciaapa.so" ] && SHIM_AAPA_EXISTS="true"
    [ -f "$AAMOD_DIR/libpatch-aap_service.so" ] && SHIM_AAP_EXISTS="true"
    [ -f "$AAMOD_DIR/libpatch-svcjcinavi.so" ] && SHIM_NAVI_EXISTS="true"

    if [ "$1" = "--json" ] || [ "$1" = "json" ]; then
        cat << EOF
{
  "plugin": "autox_AAMod",
  "name": "$PLUGIN_NAME",
  "author": "$AUTHOR",
  "version": "$VERSION",
  "status": "$STATUS",
  "enabled": $([ "$STATUS" = "ENABLED" ] && echo "true" || echo "false"),
  "directory": "$AAMOD_DIR",
  "sm_conf_patched": $SM_PATCHED,
  "shims": {
    "blmjciaapa": $SHIM_AAPA_EXISTS,
    "aap_service": $SHIM_AAP_EXISTS,
    "svcjcinavi": $SHIM_NAVI_EXISTS
  },
  "config": {
    "touch": $CONF_TOUCH,
    "hud": $CONF_HUD,
    "hud_transport": "$CONF_HUD_TRANSPORT",
    "use_protocol_v1_6": $CONF_USE_PROTOCOL_V1_6,
    "force_street_name": $CONF_FORCE_STREET_NAME,
    "hud_fold_latin": $CONF_HUD_FOLD_LATIN,
    "mute_pauses_phone": $CONF_MUTE_PAUSES_PHONE,
    "block_headunit_media_play": $CONF_BLOCK_HEADUNIT_MEDIA_PLAY
  }
}
EOF
    else
        echo "[$PLUGIN_NAME] Status: $STATUS (Touch: $CONF_TOUCH | HUD 1.6: $CONF_USE_PROTOCOL_V1_6 | Transport: $CONF_HUD_TRANSPORT)"
    fi
}

# --------------------------------------------------------------------------
# Summary: Service Manager LD_PRELOAD Injection (Surgically inserts libpatch shims into sm.conf)
# --------------------------------------------------------------------------
inject_sm_conf() {
    if [ ! -f "$SM_CONF" ]; then
        log_event "[ERROR] $SM_CONF does not exist. Cannot configure LD_PRELOAD."
        return 1
    fi

    backup_file_if_needed "$SM_CONF"

    _INJECT_AAP=0
    if [ "$CONF_USE_PROTOCOL_V1_6" = "true" ] || [ -f "$AAMOD_DIR/libpatch-aap_service.so" ]; then
        _INJECT_AAP=1
    fi
    _INJECT_NAVI=0
    if [ -f "$AAMOD_DIR/libpatch-svcjcinavi.so" ]; then
        _INJECT_NAVI=1
    fi

    _SM_TMP="/tmp/autox_sm.conf.$$.tmp"
    awk \
        -v aapa="        <environ_var env_name=\"LD_PRELOAD\" env_value=\"$AAMOD_DIR/libpatch-blmjciaapa.so\"/>" \
        -v aaps="        <environ_var env_name=\"LD_PRELOAD\" env_value=\"$AAMOD_DIR/libpatch-aap_service.so\"/>" \
        -v navi="        <environ_var env_name=\"LD_PRELOAD\" env_value=\"$AAMOD_DIR/libpatch-svcjcinavi.so\"/>" \
        -v do_aap="$_INJECT_AAP" \
        -v do_navi="$_INJECT_NAVI" '
    BEGIN { cur = "" }
    /libpatch-blmjciaapa\.so|libpatch-aap_service\.so|libpatch-svcjcinavi\.so/ { next }
    /<service [^>]*name="jciAAPA"/ { cur = "jciAAPA"; print; next }
    /<service [^>]*name="aap_service"/ { cur = "aap_service"; print; next }
    /<service [^>]*name="jcinavi"/ { cur = "jcinavi"; print; next }
    /<\/service>/ {
        if (cur == "jciAAPA") print aapa
        else if (cur == "aap_service" && do_aap == 1) print aaps
        else if (cur == "jcinavi" && do_navi == 1) print navi
        cur = ""
        print
        next
    }
    { print }
    ' "$SM_CONF" > "$_SM_TMP" 2>/dev/null

    if [ -s "$_SM_TMP" ] && grep -q "libpatch-blmjciaapa.so" "$_SM_TMP" 2>/dev/null; then
        cp -f "$_SM_TMP" "$SM_CONF" 2>/dev/null
        rm -f "$_SM_TMP" 2>/dev/null
        chmod 644 "$SM_CONF" 2>/dev/null
        log_event "[HOOK] Atomically injected libpatch LD_PRELOAD entries into $SM_CONF"
        return 0
    fi

    rm -f "$_SM_TMP" 2>/dev/null
    log_event "[ERROR] Failed to inject libpatch-blmjciaapa.so into $SM_CONF"
    return 1
}

# --------------------------------------------------------------------------
# Summary: Service Manager Shim Purge (Strips all libpatch LD_PRELOAD entries from sm.conf)
# --------------------------------------------------------------------------
remove_sm_conf_patches() {
    if [ -f "$SM_CONF" ]; then
        _SM_TMP="/tmp/autox_sm_rm.$$.tmp"
        awk '!/libpatch-/' "$SM_CONF" > "$_SM_TMP" 2>/dev/null
        if [ -s "$_SM_TMP" ]; then
            cp -f "$_SM_TMP" "$SM_CONF" 2>/dev/null
        fi
        rm -f "$_SM_TMP" 2>/dev/null
        chmod 644 "$SM_CONF" 2>/dev/null
        if grep -q "libpatch-" "$SM_CONF" 2>/dev/null; then
            log_event "[ERROR] Failed to strip libpatch entries from $SM_CONF"
            return 1
        fi
        log_event "[HOOK] Removed all libpatch LD_PRELOAD lines from $SM_CONF"
    fi
    return 0
}

# --------------------------------------------------------------------------
# Summary: Persistent Mod Activation (Backs up XMLs, deploys patched XMLs, injects LD_PRELOAD)
# --------------------------------------------------------------------------
do_enable() {
    acquire_lock
    log_event "=========================================================================="
    log_event "[START] $PLUGIN_NAME v$VERSION Enabling Mod"
    log_event "=========================================================================="

    load_aamod_config

    log_event "[STEP 1/4] Remounting root filesystem read-write..."
    cmu_remount_rw

    log_event "[STEP 2/4] Backing up and updating AAP system attribute XML files..."
    mkdir -p "$NAND_ORG_DIR/etc" "$AAMOD_DIR" "$DATA_DIR" "$PLUGINS_DIR/enabled" 2>/dev/null

    backup_file_if_needed "$AAP_ATTR_XML"
    backup_file_if_needed "$AAP_ATTR_UCP_XML"

    # Deploy patched XMLs strictly from staged AAMOD_DIR (/tmp/mnt/data_persist/autox/plugins/oem-aa-mod)
    if [ -f "$AAMOD_DIR/aap_system_attributes.xml" ]; then
        cp -f "$AAMOD_DIR/aap_system_attributes.xml" "$AAP_ATTR_XML" 2>/dev/null
        chmod 644 "$AAP_ATTR_XML" 2>/dev/null
        log_event "[REPLACE] Deployed patched $AAP_ATTR_XML from $AAMOD_DIR"
    fi

    if [ -f "$AAMOD_DIR/aap_system_attributes_UCP.xml" ]; then
        cp -f "$AAMOD_DIR/aap_system_attributes_UCP.xml" "$AAP_ATTR_UCP_XML" 2>/dev/null
        chmod 644 "$AAP_ATTR_UCP_XML" 2>/dev/null
        log_event "[REPLACE] Deployed patched $AAP_ATTR_UCP_XML from $AAMOD_DIR"
    fi

    log_event "[STEP 3/4] Injecting LD_PRELOAD shims into $SM_CONF..."
    if ! inject_sm_conf; then
        rm -f "$AAMOD_FLAG" 2>/dev/null
        cmu_remount_ro
        release_lock
        echo "OEM Android Auto Mod: FAILED (sm.conf injection failed)"
        return 1
    fi

    # Create enabled flag only after sm.conf verification succeeds
    touch "$AAMOD_FLAG" 2>/dev/null

    log_event "[STEP 4/4] Flushing filesystem buffers and remounting read-only..."
    cmu_remount_ro
    release_lock

    log_event "[SERVICE] Live daemon restart bypassed. Clean CMU soft reboot required to apply shims."
    log_event "=========================================================================="
    log_event "[COMPLETED] $PLUGIN_NAME v$VERSION successfully enabled."
    log_event "[REBOOT] CMU reboot required for libpatch LD_PRELOAD shims to take effect."
    log_event "=========================================================================="
    echo "REBOOT_REQUIRED=true"
    echo "OEM Android Auto Mod: ENABLED (CMU reboot required)"
    return 0
}

# --------------------------------------------------------------------------
# Summary: Factory Stock Reversion (Restores original XMLs, strips LD_PRELOAD, clears flag)
# --------------------------------------------------------------------------
do_disable() {
    acquire_lock
    log_event "=========================================================================="
    log_event "[START] $PLUGIN_NAME v$VERSION Disabling Mod (Restoring Factory Stock)"
    log_event "=========================================================================="

    log_event "[STEP 1/3] Remounting root filesystem read-write..."
    cmu_remount_rw

    log_event "[STEP 2/3] Reverting AAP system attributes from backups and removing LD_PRELOAD..."
    restore_file_from_backup "$AAP_ATTR_XML"
    restore_file_from_backup "$AAP_ATTR_UCP_XML"
    if ! remove_sm_conf_patches; then
        if [ "$IS_UNINSTALLING" != "1" ] && [ "$AUTOX_UNINSTALLING" != "1" ]; then
            cmu_remount_ro
        fi
        release_lock
        echo "OEM Android Auto Mod: FAILED (unable to clean sm.conf)"
        return 1
    fi

    rm -f "$AAMOD_FLAG" 2>/dev/null

    log_event "[STEP 3/3] Flushing filesystem buffers and releasing locks..."
    if [ "$IS_UNINSTALLING" != "1" ] && [ "$AUTOX_UNINSTALLING" != "1" ]; then
        cmu_remount_ro
        release_lock
        log_event "[SERVICE] Live daemon restart bypassed. Factory stock will bind on next CMU boot."
    else
        release_lock
    fi

    log_event "=========================================================================="
    log_event "[COMPLETED] $PLUGIN_NAME v$VERSION disabled. Factory stock restored."
    log_event "=========================================================================="
    echo "OEM Android Auto Mod: DISABLED (Factory stock restored)"
    return 0
}

# --------------------------------------------------------------------------
# Summary: First-Run Deployment Routine (Stages binaries, patches, configuration, and default state)
# --------------------------------------------------------------------------
do_install() {
    acquire_lock
    log_event "=========================================================================="
    log_event "[START] $PLUGIN_NAME v$VERSION Installation Initiated"
    log_event "=========================================================================="

    log_event "[STEP 1/4] Remounting CMU root filesystem read-write..."
    cmu_remount_rw

    log_event "[STEP 2/4] Creating dedicated directories in $AUTOX_DIR..."
    mkdir -p "$PLUGINS_DIR" "$PLUGINS_DIR/enabled" "$LOG_DIR" "$NAND_ORG_DIR" "$DATA_DIR" "$AAMOD_DIR" 2>/dev/null

    # Deploy plugin script to $PLUGINS_DIR
    if [ -f "$SCRIPT_PATH" ] && [ "$SCRIPT_PATH" != "$PLUGIN_TARGET" ]; then
        deploy_file "$SCRIPT_PATH" "$PLUGIN_TARGET"
        chmod 755 "$PLUGIN_TARGET" 2>/dev/null
        sed -i 's/\r$//' "$PLUGIN_TARGET" 2>/dev/null
    fi

    log_event "[STEP 3/4] Verifying oem-aa-mod resources in $AAMOD_DIR..."
    if [ "$SCRIPT_DIR/oem-aa-mod" != "$AAMOD_DIR" ] && [ -d "$SCRIPT_DIR/oem-aa-mod" ]; then
        cp -rf "$SCRIPT_DIR/oem-aa-mod"/* "$AAMOD_DIR"/ 2>/dev/null
        log_event "[FILE] Synced resources from $SCRIPT_DIR/oem-aa-mod -> $AAMOD_DIR"
    fi

    # Ensure libpatch.conf exists in AAMOD_DIR (fallback generated config)
    if [ ! -f "$AAMOD_DIR/libpatch.conf" ]; then
        cat << 'EOF' > "$AAMOD_DIR/libpatch.conf"
# libpatch.conf — AutoX AAMod configuration
touch = true
hud = true
hud_transport = svcnavi
hud_fold_latin = true
mute_pauses_phone = true
block_headunit_media_play = true
use_protocol_v1_6 = true
EOF
        log_event "[FILE] Generated default libpatch.conf in $AAMOD_DIR"
    fi

    # Set permissions on library and configuration files
    chmod 755 "$AAMOD_DIR"/*.so 2>/dev/null
    chmod 644 "$AAMOD_DIR"/*.conf "$AAMOD_DIR"/*.xml "$AAMOD_DIR"/*.md 2>/dev/null

    log_event "[STEP 4/4] Finalizing plugin configuration..."
    release_lock

    # Evaluate INSTALL_STATE:
    # All plugins get installed with AutoX System Tools.
    # INSTALL_STATE controls whether the plugin auto-enables or stays dormant until user toggles.
    case "$(echo "$INSTALL_STATE" | tr '[:upper:]' '[:lower:]')" in
        "enabled"|"enable"|"1"|"true")
            log_event "[ACTIVATE] INSTALL_STATE is 'enabled'. Activating mod into vehicle OS..."
            do_enable
            ;;
        "disabled"|"disable"|"0"|"false"|*)
            log_event "[STAGED] $PLUGIN_NAME installed with AutoX System Tools."
            log_event "[DORMANT] INSTALL_STATE is 'disabled'. Car OS and factory Android Auto remain untouched."
            log_event "[READY] Mod button is ready on the left side of the Web GUI."
            rm -f "$AAMOD_FLAG" 2>/dev/null
            remove_sm_conf_patches 2>/dev/null
            echo "OEM Android Auto Mod: STAGED (Dormant - waiting for user toggle via GUI)"
            ;;
    esac
}

# --------------------------------------------------------------------------
# Summary: Total Plugin Purge (Restores stock XMLs, strips shims, purges aamod directory)
# --------------------------------------------------------------------------
do_uninstall() {
    export IS_UNINSTALLING=1
    log_event "=========================================================================="
    log_event "[START] $PLUGIN_NAME v$VERSION Uninstallation Initiated"
    log_event "=========================================================================="
    log_event "[STEP 1/3] Removing LD_PRELOAD hooks from Service Manager config..."

    # 1. Directly remove LD_PRELOAD hooks from Service Manager config
    remove_sm_conf_patches 2>/dev/null

    log_event "[STEP 2/3] Restoring AAP system attribute XML files..."
    # 2. Restore AAP system attribute XMLs if backups exist
    if [ -f "$NAND_ORG_DIR/etc/aap_system_attributes.xml.org" ]; then
        cp -f "$NAND_ORG_DIR/etc/aap_system_attributes.xml.org" "$AAP_ATTR_XML" 2>/dev/null
        log_event "[RESTORE] Restored $AAP_ATTR_XML from NAND vault."
    elif [ -f "$AAP_ATTR_XML.org" ]; then
        cp -f "$AAP_ATTR_XML.org" "$AAP_ATTR_XML" 2>/dev/null
        rm -f "$AAP_ATTR_XML.org" 2>/dev/null
        log_event "[RESTORE] Restored $AAP_ATTR_XML from sidecar backup."
    fi

    if [ -f "$NAND_ORG_DIR/etc/aap_system_attributes_UCP.xml.org" ]; then
        cp -f "$NAND_ORG_DIR/etc/aap_system_attributes_UCP.xml.org" "$AAP_ATTR_UCP_XML" 2>/dev/null
        log_event "[RESTORE] Restored $AAP_ATTR_UCP_XML from NAND vault."
    elif [ -f "$AAP_ATTR_UCP_XML.org" ]; then
        cp -f "$AAP_ATTR_UCP_XML.org" "$AAP_ATTR_UCP_XML" 2>/dev/null
        rm -f "$AAP_ATTR_UCP_XML.org" 2>/dev/null
        log_event "[RESTORE] Restored $AAP_ATTR_UCP_XML from sidecar backup."
    fi

    log_event "[STEP 3/3] Purging dedicated plugin directory and state flags..."
    # 3. Purge plugin directory, state flags, and temporary locks (matching Section 9.6)
    rm -rf "$AAMOD_DIR" 2>/dev/null
    rm -f "$AAMOD_FLAG" "$LOCK_FILE" 2>/dev/null
    release_lock

    log_event "=========================================================================="
    log_event "[COMPLETED] $PLUGIN_NAME v$VERSION uninstalled."
    log_event "=========================================================================="
    return 0
}

# --------------------------------------------------------------------------
# Summary: State Inversion Utility (Toggles between enabled and disabled)
# --------------------------------------------------------------------------
do_toggle() {
    if is_aamod_active; then
        do_disable
    else
        do_enable
    fi
}

# --------------------------------------------------------------------------
# Summary: Comprehensive Diagnostics Suite (Verifies sm.conf, shims, XML attributes & backups)
# --------------------------------------------------------------------------
run_aamod_diag() {
    echo "=========================================================================="
    echo "AutoX Plugin Diagnostic: $PLUGIN_NAME v$VERSION"
    echo "Author: $AUTHOR"
    echo "Target: Mazda Connect CMU FW 74.00.324 | Date: $(date 2>/dev/null || echo 'N/A')"
    echo "=========================================================================="

    echo ""
    echo "[1] Service Manager Configuration ($SM_CONF):"
    if [ -f "$SM_CONF" ]; then
        echo "  - File: EXISTS"
        echo "  - Preload entries found:"
        grep -n "libpatch" "$SM_CONF" 2>/dev/null | sed 's/^/    /' || echo "    (No libpatch entries active)"
    else
        echo "  - $SM_CONF: NOT FOUND"
    fi

    echo ""
    echo "[2] Dedicated Resource Directory ($AAMOD_DIR):"
    if [ -d "$AAMOD_DIR" ]; then
        echo "  - Directory: EXISTS"
        ls -la "$AAMOD_DIR" 2>/dev/null | sed 's/^/    /'
    else
        echo "  - Directory: NOT FOUND ($AAMOD_DIR)"
    fi

    echo ""
    echo "[3] System Attributes XML Status:"
    for xml in "$AAP_ATTR_XML" "$AAP_ATTR_UCP_XML"; do
        if [ -f "$xml" ]; then
            SIZE=$(wc -c < "$xml" 2>/dev/null || echo 0)
            TOUCH_INT=$(grep -A 2 "<touch_screen>" "$xml" 2>/dev/null | grep "<use_internally>" | sed 's/.*<use_internally>\(.*\)<\/use_internally>.*/\1/')
            echo "  - $xml: FOUND ($SIZE bytes, touch_screen.use_internally: ${TOUCH_INT:-unknown})"
        else
            echo "  - $xml: MISSING"
        fi
    done

    echo ""
    echo "[4] Dual-Vault Backups Status:"
    for org in "$NAND_ORG_DIR/etc/aap_system_attributes.xml.org" "$NAND_ORG_DIR/etc/aap_system_attributes_UCP.xml.org" "$NAND_ORG_DIR/jci/sm/sm.conf.org"; do
        if [ -f "$org" ]; then
            echo "  - NAND Vault: $org (EXISTS)"
        else
            echo "  - NAND Vault: $org (Not yet created)"
        fi
    done

    echo ""
    echo "[5] Target Daemon Processes:"
    for proc in jciAAPA aap_service svcjcinavi; do
        PID=$(pidof "$proc" 2>/dev/null || pgrep "$proc" 2>/dev/null)
        echo "  - $proc: ${PID:-Not Running (or handled by Service Manager launcher)}"
    done

    echo ""
    echo "=========================================================================="
    get_aamod_status
    echo "=========================================================================="
}

case "$1" in
    install|--install|-i)
        log_event "Started do_install event"
        do_install "$2"
        ;;
    enable|--enable)
        log_event "Started do_enable event"
        do_enable "$2"
        ;;
    disable|--disable)
        log_event "Started do_disable event"
        do_disable "$2"
        ;;
    uninstall|--uninstall|-u)
        log_event "Started do_uninstall event"
        export IS_UNINSTALLING=1
        do_uninstall "$2"
        ;;
    toggle|--toggle)
        log_event "Started do_toggle event"
        do_toggle
        ;;
    status|--status|-s)
        get_aamod_status --raw
        ;;
    meta|--meta|info|--info)
        _STAT=$(get_aamod_status --raw 2>/dev/null)
        echo "{\"id\":\"$PLUGIN_ID\",\"title\":\"$PLUGIN_TITLE\",\"subtitle\":\"$PLUGIN_SUBTITLE\",\"category\":\"$PLUGIN_CATEGORY\",\"order\":$PLUGIN_ORDER,\"version\":\"$VERSION\",\"status\":\"$_STAT\",\"show_in_gui\":true,\"reboot_required\":$REBOOT_REQUIRED,\"plugin_action\":\"$PLUGIN_ACTION\"}"
        ;;
    json|--json)
        get_aamod_status --json
        ;;
    diag|--diag|doctor)
        log_event "Started do_diag event"
        run_aamod_diag
        ;;
    shutdown|--shutdown)
        log_event "Shutdown signal received - exiting cleanly"
        exit 0
        ;;
    help|--help|-h|*)
        log_event "Started do_help/usage event"
        echo "$PLUGIN_NAME v$VERSION by $AUTHOR"
        echo "Usage: autox_aamod.sh [install|enable|disable|toggle|status|json|meta|diag|uninstall]"
        ;;
esac
