#!/bin/sh
# ==============================================================================
# AutoX Unified CGI Router & Telemetry Engine (Consolidated)
# Target Platform: Mazda Connect FW 74.00.324
# Single Authoritative Directory: /tmp/mnt/data_persist/autox
# ==============================================================================
PATH=/bin:/usr/bin:/sbin:/usr/sbin:$PATH
export PATH

AUTOX_DIR="/tmp/mnt/data_persist/autox"
PLUGINS_DIR="$AUTOX_DIR/plugins"
ENABLED_DIR="$PLUGINS_DIR/enabled"
PRERELEASE_DIR="$PLUGINS_DIR/prerelease"
LOG_DIR="$AUTOX_DIR/logs"

# Helper to find a plugin script by ID inside the authoritative directory
find_plugin_script() {
    _ID="$1"
    if [ -f "$PLUGINS_DIR/autox_${_ID}.sh" ]; then
        echo "$PLUGINS_DIR/autox_${_ID}.sh"
        return 0
    elif [ -f "$PLUGINS_DIR/${_ID}.sh" ]; then
        echo "$PLUGINS_DIR/${_ID}.sh"
        return 0
    fi
    return 1
}

# Helper to query a plugin's normalized single-token status (ENABLED | DISABLED | CONNECTING)
get_plugin_status() {
    _ID="$1"
    case "$_ID" in
        drive)
            echo "OK"
            return 0
            ;;
        recovery)
            echo "ACTIVE"
            return 0
            ;;
    esac

    _SCRIPT=$(find_plugin_script "$_ID")
    if [ -n "$_SCRIPT" ] && [ -f "$_SCRIPT" ]; then
        _RAW_STAT=$(/bin/sh "$_SCRIPT" status </dev/null 2>/dev/null | tr '\r\n' ' ' | tr '[:lower:]' '[:upper:]')
        case " $_RAW_STAT " in
            *"CONNECTING"*)
                echo "CONNECTING"
                return 0
                ;;
            *"DISABLED"*|*"INACTIVE"*)
                echo "DISABLED"
                return 0
                ;;
            *"ENABLED"*|*"ACTIVE"*)
                echo "ENABLED"
                return 0
                ;;
        esac
    fi

    if [ -f "$ENABLED_DIR/$_ID" ] || [ -f "$ENABLED_DIR/${_ID}_enabled" ]; then
        echo "ENABLED"
    else
        echo "DISABLED"
    fi
}

# Send common HTTP headers
send_headers() {
    _CTYPE="${1:-text/plain}"
    if [ "$DAEMON_DISPATCHER" != "1" ]; then
        echo "Content-Type: $_CTYPE"
        echo "Access-Control-Allow-Origin: *"
        echo "Access-Control-Allow-Methods: GET, POST, OPTIONS"
        echo "Cache-Control: no-cache, no-store, must-revalidate"
        echo ""
    fi
}

# Detect caller script name from SCRIPT_NAME environment variable or argv[0]
CALLER_BASE=""
if [ -n "$SCRIPT_NAME" ]; then
    CALLER_BASE=$(basename "$SCRIPT_NAME")
elif [ -n "$0" ]; then
    CALLER_BASE=$(basename "$0")
fi

ACTION=""
PARAM_ID=""
FORMAT=""

# Parse parameters from CLI arguments ($1, $2)
if [ -n "$1" ]; then
    ACTION="$1"
    [ -n "$2" ] && PARAM_ID="$2"
fi

# Parse query string if present
if [ -n "$QUERY_STRING" ]; then
    case "$QUERY_STRING" in
        *action=check_emmc*|*action=check-emmc*|*check_emmc*)
            ACTION="check_emmc"
            ;;
        *action=drivespace*|*drivespace*)
            ACTION="drivespace"
            ;;
        *format=json*)
            FORMAT="json"
            ;;
    esac

    _QS="?$QUERY_STRING"
    _Q_ACTION=$(echo "$_QS" | sed -n 's/.*[?&]action=\([^&]*\).*/\1/p')
    _Q_ID=$(echo "$_QS" | sed -n 's/.*[?&]id=\([^&]*\).*/\1/p')
    _Q_STATUS=$(echo "$_QS" | sed -n 's/.*[?&]status=\([^&]*\).*/\1/p')
    _Q_TWEAK=$(echo "$_QS" | sed -n 's/.*[?&]tweak=\([^&]*\).*/\1/p')

    [ -n "$_Q_ACTION" ] && ACTION="$_Q_ACTION"
    [ -n "$_Q_ID" ] && PARAM_ID="$_Q_ID"
    [ -z "$PARAM_ID" ] && [ -n "$_Q_TWEAK" ] && PARAM_ID="$_Q_TWEAK"

    if [ "$_Q_STATUS" = "all" ] || [ "$_Q_TWEAK" = "all" ] || [ "$PARAM_ID" = "all" ]; then
        ACTION="status"
        PARAM_ID="all"
    elif [ -z "$ACTION" ] && [ -n "$PARAM_ID" ]; then
        ACTION="status"
    fi
fi

# Map caller script name aliases if called directly or via symlink/forwarder
case "$CALLER_BASE" in
    status.cgi)
        [ -z "$ACTION" ] && ACTION="system_status"
        ;;
    save_log.cgi)
        ACTION="save_log"
        ;;
    reboot.cgi)
        ACTION="reboot"
        ;;
    com_bus.cgi)
        ACTION="com_bus"
        ;;
    drivespace.cgi)
        ACTION="drivespace"
        ;;
    tweak_status.cgi)
        [ -z "$ACTION" ] && ACTION="status"
        ;;
    tweak_toggle.cgi)
        [ -z "$ACTION" ] && ACTION="toggle"
        ;;
esac

# ==============================================================================
# ROUTE: COM BUS (Consolidated from com_bus.cgi) - High Priority IPC
# ==============================================================================
if [ "$ACTION" = "com_bus" ]; then
    send_headers "text/plain"
    if [ -f /tmp/autox_com_bus ]; then
        cat /tmp/autox_com_bus
    fi
    exit 0
fi

# ==============================================================================
# ROUTE: REBOOT (Consolidated from reboot.cgi)
# ==============================================================================
if [ "$ACTION" = "reboot" ]; then
    send_headers "application/json"
    mount -o remount,rw /tmp/mnt/data_persist 2>/dev/null || mount -o rw,remount /tmp/mnt/data_persist 2>/dev/null
    mkdir -p "$AUTOX_DIR/recovery" 2>/dev/null
    if ! echo "1" > "$AUTOX_DIR/recovery/clean_reboot" 2>/dev/null || [ ! -f "$AUTOX_DIR/recovery/clean_reboot" ]; then
        echo "{\"status\":\"ERROR\",\"clean_reboot\":false,\"message\":\"Failed to persist clean_reboot token to $AUTOX_DIR/recovery/clean_reboot\"}"
        exit 0
    fi

    for _p_shut in "$PLUGINS_DIR"/*.sh; do
        [ -f "$_p_shut" ] || continue
        case "$_p_shut" in
            *autox_recovery.sh) continue ;;
        esac
        /bin/sh "$_p_shut" shutdown </dev/null >/dev/null 2>&1
    done

    sync
    sleep 1
    sync

    cat << 'REBOOT_EOF' > /tmp/autox_reboot.sh
#!/bin/sh
PATH=/sbin:/bin:/usr/sbin:/usr/bin:$PATH
export PATH
trap '' HUP INT TERM CLD
sleep 1
if [ -f /tmp/autox_server.pid ]; then
    _SPID=$(cat /tmp/autox_server.pid 2>/dev/null)
    [ -n "$_SPID" ] && kill -TERM "$_SPID" 2>/dev/null
fi
sync
/sbin/reboot 2>/dev/null || reboot 2>/dev/null || /bin/reboot 2>/dev/null
REBOOT_EOF
    chmod 755 /tmp/autox_reboot.sh 2>/dev/null
    (/bin/sh /tmp/autox_reboot.sh </dev/null >/dev/null 2>&1 &) &
    echo "{\"status\":\"REBOOTING\",\"clean_reboot\":true,\"message\":\"Clean Mazda CMU soft reboot initiated.\"}"
    exit 0
fi

# ==============================================================================
# ROUTE: SYSTEM HEALTH & STATUS (Consolidated from status.cgi)
# ==============================================================================
if [ "$ACTION" = "system_status" ] || [ "$ACTION" = "sys_status" ]; then
    send_headers "text/plain"
    RECOVERY_EXISTS=0
    [ -f "$AUTOX_DIR/plugins/autox_recovery.sh" ] && RECOVERY_EXISTS=1

    FRAMEWORK_EXISTS=0
    [ -f "$AUTOX_DIR/www/index.html" ] && FRAMEWORK_EXISTS=1

    HOOK_ACTIVE=0
    STAGE_1="/jci/scripts/stage_1.sh"
    [ ! -f "$STAGE_1" ] && STAGE_1="/jci/scripts/Stage_1.sh"
    if grep -q "AUTOX" "$STAGE_1" 2>/dev/null; then
        HOOK_ACTIVE=1
    fi

    HOOKS_VERIFIED=0
    if [ $HOOK_ACTIVE -eq 1 ] && [ $FRAMEWORK_EXISTS -eq 1 ]; then
        HOOKS_VERIFIED=1
    fi

    STATUS="OFFLINE"
    if [ $HOOK_ACTIVE -eq 1 ]; then
        STATUS="ONLINE"
    fi

    SYS_VERSION=""
    if [ -f "$AUTOX_DIR/VERSION" ]; then
        SYS_VERSION=$(tr -d '\r\n ' < "$AUTOX_DIR/VERSION" 2>/dev/null)
    fi

    if [ "$FORMAT" = "json" ] || [ "$1" = "--json" ] || [ "$2" = "--json" ] || [ "$3" = "--json" ]; then
        echo "{\"status\":\"$STATUS\",\"version\":\"$SYS_VERSION\",\"framework\":$FRAMEWORK_EXISTS,\"recovery\":$RECOVERY_EXISTS,\"hooks_verified\":$HOOKS_VERIFIED,\"hook\":$HOOK_ACTIVE}"
    else
        echo "STATUS=$STATUS"
        echo "VERSION=$SYS_VERSION"
        echo "FRAMEWORK=$FRAMEWORK_EXISTS"
        echo "RECOVERY=$RECOVERY_EXISTS"
        echo "HOOKS_VERIFIED=$HOOKS_VERIFIED"
        echo "HOOK=$HOOK_ACTIVE"
    fi
    exit 0
fi

# ==============================================================================
# ROUTE: SAVE LOG (Consolidated from save_log.cgi)
# ==============================================================================
if [ "$ACTION" = "save_log" ]; then
    send_headers "text/plain"
    mkdir -p "$LOG_DIR" 2>/dev/null
    TARGET_FILE="$LOG_DIR/terminal_service.log"
    cat >> "$TARGET_FILE" 2>/dev/null
    if [ -f "$TARGET_FILE" ] && [ "$(wc -c < "$TARGET_FILE" 2>/dev/null || echo 0)" -gt 51200 ]; then
        tail -n 50 "$TARGET_FILE" > "$TARGET_FILE.tmp" 2>/dev/null && mv -f "$TARGET_FILE.tmp" "$TARGET_FILE" 2>/dev/null
    fi
    echo "[OK] Saved to $TARGET_FILE"
    exit 0
fi

# Duplicate reboot block removed; handled by single authoritative REBOOT route above.

# ==============================================================================
# ROUTE: EMMC READ CHECK (owned by the Drive Tools plugin; the read runs in the background)
# ==============================================================================
if [ "$ACTION" = "check_emmc" ] || [ "$ACTION" = "emmc_status" ] || [ "$ACTION" = "emmc_stop" ]; then
    send_headers "text/plain"
    _DRIVE_SH=$(find_plugin_script "drive")
    if [ -z "$_DRIVE_SH" ]; then
        echo "[ERROR] Drive Tools plugin not installed"
        exit 0
    fi
    case "$ACTION" in
        check_emmc)  /bin/sh "$_DRIVE_SH" check-emmc </dev/null ;;
        emmc_status) /bin/sh "$_DRIVE_SH" emmc-status </dev/null ;;
        emmc_stop)   /bin/sh "$_DRIVE_SH" emmc-stop </dev/null ;;
    esac
    exit 0
fi

if [ "$ACTION" = "drivespace" ] || [ "$PARAM_ID" = "drive" -a "$ACTION" = "telemetry" ]; then
    _DRIVE_SH=$(find_plugin_script "drive")
    if [ -n "$_DRIVE_SH" ]; then
        exec /bin/sh "$_DRIVE_SH" --json
    fi
fi

# ==============================================================================
# ROUTE: PLUGIN ACTION DISPATCHER (?action=<action>&id=<id>)
# ==============================================================================
if [ -n "$ACTION" ] && [ "$ACTION" != "status" ] && [ -n "$PARAM_ID" ]; then
    _SCRIPT=$(find_plugin_script "$PARAM_ID")
    case "$ACTION" in
        enable|disable|toggle|install|uninstall)
            send_headers "application/json"
            if [ -z "$_SCRIPT" ]; then
                echo "{\"id\":\"$PARAM_ID\",\"action\":\"$ACTION\",\"rc\":1,\"busy\":false,\"status\":\"DISABLED\",\"reboot_required\":false,\"message\":\"Plugin '$PARAM_ID' not found in $PLUGINS_DIR\"}"
                exit 0
            fi
            chmod 755 "$_SCRIPT" 2>/dev/null
            _ACT_OUT="/tmp/autox_act_$$.out"
            /bin/sh "$_SCRIPT" "$ACTION" </dev/null >"$_ACT_OUT" 2>&1
            _RC=$?
            sync
            _BUSY="false"
            [ "$_RC" -eq 2 ] && _BUSY="true"
            _FINAL_STAT=$(get_plugin_status "$PARAM_ID")
            _REBOOT_REQ="false"
            if [ "$_BUSY" = "false" ] && [ "$_RC" -eq 0 ] && [ "$_FINAL_STAT" = "ENABLED" ]; then
                if grep -q "REBOOT_REQUIRED=true" "$_ACT_OUT" 2>/dev/null || grep -qE '^REBOOT_REQUIRED=["'\'']?true["'\'']?' "$_SCRIPT" 2>/dev/null; then
                    _REBOOT_REQ="true"
                fi
            fi
            _MSG=$(tr '\r\n\t' '   ' < "$_ACT_OUT" 2>/dev/null | tr -d '\000-\037' | sed 's/\\/\\\\/g; s/"/\\"/g; s/  */ /g; s/^ //; s/ $//')
            rm -f "$_ACT_OUT" 2>/dev/null
            echo "{\"id\":\"$PARAM_ID\",\"action\":\"$ACTION\",\"rc\":$_RC,\"busy\":$_BUSY,\"status\":\"$_FINAL_STAT\",\"reboot_required\":$_REBOOT_REQ,\"message\":\"$_MSG\"}"
            exit 0
            ;;
        get_config|scan|restore_ap)
            send_headers "application/json"
            if [ -z "$_SCRIPT" ]; then
                echo "{\"status\":\"ERROR\",\"message\":\"Plugin '$PARAM_ID' not found in $PLUGINS_DIR\"}"
                exit 0
            fi
            chmod 755 "$_SCRIPT" 2>/dev/null
            /bin/sh "$_SCRIPT" "$ACTION" </dev/null 2>/dev/null
            exit 0
            ;;
        set_config)
            send_headers "application/json"
            if [ -z "$_SCRIPT" ]; then
                echo "{\"status\":\"ERROR\",\"message\":\"Plugin '$PARAM_ID' not found in $PLUGINS_DIR\"}"
                exit 0
            fi
            chmod 755 "$_SCRIPT" 2>/dev/null
            _POST_DATA=""
            if [ -n "$CONTENT_LENGTH" ] && [ "$CONTENT_LENGTH" -gt 0 ] 2>/dev/null; then
                _POST_DATA=$(dd bs=1 count="$CONTENT_LENGTH" 2>/dev/null)
            fi
            printf '%s' "$_POST_DATA" | /bin/sh "$_SCRIPT" set_config 2>/dev/null
            sync
            exit 0
            ;;
        *)
            send_headers "text/plain"
            if [ -n "$_SCRIPT" ]; then
                chmod 755 "$_SCRIPT" 2>/dev/null
                /bin/sh "$_SCRIPT" "$ACTION" </dev/null
            else
                echo "Error: Plugin '$PARAM_ID' not found in $PLUGINS_DIR"
            fi
            exit 0
            ;;
    esac
fi

# ==============================================================================
# ROUTE: STATUS QUERIES (?action=status&id=all OR ?action=status&id=<id>)
# ==============================================================================
if [ "$ACTION" = "status" ]; then
    if [ -z "$PARAM_ID" ] || [ "$PARAM_ID" = "all" ]; then
        send_headers "application/json"
        FIRST=1
        echo -n "{"
        for p in "$PLUGINS_DIR"/*.sh; do
            [ -f "$p" ] || continue
            _FNAME="${p##*/}"
            _PID="${_FNAME%.sh}"
            _PID="${_PID#autox_}"
            _PSTAT=$(get_plugin_status "$_PID")
            [ $FIRST -eq 0 ] && echo -n ","
            FIRST=0
            echo -n "\"$_PID\":\"$_PSTAT\""
        done
        echo "}"
        exit 0
    else
        send_headers "text/plain"
        get_plugin_status "$PARAM_ID"
        exit 0
    fi
fi

# ==============================================================================
# ROUTE: REBUILD REGISTRY (?action=rebuild OR ?action=rebuild_registry)
# ==============================================================================
if [ "$ACTION" = "rebuild" ] || [ "$ACTION" = "rebuild_registry" ]; then
    send_headers "application/json"
    _HANDLER="$PLUGINS_DIR/autox_plugin_handler.sh"
    if [ -x "$_HANDLER" ]; then
        /bin/sh "$_HANDLER" rebuild >/dev/null 2>&1
    fi
    if [ -f "$AUTOX_DIR/www/plugins.json" ]; then
        cat "$AUTOX_DIR/www/plugins.json"
    else
        echo "{\"status\":\"OK\",\"rebuilt\":true}"
    fi
    exit 0
fi

# ==============================================================================
# ROUTE: DEFAULT FULL PLUGIN DISCOVERY & METADATA LIST (JSON)
# ==============================================================================
send_headers "application/json"

# Fast Inode & Integrity Verification: Ensure cached manifest matches physical scripts on disk
_REG_VALID=1
if [ -f "$AUTOX_DIR/www/plugins.json" ]; then
    _LISTED_IDS=$(grep -o '"id":"[^"]*"' "$AUTOX_DIR/www/plugins.json" 2>/dev/null | cut -d'"' -f4)
    for _lid in $_LISTED_IDS; do
        case "$_lid" in
            recovery|drive|plugin_handler|console)
                continue
                ;;
            *)
                if [ ! -f "$PLUGINS_DIR/autox_${_lid}.sh" ] && [ ! -f "$PLUGINS_DIR/${_lid}.sh" ]; then
                    _REG_VALID=0
                    break
                fi
                ;;
        esac
    done

    # Check if any new script exists on disk that isn't indexed in plugins.json
    if [ $_REG_VALID -eq 1 ]; then
        for _psh in "$PLUGINS_DIR"/*.sh; do
            [ -f "$_psh" ] || continue
            _PNAME=$(basename "$_psh" .sh | sed 's/^autox_//')
            case "$_PNAME" in
                console) continue ;;
                *)
                    if ! echo " $_LISTED_IDS " | grep -q " $_PNAME "; then
                        _REG_VALID=0
                        break
                    fi
                    ;;
            esac
        done
    fi
else
    _REG_VALID=0
fi

# If integrity checks pass, output cached manifest with zero subshell overhead
if [ $_REG_VALID -eq 1 ]; then
    cat "$AUTOX_DIR/www/plugins.json"
    exit 0
fi

# Discrepancy detected: Trigger self-healing registry rebuild
_HANDLER="$PLUGINS_DIR/autox_plugin_handler.sh"
if [ -x "$_HANDLER" ]; then
    /bin/sh "$_HANDLER" rebuild >/dev/null 2>&1
    if [ -f "$AUTOX_DIR/www/plugins.json" ]; then
        cat "$AUTOX_DIR/www/plugins.json"
        exit 0
    fi
fi

SEEN_IDS=" "
FIRST=1
echo -n "{\"plugins\":["

for p in "$PLUGINS_DIR"/*.sh; do
    [ -f "$p" ] || continue
    _META=$(/bin/sh "$p" --meta 2>/dev/null)
    if [ -z "$_META" ] || echo "$_META" | grep -qv "^{"; then
        _PID=$(grep "^ID=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PID" ] && _PID=$(grep "^PLUGIN_ID=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PID" ] && _PID=$(basename "$p" .sh | sed 's/^autox_//')
        _PTITLE=$(grep "^TITLE=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PTITLE" ] && _PTITLE=$(grep "^PLUGIN_TITLE=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PTITLE" ] && _PTITLE=$(grep "^PLUGIN_NAME=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PTITLE" ] && _PTITLE="$_PID"
        _PSUB=$(grep "^SUBTITLE=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PSUB" ] && _PSUB=$(grep "^PLUGIN_SUBTITLE=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PSUB" ] && _PSUB="AutoX System Tweak"
        _PCAT=$(grep "^CATEGORY=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PCAT" ] && _PCAT=$(grep "^PLUGIN_CATEGORY=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PCAT" ] && _PCAT="access"
        _PORDER=$(grep "^ORDER=" "$p" 2>/dev/null | head -n 1 | tr -cd '0-9')
        [ -z "$_PORDER" ] && _PORDER=$(grep "^PLUGIN_ORDER=" "$p" 2>/dev/null | head -n 1 | tr -cd '0-9')
        [ -z "$_PORDER" ] && _PORDER=99
        _PVER=$(grep "^VERSION=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        _PGUI=$(grep "^SHOW_IN_GUI=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PGUI" ] && _PGUI="true"
        _PREBOOT=$(grep "^REBOOT_REQUIRED=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        [ -z "$_PREBOOT" ] && _PREBOOT="false"
        _PACT=$(grep "^PLUGIN_ACTION=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
        if [ -z "$_PACT" ]; then
            _PLONG=$(grep "^LONG_PRESS=" "$p" 2>/dev/null | head -n 1 | cut -d'"' -f2)
            if [ "$_PLONG" = "true" ]; then _PACT="tap_hold"; else _PACT="tap"; fi
        fi
        _STAT=$(get_plugin_status "$_PID")
        _META="{\"id\":\"$_PID\",\"title\":\"$_PTITLE\",\"subtitle\":\"$_PSUB\",\"category\":\"$_PCAT\",\"order\":$_PORDER,\"version\":\"$_PVER\",\"status\":\"$_STAT\",\"show_in_gui\":$_PGUI,\"reboot_required\":$_PREBOOT,\"plugin_action\":\"$_PACT\"}"
    fi

    if echo "$_META" | grep -q '^{'; then
        _ID=$(echo "$_META" | sed -n 's/.*"id":"\([^"]*\)".*/\1/p')
        [ -z "$_ID" ] && _ID=$(basename "$p" .sh | sed 's/^autox_//')
        if echo "$SEEN_IDS" | grep -q " $_ID "; then
            continue
        fi
        SEEN_IDS="$SEEN_IDS $_ID "
        if [ -f "$PRERELEASE_DIR/$_ID" ]; then
            _META=$(echo "$_META" | tr -d '\r\n' | sed 's/}[[:space:]]*$/,"prerelease":true}/')
        fi
        [ $FIRST -eq 0 ] && echo -n ","
        FIRST=0
        echo -n "$_META"
    fi
done
echo "]}"
exit 0
