#!/bin/sh
# ==============================================================================
# AutoX Plugin Handler & Remote Store CGI Endpoint
# Port 8080/8081 Web IPC Handler
# ==============================================================================


PATH=/bin:/usr/bin:/sbin:/usr/sbin:$PATH
export PATH

printf "Content-Type: application/json; charset=utf-8\r\n\r\n"

# Parse Query Parameters
QUERY_STRING="${QUERY_STRING:-$1}"

get_query_param() {
    _PARAM="$1"
    echo "$QUERY_STRING" | tr '&' '\n' | grep "^${_PARAM}=" | head -n1 | cut -d= -f2-
}

ACTION=$(get_query_param "action" | sed 's/[^a-zA-Z0-9_].*//' | tr -cd 'a-zA-Z0-9_')
PLUGIN_TARGET=$(get_query_param "plugin" | sed 's/[^a-zA-Z0-9_].*//' | tr -cd 'a-zA-Z0-9_' | tr '[:upper:]' '[:lower:]')
BRANCH_TARGET=$(get_query_param "branch" | sed 's/[^a-zA-Z0-9_-].*//' | tr -cd 'a-zA-Z0-9_-')
[ -z "$ACTION" ] && ACTION="net_check"
[ "$BRANCH_TARGET" != "Prerelease-Branch" ] && BRANCH_TARGET="Release-Branch"

[ -f /tmp/mnt/data_persist/autox/lib/autox_lib.sh ] && . /tmp/mnt/data_persist/autox/lib/autox_lib.sh
HANDLER_BIN=""
if [ -n "$USB_ROOT" ] && [ -f "$USB_ROOT/autox/plugins/autox_plugin_handler.sh" ]; then
    HANDLER_BIN="$USB_ROOT/autox/plugins/autox_plugin_handler.sh"
elif [ -f "$(dirname "$0")/../plugins/autox_plugin_handler.sh" ]; then
    HANDLER_BIN="$(dirname "$0")/../plugins/autox_plugin_handler.sh"
elif [ -f "/tmp/mnt/data_persist/autox/plugins/autox_plugin_handler.sh" ]; then
    HANDLER_BIN="/tmp/mnt/data_persist/autox/plugins/autox_plugin_handler.sh"
fi

case "$ACTION" in
    net_check|net_status|check)
        if [ -n "$HANDLER_BIN" ]; then
            /bin/sh "$HANDLER_BIN" net_check "$BRANCH_TARGET" 2>/dev/null
        else
            echo "{\"status\":\"OFFLINE\",\"reason\":\"HANDLER_SCRIPT_NOT_FOUND\"}"
        fi
        ;;

    catalog|list)
        if [ -n "$HANDLER_BIN" ]; then
            _CAT_RES=$(/bin/sh "$HANDLER_BIN" catalog "$BRANCH_TARGET" 2>/dev/null)
            if [ -n "$_CAT_RES" ] && echo "$_CAT_RES" | grep -q '{'; then
                echo "$_CAT_RES"
                exit 0
            fi
            echo "{\"error\":\"CATALOG_FETCH_FAILED\",\"status\":\"FAILED\",\"branch\":\"$BRANCH_TARGET\",\"message\":\"Failed to fetch catalog.json from $BRANCH_TARGET\"}"
        else
            echo "{\"error\":\"HANDLER_SCRIPT_NOT_FOUND\",\"status\":\"FAILED\",\"branch\":\"$BRANCH_TARGET\"}"
        fi
        ;;

    download)
        if [ -n "$HANDLER_BIN" ]; then
            /bin/sh "$HANDLER_BIN" download "$PLUGIN_TARGET" "$BRANCH_TARGET" 2>/dev/null
        else
            echo "{\"status\":\"ERROR\",\"message\":\"Handler binary not found\"}"
        fi
        ;;

    install|deploy)
        if [ -n "$HANDLER_BIN" ]; then
            _STATUS_FILE="/tmp/autox_deploy_${PLUGIN_TARGET}.status"
            echo "DEPLOYING" > "$_STATUS_FILE" 2>/dev/null
            (
                /bin/sh "$HANDLER_BIN" deploy "$PLUGIN_TARGET" >/tmp/autox_deploy_${PLUGIN_TARGET}.log 2>&1
                _RC=$?
                if [ $_RC -eq 0 ]; then
                    echo "INSTALLED" > "$_STATUS_FILE" 2>/dev/null
                else
                    echo "ERROR" > "$_STATUS_FILE" 2>/dev/null
                fi
            ) </dev/null >/dev/null 2>&1 &
            echo "{\"status\":\"INSTALLING\",\"plugin\":\"$PLUGIN_TARGET\",\"message\":\"Installation initiated on CMU\"}"
        else
            echo "{\"status\":\"ERROR\",\"message\":\"Handler binary not found\"}"
        fi
        ;;

    usb_catalog|usb_list)
        if [ -n "$HANDLER_BIN" ]; then
            _USB_RES=$(/bin/sh "$HANDLER_BIN" usb_catalog 2>/dev/null)
            if [ -n "$_USB_RES" ] && echo "$_USB_RES" | grep -q '{'; then
                echo "$_USB_RES"
                exit 0
            fi
            echo "{\"status\":\"ERROR\",\"packages\":[],\"message\":\"Failed to scan USB autox/plugins directory.\"}"
        else
            echo "{\"status\":\"ERROR\",\"packages\":[],\"message\":\"Handler binary not found\"}"
        fi
        ;;

    install_usb)
        if [ -z "$PLUGIN_TARGET" ]; then
            echo "{\"status\":\"ERROR\",\"message\":\"No plugin ID specified for USB install\"}"
        elif [ -n "$HANDLER_BIN" ]; then
            _STATUS_FILE="/tmp/autox_deploy_${PLUGIN_TARGET}.status"
            echo "DEPLOYING" > "$_STATUS_FILE" 2>/dev/null
            (
                /bin/sh "$HANDLER_BIN" install_usb "$PLUGIN_TARGET" >/tmp/autox_deploy_${PLUGIN_TARGET}.log 2>&1
                _RC=$?
                if [ $_RC -eq 0 ]; then
                    echo "INSTALLED" > "$_STATUS_FILE" 2>/dev/null
                else
                    echo "ERROR" > "$_STATUS_FILE" 2>/dev/null
                fi
            ) </dev/null >/dev/null 2>&1 &
            echo "{\"status\":\"INSTALLING\",\"plugin\":\"$PLUGIN_TARGET\",\"source\":\"USB\",\"message\":\"USB installation initiated on CMU\"}"
        else
            echo "{\"status\":\"ERROR\",\"message\":\"Handler binary not found\"}"
        fi
        ;;

    install_status|deploy_status)
        _STATUS_FILE="/tmp/autox_deploy_${PLUGIN_TARGET}.status"
        _LOG_FILE="/tmp/autox_deploy_${PLUGIN_TARGET}.log"
        if [ -f "$_STATUS_FILE" ]; then
            _ST=$(cat "$_STATUS_FILE" 2>/dev/null | tr -cd 'A-Z_')
            _ERR_MSG=""
            _IS_ENABLED="false"
            _REBOOT_REQ="false"
            if [ "$_ST" = "INSTALLED" ]; then
                _PDIR="/tmp/mnt/data_persist/autox/plugins"
                if [ -f "$_PDIR/enabled/${PLUGIN_TARGET}_enabled" ] || [ -f "$_PDIR/enabled/${PLUGIN_TARGET}" ]; then
                    _IS_ENABLED="true"
                fi
                _PLUG_SH="$_PDIR/autox_${PLUGIN_TARGET}.sh"
                [ ! -f "$_PLUG_SH" ] && _PLUG_SH="$_PDIR/${PLUGIN_TARGET}.sh"
                if [ -f "$_PLUG_SH" ] && grep -qE '^REBOOT_REQUIRED=["'\'']?true["'\'']?' "$_PLUG_SH" 2>/dev/null; then
                    _REBOOT_REQ="true"
                elif [ -f "$_LOG_FILE" ] && grep -q "REBOOT_REQUIRED=true" "$_LOG_FILE" 2>/dev/null; then
                    _REBOOT_REQ="true"
                fi
            elif [ "$_ST" = "ERROR" ] && [ -f "$_LOG_FILE" ]; then
                _ERR_MSG=$(tail -n 6 "$_LOG_FILE" 2>/dev/null | tr '\r\n' '  ' | sed 's/"/\\"/g')
            fi
            if [ -n "$_ERR_MSG" ]; then
                echo "{\"status\":\"$_ST\",\"plugin\":\"$PLUGIN_TARGET\",\"enabled\":$_IS_ENABLED,\"reboot_required\":$_REBOOT_REQ,\"message\":\"$_ERR_MSG\"}"
            else
                echo "{\"status\":\"$_ST\",\"plugin\":\"$PLUGIN_TARGET\",\"enabled\":$_IS_ENABLED,\"reboot_required\":$_REBOOT_REQ}"
            fi
        else
            echo "{\"status\":\"IDLE\",\"plugin\":\"$PLUGIN_TARGET\",\"enabled\":false,\"reboot_required\":false}"
        fi
        ;;

    remove|uninstall_pkg)
        _LC_TARGET=$(echo "$PLUGIN_TARGET" | tr '[:upper:]' '[:lower:]')
        case "$_LC_TARGET" in
            drive|plugin_handler|console|recovery|wifi)
                echo "{\"status\":\"ERROR\",\"plugin\":\"$_LC_TARGET\",\"message\":\"Protected core plugin cannot be uninstalled\"}"
                ;;
            *)
                if [ -n "$HANDLER_BIN" ]; then
                    _STATUS_FILE="/tmp/autox_deploy_${PLUGIN_TARGET}.status"
                    echo "REMOVING" > "$_STATUS_FILE" 2>/dev/null
                    (
                        /bin/sh "$HANDLER_BIN" remove "$PLUGIN_TARGET" >/tmp/autox_deploy_${PLUGIN_TARGET}.log 2>&1
                        _RC=$?
                        if [ $_RC -eq 0 ]; then
                            echo "REMOVED" > "$_STATUS_FILE" 2>/dev/null
                        else
                            echo "ERROR" > "$_STATUS_FILE" 2>/dev/null
                        fi
                    ) </dev/null >/dev/null 2>&1 &
                    echo "{\"status\":\"REMOVING\",\"plugin\":\"$PLUGIN_TARGET\",\"message\":\"Removal initiated on CMU\"}"
                else
                    echo "{\"status\":\"ERROR\",\"message\":\"Handler binary not found\"}"
                fi
                ;;
        esac
        ;;

    rebuild|rebuild_registry)
        if [ -n "$HANDLER_BIN" ]; then
            /bin/sh "$HANDLER_BIN" rebuild 2>/dev/null
            echo "{\"status\":\"OK\",\"message\":\"Registry rebuilt successfully\"}"
        else
            echo "{\"status\":\"ERROR\",\"message\":\"Handler binary not found\"}"
        fi
        ;;

    *)
        echo "{\"status\":\"ERROR\",\"message\":\"Unknown action: $ACTION\"}"
        ;;
esac
