#!/bin/sh
# ==============================================================================
# AutoX Plugin: Plugin Handler & Network Repository Manager
# Version: 0.13
# Target Platform: Mazda Connect FW 74.00.324
# ==============================================================================


PATH=/bin:/usr/bin:/sbin:/usr/sbin:$PATH
export PATH

PLUGIN_NAME="Plugin Handler"
PLUGIN_ID="plugin_handler"
PLUGIN_TITLE="Plugin Handler & Store"
PLUGIN_SUBTITLE="Network repository & remote plugin manager"
PLUGIN_CATEGORY="core"
PLUGIN_ORDER=5
VERSION="0.13"
SHOW_IN_GUI="false"
PLUGIN_ACTION="tap"

AUTOX_DIR="/tmp/mnt/data_persist/autox"
PLUGINS_DIR="$AUTOX_DIR/plugins"
ENABLED_DIR="$PLUGINS_DIR/enabled"
PRERELEASE_DIR="$PLUGINS_DIR/prerelease"
FLAG="$ENABLED_DIR/plugin_handler_enabled"
LOG_DIR="$AUTOX_DIR/logs"
RECOVERY_DIR="$AUTOX_DIR/recovery"
HISTORY_LOG="$RECOVERY_DIR/install_history.log"
ROLLBACK_SENTINEL="$RECOVERY_DIR/rollback_attempted"
LOCK_FILE="/tmp/autox_plugin_handler.lock"
CERT_FILE="$AUTOX_DIR/data/certs/github.pem"
REPO_URL="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools-Plugins/Release-Branch"

# Load Centralized AutoX Runtime Library
. /tmp/mnt/data_persist/autox/lib/autox_lib.sh


get_status() {
    if [ -f "$FLAG" ]; then
        echo "ENABLED"
    else
        echo "DISABLED"
    fi
}

get_meta() {
    _STAT=$(get_status)
    echo "{\"id\":\"$PLUGIN_ID\",\"title\":\"$PLUGIN_TITLE\",\"subtitle\":\"$PLUGIN_SUBTITLE\",\"category\":\"$PLUGIN_CATEGORY\",\"order\":$PLUGIN_ORDER,\"version\":\"$VERSION\",\"status\":\"$_STAT\",\"show_in_gui\":false,\"plugin_action\":\"$PLUGIN_ACTION\"}"
}

# Ensure DNS Nameserver resolution is available (heal missing or loopback/AP resolvers)
ensure_dns_resolvers() {
    if ! awk '/^nameserver[ \t]+/ && $2 != "127.0.0.1" && $2 != "0.0.0.0" && $2 != "192.168.53.1" {found=1; exit} END{exit !found}' /etc/resolv.conf 2>/dev/null; then
        if { echo "nameserver 8.8.8.8" > /etc/resolv.conf 2>/dev/null && echo "nameserver 1.1.1.1" >> /etc/resolv.conf 2>/dev/null; }; then
            return 0
        fi
        cmu_remount_rw
        echo "nameserver 8.8.8.8" > /etc/resolv.conf 2>/dev/null
        echo "nameserver 1.1.1.1" >> /etc/resolv.conf 2>/dev/null
        sync
        cmu_remount_ro
    fi
}

# Native OpenSSL TLS 1.2 HTTP Streamer with strict HTTP 200 validation
https_get() {
    _H_HOST="$1"
    _H_PATH="$2"
    _H_DEST="$3"
    [ -z "$_H_HOST" ] || [ -z "$_H_PATH" ] || [ -z "$_H_DEST" ] && return 1

    # Ensure clean slate: destination must not exist prior to successful 200 write
    rm -f "$_H_DEST" 2>/dev/null
    _TMP_RAW="/tmp/.autox_https_raw_$$.tmp"
    rm -f "$_TMP_RAW" 2>/dev/null

    printf "GET %s HTTP/1.0\r\nHost: %s\r\nUser-Agent: AutoX/0.12 (Mazda-CMU)\r\nConnection: close\r\n\r\n" "$_H_PATH" "$_H_HOST" | \
    openssl s_client -tls1_2 -ign_eof -connect "${_H_HOST}:443" -servername "${_H_HOST}" -quiet 2>/dev/null > "$_TMP_RAW"

    if [ ! -s "$_TMP_RAW" ]; then
        rm -f "$_TMP_RAW" 2>/dev/null
        return 1
    fi

    # Strictly check HTTP status code on the HTTP response line (skip OpenSSL verify warnings)
    _HTTP_CODE=$(grep -m1 '^HTTP/' "$_TMP_RAW" 2>/dev/null | awk '{print $2}')
    if [ "$_HTTP_CODE" != "200" ]; then
        # 404 Not Found or any other non-200: strictly do NOT create destination file
        rm -f "$_TMP_RAW" 2>/dev/null
        return 1
    fi

    # HTTP 200 OK confirmed: Locate exact byte offset of HTTP header boundary (\r\n\r\n or \n\n)
    # Binary-safe header length calculation: count byte length of header text only
    _HDR_BYTES=$(awk 'BEGIN{len=0} {len += length($0) + 1; if (/^\r?$/) {print len; exit}}' "$_TMP_RAW" 2>/dev/null)

    if [ -n "$_HDR_BYTES" ] && [ "$_HDR_BYTES" -gt 0 ] 2>/dev/null; then
        _START_BYTE=$((_HDR_BYTES + 1))
        # Perform 1:1 bitwise binary extraction via BusyBox tail -c
        tail -c +"$_START_BYTE" "$_TMP_RAW" > "$_H_DEST" 2>/dev/null
    else
        # Fallback if header boundary calculation failed
        rm -f "$_TMP_RAW" "$_H_DEST" 2>/dev/null
        return 1
    fi

    rm -f "$_TMP_RAW" 2>/dev/null

    if [ -s "$_H_DEST" ]; then
        return 0
    else
        rm -f "$_H_DEST" 2>/dev/null
        return 1
    fi
}

# Network Connectivity Check (Approved 3-Stage Pipeline)
# Stage 1: AutoX Wi-Fi Plugin enabled flag
# Direct Connection & Dynamic Catalog Retrieval via Port 443 (Connection: close)
check_network() {
    # 1. Wi-Fi Configuration and Default Placeholder Credential Check
    _WIFI_CONF="$AUTOX_DIR/data/wifi.conf"
    if [ ! -f "$_WIFI_CONF" ] && [ -n "$USB_ROOT" ] && [ -f "$USB_ROOT/autox/data/wifi.conf" ]; then
        _WIFI_CONF="$USB_ROOT/autox/data/wifi.conf"
    fi

    _DEFAULT_CREDS=0
    if [ -f "$_WIFI_CONF" ]; then
        if grep -q '^CLIENT_SSID="YourSSID"' "$_WIFI_CONF" 2>/dev/null || grep -q '^CLIENT_PSK="YourHomeWiFiPassword"' "$_WIFI_CONF" 2>/dev/null; then
            _DEFAULT_CREDS=1
        fi
    fi

    # 2. Wi-Fi Plugin Enablement Check
    _WIFI_ENABLED=0
    if [ -f "$ENABLED_DIR/wifi_enabled" ] || [ -f "$ENABLED_DIR/wifi" ]; then
        _WIFI_ENABLED=1
    elif [ -f "/tmp/mnt/data_persist/autox/plugins/enabled/wifi_enabled" ] || [ -f "/tmp/mnt/data_persist/autox/plugins/enabled/wifi" ]; then
        _WIFI_ENABLED=1
    elif [ -n "$USB_ROOT" ] && { [ -f "$USB_ROOT/autox/plugins/enabled/wifi_enabled" ] || [ -f "$USB_ROOT/autox/plugins/enabled/wifi" ]; }; then
        _WIFI_ENABLED=1
    fi

    if [ "$_WIFI_ENABLED" -eq 0 ]; then
        echo "{\"status\":\"OFFLINE\",\"wifi\":\"DISABLED\",\"default_credentials\":$([ "$_DEFAULT_CREDS" -eq 1 ] && echo "true" || echo "false"),\"reason\":\"WIFI_PLUGIN_DISABLED\",\"message\":\"AutoX Wi-Fi Plugin is disabled. Enable Wi-Fi on dashboard first.\"}"
        return 1
    fi

    if [ "$_DEFAULT_CREDS" -eq 1 ]; then
        echo "{\"status\":\"OFFLINE\",\"wifi\":\"ENABLED\",\"default_credentials\":true,\"reason\":\"DEFAULT_WIFI_CREDENTIALS\",\"message\":\"Default placeholder credentials detected in wifi.conf. Wi-Fi will not work unless SSID and password are updated.\"}"
        return 1
    fi

    _IFACE=$(awk '$2 == "00000000" {print $1; exit}' /proc/net/route 2>/dev/null)
    _HAS_GW=1
    if [ -z "$_IFACE" ]; then
        _HAS_GW=0
        [ -d "/sys/class/net/wlan0" ] && _IFACE="wlan0" || _IFACE="eth0"
    fi

    _IP=$(ifconfig "$_IFACE" 2>/dev/null | grep -o 'inet addr:[0-9.]*' | cut -d: -f2)
    [ -z "$_IP" ] && _IP="NONE"

    _GW_HEX=$(awk -v iface="$_IFACE" '$1 == iface && $2 == "00000000" {print $3; exit}' /proc/net/route 2>/dev/null)
    [ -z "$_GW_HEX" ] && _GW_HEX="NONE"

    _TARGET_BRANCH="$1"
    [ "$_TARGET_BRANCH" != "Prerelease-Branch" ] && _TARGET_BRANCH="Release-Branch"

    _GH_HOST="raw.githubusercontent.com"
    _GH_REPO="AutoXTools/AutoX-System-Tools-Plugins"
    _GH_BRANCH="$_TARGET_BRANCH"

    if [ "$_IP" = "NONE" ] || [ "$_HAS_GW" -eq 0 ] || [ "$_GW_HEX" = "NONE" ]; then
        echo "{\"status\":\"ONLINE_NO_ACCESS\",\"wifi\":\"ENABLED\",\"interface\":\"$_IFACE\",\"ip\":\"$_IP\",\"gateway\":\"$_GW_HEX\",\"dns\":\"SKIPPED\",\"github\":\"FAILED\",\"http_status\":\"\",\"diag_stage\":\"ROUTE\",\"diag_error\":\"Missing IP or default gateway on $_IFACE\",\"reason\":\"NO_DEFAULT_ROUTE\",\"repository\":\"$_GH_REPO\",\"branch\":\"$_GH_BRANCH\",\"message\":\"Wi-Fi enabled but $_IFACE lacks IP or default route.\"}"
        return 1
    fi

    ensure_dns_resolvers 2>/dev/null
    _DNS_SERVERS=$(awk '/^nameserver[ \t]+/{printf "%s,", $2}' /etc/resolv.conf 2>/dev/null | sed 's/,$//')
    [ -z "$_DNS_SERVERS" ] && _DNS_SERVERS="NONE"

    if ! awk '/^nameserver[ \t]+/ && $2 != "127.0.0.1" && $2 != "0.0.0.0" && $2 != "192.168.53.1" {found=1; exit} END{exit !found}' /etc/resolv.conf 2>/dev/null; then
        echo "{\"status\":\"ONLINE_NO_ACCESS\",\"wifi\":\"ENABLED\",\"interface\":\"$_IFACE\",\"ip\":\"$_IP\",\"gateway\":\"$_GW_HEX\",\"dns\":\"$_DNS_SERVERS\",\"github\":\"FAILED\",\"http_status\":\"\",\"diag_stage\":\"DNS\",\"diag_error\":\"No valid external nameserver in /etc/resolv.conf\",\"reason\":\"DNS_RESOLVER_INVALID\",\"repository\":\"$_GH_REPO\",\"branch\":\"$_GH_BRANCH\",\"message\":\"Wi-Fi connected ($_IP) but DNS resolver config invalid ($_DNS_SERVERS).\"}"
        return 1
    fi

    # 2. Direct Atomic Port 443 Socket: Pull catalog.json with Connection: close
    _GH_CATALOG_PATH="/${_GH_REPO}/${_GH_BRANCH}/catalog.json"
    _TMP_CATALOG="/tmp/autox_catalog.json"
    _TMP_ERR="/tmp/.autox_net_err_$$.tmp"
    rm -f "$_TMP_CATALOG" "$_TMP_ERR" 2>/dev/null

    _RAW_RESP=$(printf "GET %s HTTP/1.0\r\nHost: %s\r\nUser-Agent: AutoX/0.12 (Mazda-CMU)\r\nConnection: close\r\n\r\n" "$_GH_CATALOG_PATH" "$_GH_HOST" | \
        openssl s_client -tls1_2 -ign_eof -connect "${_GH_HOST}:443" -servername "${_GH_HOST}" -quiet 2>"$_TMP_ERR")

    _HTTP_STATUS=$(echo "$_RAW_RESP" | grep -m1 '^HTTP/' | awk '{print $2}')
    _DIAG_ERR=$(head -n 3 "$_TMP_ERR" 2>/dev/null | tr '\r\n"' '   ' | sed 's/[\\]/ /g; s/  */ /g; s/^ //; s/ $//' | cut -c1-160)
    rm -f "$_TMP_ERR" 2>/dev/null

    if [ "$_HTTP_STATUS" = "200" ]; then
        echo "$_RAW_RESP" | awk 'BEGIN{seen_http=0; body=0} /^HTTP\// {seen_http=1} seen_http && /^\r?$/ {body=1; next} body {print}' | sed -n '/^{/,$p' > "$_TMP_CATALOG" 2>/dev/null
        if [ -s "$_TMP_CATALOG" ] && grep -q '{' "$_TMP_CATALOG" 2>/dev/null; then
            _CATALOG_CONTENT=$(cat "$_TMP_CATALOG" 2>/dev/null)
            echo "{\"status\":\"ONLINE\",\"wifi\":\"ENABLED\",\"interface\":\"$_IFACE\",\"ip\":\"$_IP\",\"gateway\":\"$_GW_HEX\",\"dns\":\"$_DNS_SERVERS\",\"github\":\"CONNECTED\",\"repository\":\"$_GH_REPO\",\"branch\":\"$_GH_BRANCH\",\"catalog\":$_CATALOG_CONTENT}"
            return 0
        fi
        _DIAG_STAGE="CATALOG_PARSE"
        [ -z "$_DIAG_ERR" ] && _DIAG_ERR="HTTP 200 returned without valid JSON body"
    elif [ -n "$_HTTP_STATUS" ]; then
        _DIAG_STAGE="HTTP"
    elif echo "$_DIAG_ERR" | grep -qiE 'getaddrinfo|name resolution|temporary failure|lookup|nodename|servname'; then
        _DIAG_STAGE="DNS"
    else
        _DIAG_STAGE="TLS"
        [ -z "$_DIAG_ERR" ] && _DIAG_ERR="Empty response from ${_GH_HOST}:443"
    fi

    # Connection to GitHub or catalog.json fetch failed
    echo "{\"status\":\"ONLINE_NO_ACCESS\",\"wifi\":\"ENABLED\",\"interface\":\"$_IFACE\",\"ip\":\"$_IP\",\"gateway\":\"$_GW_HEX\",\"dns\":\"$_DNS_SERVERS\",\"github\":\"FAILED\",\"http_status\":\"$_HTTP_STATUS\",\"diag_stage\":\"$_DIAG_STAGE\",\"diag_error\":\"$_DIAG_ERR\",\"reason\":\"CATALOG_FETCH_FAILED\",\"repository\":\"$_GH_REPO\",\"branch\":\"$_GH_BRANCH\",\"message\":\"GitHub unreachable on $_GH_BRANCH ($_DIAG_STAGE).\"}"
    return 1
}

# Dynamic Catalog Retrieval
get_catalog() {
    check_network "$1"
}

# Download Plugin from Remote Repository to /tmp RAM sandbox
download_plugin() {
    _RAW_ID="$1"
    _TARGET_BRANCH="$2"
    if [ "$_TARGET_BRANCH" != "Prerelease-Branch" ]; then
        _TARGET_BRANCH="Release-Branch"
    fi

    if [ -z "$_RAW_ID" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"No plugin ID specified\"}"
        return 1
    fi
    _TARGET_ID=$(echo "$_RAW_ID" | tr '[:upper:]' '[:lower:]' | sed 's/^\(autox_\)*//; s/^\(installer_\)*//')

    acquire_lock
    ensure_dns_resolvers 2>/dev/null
    log_event "[DOWNLOAD] Initiating download for plugin archive: ${_TARGET_ID} from $_TARGET_BRANCH"
    mkdir -p /tmp/autox_downloads 2>/dev/null
    _DEST_ZIP="/tmp/autox_downloads/autox_${_TARGET_ID}.zip"
    _DEST_PR_FLAG="/tmp/autox_downloads/.autox_${_TARGET_ID}.prerelease"
    _TMP_DL_CATALOG="/tmp/autox_dl_catalog_${_TARGET_ID}_$$.json"
    rm -rf "$_DEST_ZIP" "/tmp/autox_downloads/autox_${_TARGET_ID}.sh" "$_DEST_PR_FLAG" "$_TMP_DL_CATALOG" "/tmp/autox_downloads/extracted_${_TARGET_ID}" 2>/dev/null

    _GH_HOST="raw.githubusercontent.com"
    _GH_REPO="AutoXTools/AutoX-System-Tools-Plugins"
    _GH_BRANCH="$_TARGET_BRANCH"
    _GH_ZIP_PATH="/${_GH_REPO}/${_GH_BRANCH}/autox_${_TARGET_ID}.zip"
    _GH_CATALOG_PATH="/${_GH_REPO}/${_GH_BRANCH}/catalog.json"

    _DL_SUCCESS=0
    # Primary attempt: Download .zip archive
    https_get "$_GH_HOST" "$_GH_ZIP_PATH" "$_DEST_ZIP"
    if [ $? -eq 0 ] && [ -s "$_DEST_ZIP" ]; then
        if ! grep -qi "<html" "$_DEST_ZIP" 2>/dev/null && ! grep -q "^404: Not Found" "$_DEST_ZIP" 2>/dev/null; then
            _DL_SUCCESS=1
        else
            rm -f "$_DEST_ZIP" 2>/dev/null
        fi
    fi

    # Auto-decode Base64 zip if GitHub stored asset in Base64 encoding (UEsDB magic header)
    if [ "$_DL_SUCCESS" -eq 1 ] && [ -s "$_DEST_ZIP" ]; then
        if grep -q "^UEsDB" "$_DEST_ZIP" 2>/dev/null; then
            log_event "[DOWNLOAD] Detected Base64 encoded zip header (UEsDB). Decoding stream to raw binary..."
            if ! openssl base64 -d -in "$_DEST_ZIP" -out "$_DEST_ZIP.tmp" 2>/dev/null; then
                base64 -d "$_DEST_ZIP" > "$_DEST_ZIP.tmp" 2>/dev/null
            fi
            if [ -s "$_DEST_ZIP.tmp" ]; then
                mv -f "$_DEST_ZIP.tmp" "$_DEST_ZIP" 2>/dev/null
            else
                rm -f "$_DEST_ZIP.tmp" 2>/dev/null
            fi
        fi
    fi

    if [ "$_DL_SUCCESS" -ne 1 ] || [ ! -s "$_DEST_ZIP" ]; then
        rm -f "$_DEST_ZIP" "$_DEST_PR_FLAG" "$_TMP_DL_CATALOG" 2>/dev/null
        log_event "[FAILED] Download failed for $_TARGET_ID: asset returned non-200 or does not exist on $_TARGET_BRANCH."
        release_lock
        echo "{\"status\":\"FAILED\",\"message\":\"Remote asset autox_${_TARGET_ID}.zip not found on $_TARGET_BRANCH\"}"
        return 1
    fi

    # Fetch catalog.json directly for $_TARGET_BRANCH (never reuse /tmp/autox_catalog.json)
    https_get "$_GH_HOST" "$_GH_CATALOG_PATH" "$_TMP_DL_CATALOG"
    _CAT_RC=$?
    if [ "$_CAT_RC" -eq 0 ] && [ -s "$_TMP_DL_CATALOG" ]; then
        if grep -qi "<html" "$_TMP_DL_CATALOG" 2>/dev/null || grep -q "^404: Not Found" "$_TMP_DL_CATALOG" 2>/dev/null; then
            rm -f "$_TMP_DL_CATALOG" 2>/dev/null
        fi
    else
        rm -f "$_TMP_DL_CATALOG" 2>/dev/null
    fi

    _EXP_MD5=""
    _EXP_SIZE=""
    if [ -s "$_TMP_DL_CATALOG" ]; then
        _CATALOG_META=$(awk -v tid="$_TARGET_ID" '
        function extract_str(obj, key,    re, s, q) {
            re = "\"" key "\"[ \t\r\n]*:[ \t\r\n]*\"[^\"]*\""
            if (match(obj, re)) {
                s = substr(obj, RSTART, RLENGTH)
                sub("\"" key "\"[ \t\r\n]*:[ \t\r\n]*\"", "", s)
                sub("\"$", "", s)
                return s
            }
            return ""
        }
        function extract_int(obj, key,    re, s) {
            re = "\"" key "\"[ \t\r\n]*:[ \t\r\n]*[0-9]+[ \t\r\n]*([,}])"
            if (match(obj, re)) {
                s = substr(obj, RSTART, RLENGTH)
                sub("\"" key "\"[ \t\r\n]*:[ \t\r\n]*", "", s)
                gsub(/[^0-9]/, "", s)
                return s
            }
            return ""
        }
        BEGIN {
            tid = tolower(tid)
            pkg_depth = 0
            depth = 0
            in_str = 0
            esc = 0
            pkg_buf = ""
            found = 0
        }
        {
            line = $0 "\n"
            n = length(line)
            for (i = 1; i <= n; i++) {
                c = substr(line, i, 1)
                if (pkg_depth == 0) {
                    if (c == " " || c == "\t" || c == "\r" || c == "\n") continue
                    if (c == "[") pkg_depth = 1
                    else if (c == "{") pkg_depth = 2
                    else pkg_depth = 2
                }
                if (in_str) {
                    if (depth == pkg_depth) pkg_buf = pkg_buf c
                    if (esc) {
                        esc = 0
                    } else if (c == "\\") {
                        esc = 1
                    } else if (c == "\"") {
                        in_str = 0
                    }
                    continue
                }
                if (c == "\"") {
                    in_str = 1
                    if (depth == pkg_depth) pkg_buf = pkg_buf c
                    continue
                }
                if (c == "{") {
                    depth++
                    if (depth == pkg_depth) {
                        pkg_buf = "{"
                    }
                    continue
                }
                if (c == "}") {
                    if (depth == pkg_depth) {
                        pkg_buf = pkg_buf "}"
                        id_val = tolower(extract_str(pkg_buf, "id"))
                        if (id_val == tid) {
                            m = tolower(extract_str(pkg_buf, "md5"))
                            sz = extract_int(pkg_buf, "size")
                            print m " " sz
                            found = 1
                            exit 0
                        }
                        pkg_buf = ""
                    }
                    depth--
                    continue
                }
                if (depth == pkg_depth) {
                    pkg_buf = pkg_buf c
                }
            }
        }' "$_TMP_DL_CATALOG" 2>/dev/null)
        _EXP_MD5=$(echo "$_CATALOG_META" | awk '{print $1}' | tr '[:upper:]' '[:lower:]')
        _EXP_SIZE=$(echo "$_CATALOG_META" | awk '{print $2}')
    fi
    rm -f "$_TMP_DL_CATALOG" 2>/dev/null

    _META_VALID=1
    if [ "${#_EXP_MD5}" -ne 32 ]; then
        _META_VALID=0
    fi
    case "$_EXP_MD5" in
        *[!0-9a-f]*) _META_VALID=0 ;;
    esac
    if [ -z "$_EXP_SIZE" ]; then
        _META_VALID=0
    fi
    case "$_EXP_SIZE" in
        *[!0-9]*) _META_VALID=0 ;;
    esac
    if [ "$_META_VALID" -eq 1 ]; then
        if [ "$_EXP_SIZE" -le 0 ] 2>/dev/null; then
            _META_VALID=0
        fi
    fi

    if [ "$_META_VALID" -ne 1 ]; then
        rm -f "$_DEST_ZIP" "$_DEST_PR_FLAG" 2>/dev/null
        log_event "[ERROR] [VERIFY] Missing or invalid md5/size metadata for autox_${_TARGET_ID}.zip in $_TARGET_BRANCH catalog (md5=${_EXP_MD5:-none}, size=${_EXP_SIZE:-none})."
        release_lock
        echo "{\"status\":\"FAILED\",\"reason\":\"MISSING_MD5_METADATA\",\"plugin\":\"$_TARGET_ID\",\"message\":\"Missing or invalid MD5/size metadata in $_TARGET_BRANCH catalog\"}"
        return 1
    fi

    _ACTUAL_BYTES=$(wc -c < "$_DEST_ZIP" 2>/dev/null | tr -cd '0-9')
    if [ -z "$_ACTUAL_BYTES" ] || [ "$_ACTUAL_BYTES" != "$_EXP_SIZE" ]; then
        rm -f "$_DEST_ZIP" "$_DEST_PR_FLAG" 2>/dev/null
        log_event "[ERROR] [VERIFY] Size mismatch for autox_${_TARGET_ID}.zip (expected $_EXP_SIZE bytes, got ${_ACTUAL_BYTES:-0})."
        release_lock
        echo "{\"status\":\"FAILED\",\"reason\":\"SIZE_MISMATCH\",\"plugin\":\"$_TARGET_ID\",\"expected_size\":$_EXP_SIZE,\"actual_size\":${_ACTUAL_BYTES:-0},\"message\":\"Downloaded archive size mismatch\"}"
        return 1
    fi

    _ACTUAL_MD5=$(/usr/bin/md5sum "$_DEST_ZIP" 2>/dev/null | awk '{print $1}' | tr '[:upper:]' '[:lower:]' | tr -cd 'a-f0-9')
    if [ "${#_ACTUAL_MD5}" -ne 32 ] || [ "$_ACTUAL_MD5" != "$_EXP_MD5" ]; then
        rm -f "$_DEST_ZIP" "$_DEST_PR_FLAG" 2>/dev/null
        log_event "[ERROR] [VERIFY] MD5 verification FAILED for autox_${_TARGET_ID}.zip (expected $_EXP_MD5, got ${_ACTUAL_MD5:-none})."
        release_lock
        echo "{\"status\":\"FAILED\",\"reason\":\"MD5_MISMATCH\",\"plugin\":\"$_TARGET_ID\",\"expected_md5\":\"$_EXP_MD5\",\"actual_md5\":\"${_ACTUAL_MD5:-none}\",\"message\":\"Downloaded archive MD5 mismatch\"}"
        return 1
    fi

    if [ "$_TARGET_BRANCH" = "Prerelease-Branch" ]; then
        touch "$_DEST_PR_FLAG" 2>/dev/null
    fi
    log_event "[VERIFY] autox_${_TARGET_ID}.zip MD5 $_EXP_MD5 ($_ACTUAL_BYTES bytes) matches catalog"
    log_event "[DOWNLOAD] Successfully staged autox_${_TARGET_ID}.zip ($_ACTUAL_BYTES bytes) in /tmp"
    release_lock
    echo "{\"status\":\"DOWNLOADED\",\"plugin\":\"$_TARGET_ID\",\"type\":\"zip\",\"size\":$_ACTUAL_BYTES,\"md5\":\"$_EXP_MD5\",\"verified\":true,\"path\":\"$_DEST_ZIP\"}"
    return 0
}

# Rebuild plugins.json and plugins.js registry atomically
rebuild_registry() {
    log_event "[REGISTRY] Rebuilding plugins.json and plugins.js manifest..."
    _WWW_DIR="$AUTOX_DIR/www"
    [ -d "$_WWW_DIR" ] || mkdir -p "$_WWW_DIR" 2>/dev/null

    _TMP_JSON="$_WWW_DIR/plugins.json.tmp"
    _FINAL_JSON="$_WWW_DIR/plugins.json"
    _TMP_JS="$_WWW_DIR/plugins.js.tmp"
    _FINAL_JS="$_WWW_DIR/plugins.js"

    # Prune orphaned enablement flags for uninstalled plugins
    if [ -d "$ENABLED_DIR" ]; then
        for _eflag in "$ENABLED_DIR"/*; do
            [ -f "$_eflag" ] || continue
            _EBASE=$(basename "$_eflag" | sed 's/_enabled$//')
            case "$_EBASE" in
                recovery|drive|plugin_handler|console) continue ;;
                *)
                    if [ ! -f "$PLUGINS_DIR/autox_${_EBASE}.sh" ] && [ ! -f "$PLUGINS_DIR/${_EBASE}.sh" ]; then
                        rm -f "$_eflag" 2>/dev/null
                    fi
                    ;;
            esac
        done
    fi

    echo "{\"plugins\":[" > "$_TMP_JSON"
    echo "window.AUTOX_PLUGINS = [" > "$_TMP_JS"

    _P_FIRST=1
    _SEEN_IDS=" "
    for psh in "$PLUGINS_DIR"/*.sh; do
        [ -f "$psh" ] || continue
        _FNAME=$(basename "$psh")
        case "$_FNAME" in
            *" "*)
                log_event "[REGISTRY WARN] Skipping malformed plugin filename with spaces: $_FNAME"
                continue
                ;;
        esac

        chmod 755 "$psh" 2>/dev/null
        _META=$(/bin/sh "$psh" --meta 2>/dev/null)

        # Strict Zero-Fallback: Plugin script must provide valid metadata via --meta
        if [ -z "$_META" ] || echo "$_META" | grep -qv '^{.*"id"'; then
            log_event "[REGISTRY WARN] Skipping unverified script (no valid --meta JSON): $_FNAME"
            continue
        fi

        if echo "$_META" | grep -q '^{'; then
            _EXT_ID=$(echo "$_META" | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -cd 'a-zA-Z0-9_')
            [ -z "$_EXT_ID" ] && _EXT_ID=$(basename "$psh" .sh | sed 's/^autox_//')
            if echo "$_SEEN_IDS" | grep -q " $_EXT_ID "; then
                log_event "[REGISTRY WARN] Skipping duplicate plugin ID '$_EXT_ID' from $_FNAME"
                continue
            fi
            _SEEN_IDS="$_SEEN_IDS $_EXT_ID "

            if [ -f "$PRERELEASE_DIR/$_EXT_ID" ]; then
                _META=$(echo "$_META" | tr -d '\r\n' | sed 's/}[[:space:]]*$/,"prerelease":true}/')
            fi

            if [ $_P_FIRST -eq 0 ]; then
                echo "," >> "$_TMP_JSON"
                echo "," >> "$_TMP_JS"
            fi
            _P_FIRST=0
            echo "    $_META" >> "$_TMP_JSON"
            echo "  $_META" >> "$_TMP_JS"
        fi
    done

    echo "]}" >> "$_TMP_JSON"
    echo "];" >> "$_TMP_JS"

    if grep -q '"id"' "$_TMP_JSON"; then
        mv -f "$_TMP_JSON" "$_FINAL_JSON" 2>/dev/null
        chmod 644 "$_FINAL_JSON" 2>/dev/null
        mv -f "$_TMP_JS" "$_FINAL_JS" 2>/dev/null
        chmod 644 "$_FINAL_JS" 2>/dev/null
        sync
        log_event "[REGISTRY] Successfully updated $_FINAL_JSON and $_FINAL_JS"
        return 0
    else
        rm -f "$_TMP_JSON" "$_TMP_JS" 2>/dev/null
        log_event "[REGISTRY] Warning: 0 plugins discovered during rebuild."
        return 1
    fi
}

# Core ZIP/SH Deployment Worker (Shared by OTA deploy_plugin and USB install_zip)
_deploy_zip_core() {
    _TARGET_ID="$1"
    _ZIP_SRC="$2"
    _SH_SRC="$3"
    _BATCH_MODE="$4"
    _SOURCE_CHANNEL="$5"
    _EXTRACT_DIR="/tmp/autox_downloads/extracted_${_TARGET_ID}_$$"
    _TMP_B64_ZIP=""
    rm -rf "$_EXTRACT_DIR" 2>/dev/null

    if [ "$_BATCH_MODE" != "--batch" ]; then
        acquire_lock
        trap 'mazda_watchdog_enable; cmu_remount_ro; release_lock' EXIT INT TERM HUP
        cmu_remount_rw
        mazda_watchdog_disable
    fi

    log_event "[DEPLOY] Unpacking and deploying $_TARGET_ID to $PLUGINS_DIR..."
    mkdir -p "$PLUGINS_DIR/enabled" /tmp/autox_downloads 2>/dev/null
    _FINAL_TARGET="$PLUGINS_DIR/autox_${_TARGET_ID}.sh"
    _ALT_TARGET="$PLUGINS_DIR/${_TARGET_ID}.sh"

    _WAS_ENABLED=0
    _FLAG_FILE=""
    if [ "$_BATCH_MODE" != "--batch" ]; then
        if [ -f "$ENABLED_DIR/${_TARGET_ID}_enabled" ]; then
            _WAS_ENABLED=1
            _FLAG_FILE="$ENABLED_DIR/${_TARGET_ID}_enabled"
        elif [ -f "$ENABLED_DIR/$_TARGET_ID" ]; then
            _WAS_ENABLED=1
            _FLAG_FILE="$ENABLED_DIR/$_TARGET_ID"
        fi

        if [ "$_WAS_ENABLED" -eq 1 ]; then
            log_event "[UPGRADE] Plugin $_TARGET_ID is currently active. Disabling service prior to updating..."
            if [ -x "$_FINAL_TARGET" ]; then
                /bin/sh "$_FINAL_TARGET" disable >> "$LOG_DIR/${_TARGET_ID}_service.log" 2>&1 || true
            elif [ -x "$_ALT_TARGET" ]; then
                /bin/sh "$_ALT_TARGET" disable >> "$LOG_DIR/${_TARGET_ID}_service.log" 2>&1 || true
            fi
            [ -n "$_FLAG_FILE" ] && rm -f "$_FLAG_FILE" 2>/dev/null
        fi
    fi

    if [ -n "$_ZIP_SRC" ] && [ -s "$_ZIP_SRC" ]; then
        _UNZIP_INPUT="$_ZIP_SRC"
        if grep -q "^UEsDB" "$_ZIP_SRC" 2>/dev/null; then
            _TMP_B64_ZIP="/tmp/autox_downloads/.autox_b64_${_TARGET_ID}_$$.zip"
            log_event "[UNZIP] Decoding Base64 zip stream (UEsDB) into /tmp..."
            openssl base64 -d -in "$_ZIP_SRC" -out "$_TMP_B64_ZIP" 2>/dev/null || base64 -d "$_ZIP_SRC" > "$_TMP_B64_ZIP" 2>/dev/null
            if [ -s "$_TMP_B64_ZIP" ]; then
                _UNZIP_INPUT="$_TMP_B64_ZIP"
            else
                rm -f "$_TMP_B64_ZIP" 2>/dev/null
                _TMP_B64_ZIP=""
            fi
        fi

        mkdir -p "$_EXTRACT_DIR" 2>/dev/null
        log_event "[UNZIP] Extracting $(basename "$_ZIP_SRC") into RAM sandbox..."
        _UNZIP_OUT=$(unzip -o "$_UNZIP_INPUT" -d "$_EXTRACT_DIR" 2>&1)
        [ -n "$_TMP_B64_ZIP" ] && rm -f "$_TMP_B64_ZIP" 2>/dev/null

        _FOUND_SH=""
        if [ -f "$_EXTRACT_DIR/autox_${_TARGET_ID}.sh" ]; then
            _FOUND_SH="$_EXTRACT_DIR/autox_${_TARGET_ID}.sh"
        elif [ -f "$_EXTRACT_DIR/${_TARGET_ID}.sh" ]; then
            _FOUND_SH="$_EXTRACT_DIR/${_TARGET_ID}.sh"
        else
            _FOUND_SH=$(find "$_EXTRACT_DIR" -type f -name "*.sh" 2>/dev/null | head -n1)
        fi

        if [ -n "$_FOUND_SH" ] && [ -f "$_FOUND_SH" ]; then
            if [ -f "$_EXTRACT_DIR/manifest.json" ]; then
                _M_ID=$(tr -d '\r' < "$_EXTRACT_DIR/manifest.json" 2>/dev/null | awk '{ gsub(/,[ \t]*"/, "\n\""); print }' | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -cd 'a-zA-Z0-9_')
                if [ -n "$_M_ID" ]; then
                    _TARGET_ID=$(echo "$_M_ID" | tr '[:upper:]' '[:lower:]')
                fi
            fi
            _FINAL_TARGET="$PLUGINS_DIR/autox_${_TARGET_ID}.sh"
            _ALT_TARGET="$PLUGINS_DIR/${_TARGET_ID}.sh"

            # Deploy primary script strictly as autox_<id>.sh, then copy only non-.sh support assets
            cp -f "$_FOUND_SH" "$_FINAL_TARGET"
            sed -i 's/\r$//' "$_FINAL_TARGET" 2>/dev/null
            chmod 755 "$_FINAL_TARGET"

            rm -f "$_EXTRACT_DIR/manifest.json" 2>/dev/null
            find "$_EXTRACT_DIR" -type f -name "*.sh" -exec rm -f {} \; 2>/dev/null
            if [ -d "$_EXTRACT_DIR/ui" ]; then
                mkdir -p "$AUTOX_DIR/www/plugins/ui" 2>/dev/null
                cp -rf "$_EXTRACT_DIR/ui/"* "$AUTOX_DIR/www/plugins/ui/" 2>/dev/null || true
                chmod 644 "$AUTOX_DIR/www/plugins/ui/"* 2>/dev/null
                rm -f "$_EXTRACT_DIR/${_TARGET_ID}.js" "$PLUGINS_DIR/${_TARGET_ID}.js" 2>/dev/null
                rm -rf "$_EXTRACT_DIR/ui" 2>/dev/null
            elif [ -f "$_EXTRACT_DIR/${_TARGET_ID}.js" ] && grep -q "AUTOX_PLUGIN_UI" "$_EXTRACT_DIR/${_TARGET_ID}.js" 2>/dev/null; then
                mkdir -p "$AUTOX_DIR/www/plugins/ui" 2>/dev/null
                cp -f "$_EXTRACT_DIR/${_TARGET_ID}.js" "$AUTOX_DIR/www/plugins/ui/${_TARGET_ID}.js" 2>/dev/null
                chmod 644 "$AUTOX_DIR/www/plugins/ui/${_TARGET_ID}.js" 2>/dev/null
                rm -f "$_EXTRACT_DIR/${_TARGET_ID}.js" "$PLUGINS_DIR/${_TARGET_ID}.js" 2>/dev/null
            fi
            cp -rf "$_EXTRACT_DIR"/* "$PLUGINS_DIR/" 2>/dev/null || true

            # Prune non-canonical or browser-suffixed duplicate script files for the same plugin
            [ -f "$_ALT_TARGET" ] && [ "$_ALT_TARGET" != "$_FINAL_TARGET" ] && rm -f "$_ALT_TARGET" 2>/dev/null
            rm -f "$PLUGINS_DIR/autox_${_TARGET_ID} ("*.sh "$PLUGINS_DIR/${_TARGET_ID} ("*.sh 2>/dev/null
            log_event "[UNZIP] Extracted $(basename "$_FOUND_SH") -> $(basename "$_FINAL_TARGET") cleanly."
        else
            _DIR_LIST=$(ls -la "$_EXTRACT_DIR" 2>&1 | tr '\n' ' ')
            _ZIP_SIZE=$(wc -c < "$_ZIP_SRC" 2>/dev/null || echo 0)
            rm -rf "$_EXTRACT_DIR" 2>/dev/null
            log_event "[ERROR] Unzip completed ($_ZIP_SIZE bytes) but no .sh script found in archive. Sandbox: $_DIR_LIST. Unzip Log: $_UNZIP_OUT"
            if [ "$_BATCH_MODE" != "--batch" ]; then
                mazda_watchdog_enable
                cmu_remount_ro
                release_lock
                trap - EXIT INT TERM HUP
            fi
            echo "{\"status\":\"ERROR\",\"message\":\"No .sh script found inside $(basename "$_ZIP_SRC") (${_ZIP_SIZE} bytes).\"}"
            return 1
        fi
    elif [ -n "$_SH_SRC" ] && [ -s "$_SH_SRC" ]; then
        cp -f "$_SH_SRC" "$_FINAL_TARGET"
        sed -i 's/\r$//' "$_FINAL_TARGET" 2>/dev/null
        chmod 755 "$_FINAL_TARGET"
    else
        log_event "[ERROR] Missing package source for $_TARGET_ID."
        if [ "$_BATCH_MODE" != "--batch" ]; then
            mazda_watchdog_enable
            cmu_remount_ro
            release_lock
            trap - EXIT INT TERM HUP
        fi
        echo "{\"status\":\"ERROR\",\"message\":\"Missing package source for $_TARGET_ID.\"}"
        return 1
    fi

    rm -rf "$_EXTRACT_DIR" 2>/dev/null

    log_event "[INSTALL] Invoking /bin/sh $_FINAL_TARGET install..."
    /bin/sh "$_FINAL_TARGET" install >> "$LOG_DIR/${_TARGET_ID}_service.log" 2>&1
    _INSTALL_RC=$?
    if [ $_INSTALL_RC -ne 0 ]; then
        log_event "[ERROR] Installation hook for $_TARGET_ID returned exit code $_INSTALL_RC."
    fi

    if [ "$_BATCH_MODE" != "--batch" ] && [ "$_WAS_ENABLED" -eq 1 ]; then
        log_event "[UPGRADE] Re-enabling plugin $_TARGET_ID after successful update..."
        if /bin/sh "$_FINAL_TARGET" enable >> "$LOG_DIR/${_TARGET_ID}_service.log" 2>&1; then
            touch "$ENABLED_DIR/${_TARGET_ID}_enabled" 2>/dev/null
        else
            log_event "[ERROR] Failed re-enabling plugin $_TARGET_ID after update."
        fi
    fi

    mkdir -p "$RECOVERY_DIR" 2>/dev/null
    _TS=$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "1970-01-01T00:00:00Z")
    _BATCH=$(date +%Y%m%d 2>/dev/null || awk '{print int($1)}' /proc/uptime 2>/dev/null || echo "1")
    if [ -f "$HISTORY_LOG" ]; then
        grep -v "|${_TARGET_ID}$" "$HISTORY_LOG" > "$HISTORY_LOG.tmp" 2>/dev/null || true
        mv -f "$HISTORY_LOG.tmp" "$HISTORY_LOG" 2>/dev/null
    fi
    echo "${_TS}|${_BATCH}|${_TARGET_ID}" >> "$HISTORY_LOG" 2>/dev/null
    rm -f "$ROLLBACK_SENTINEL" 2>/dev/null

    if [ "$_SOURCE_CHANNEL" = "prerelease" ]; then
        mkdir -p "$PRERELEASE_DIR" 2>/dev/null
        touch "$PRERELEASE_DIR/${_TARGET_ID}" 2>/dev/null
    else
        rm -f "$PRERELEASE_DIR/${_TARGET_ID}" 2>/dev/null
    fi

    if [ "$_BATCH_MODE" != "--batch" ]; then
        rebuild_registry
        mazda_watchdog_enable
        cmu_remount_ro
        release_lock
        trap - EXIT INT TERM HUP
    fi

    log_event "[DEPLOY] $_TARGET_ID deployed cleanly (mode=${_BATCH_MODE:-ota})."
    echo "{\"status\":\"INSTALLED\",\"plugin\":\"$_TARGET_ID\",\"version\":\"$VERSION\"}"
    return 0
}

# Deploy Staged Plugin from /tmp to Persistent Flash
deploy_plugin() {
    _RAW_ID="$1"
    if [ -z "$_RAW_ID" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"No plugin ID specified for deploy\"}"
        return 1
    fi
    _TARGET_ID=$(echo "$_RAW_ID" | tr '[:upper:]' '[:lower:]' | sed 's/^\(autox_\)*//; s/^\(installer_\)*//')

    _ZIP_SRC="/tmp/autox_downloads/autox_${_TARGET_ID}.zip"
    _SH_SRC="/tmp/autox_downloads/autox_${_TARGET_ID}.sh"
    _PR_FLAG="/tmp/autox_downloads/.autox_${_TARGET_ID}.prerelease"

    if [ ! -s "$_ZIP_SRC" ] && [ ! -s "$_SH_SRC" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"No staged package found in /tmp. Run download first.\"}"
        return 1
    fi

    _SRC_CHANNEL="release"
    if [ -f "$_PR_FLAG" ]; then
        _SRC_CHANNEL="prerelease"
        rm -f "$_PR_FLAG" 2>/dev/null
    fi

    _deploy_zip_core "$_TARGET_ID" "$_ZIP_SRC" "$_SH_SRC" "" "$_SRC_CHANNEL"
}

# Install Packaged ZIP Directly from USB or Local Path (supports --batch for autoxrun.sh)
install_zip_package() {
    _ZIP_PATH="$1"
    _MODE="$2"
    if [ -z "$_ZIP_PATH" ] || [ ! -s "$_ZIP_PATH" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"ZIP archive not found: $_ZIP_PATH\"}"
        return 1
    fi

    _ZIP_BASE=$(basename "$_ZIP_PATH" .zip | sed 's/ *([0-9][0-9]*)$//')
    _TARGET_ID=$(echo "$_ZIP_BASE" | tr -cd 'a-zA-Z0-9_' | tr '[:upper:]' '[:lower:]' | sed 's/^\(autox_\)*//; s/^\(installer_\)*//')
    if [ -z "$_TARGET_ID" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"Invalid plugin ZIP filename: $_ZIP_BASE\"}"
        return 1
    fi

    _deploy_zip_core "$_TARGET_ID" "$_ZIP_PATH" "" "$_MODE" "usb"
}

# Install Packaged ZIP from USB by canonical plugin ID (strictly scoped to /tmp/mnt/sd*/autox/plugins)
install_usb_plugin() {
    _RAW_ID="$1"
    _MODE="$2"
    if [ -z "$_RAW_ID" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"No plugin ID specified for USB install\"}"
        return 1
    fi
    _TARGET_ID=$(echo "$_RAW_ID" | tr -cd 'a-zA-Z0-9_' | tr '[:upper:]' '[:lower:]' | sed 's/^\(autox_\)*//; s/^\(installer_\)*//')
    if [ -z "$_TARGET_ID" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"Invalid plugin ID for USB install\"}"
        return 1
    fi

    _ZIP_FOUND=""
    for _m in /tmp/mnt/sda1 /tmp/mnt/sdb1; do
        [ -d "$_m/autox/plugins" ] || continue
        if [ -s "$_m/autox/plugins/autox_${_TARGET_ID}.zip" ]; then
            _ZIP_FOUND="$_m/autox/plugins/autox_${_TARGET_ID}.zip"
            break
        elif [ -s "$_m/autox/plugins/${_TARGET_ID}.zip" ]; then
            _ZIP_FOUND="$_m/autox/plugins/${_TARGET_ID}.zip"
            break
        fi
        for _cand in "$_m/autox/plugins"/*.zip; do
            [ -s "$_cand" ] || continue
            _CMID=$(unzip -p "$_cand" manifest.json 2>/dev/null | tr -d '\r' | awk '{ gsub(/,[ \t]*"/, "\n\""); print }' | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -cd 'a-zA-Z0-9_' | tr '[:upper:]' '[:lower:]')
            _CZID=$(basename "$_cand" .zip | sed 's/ *([0-9][0-9]*)$//' | tr -cd 'a-zA-Z0-9_' | tr '[:upper:]' '[:lower:]' | sed 's/^\(autox_\)*//; s/^\(installer_\)*//')
            if [ "$_CMID" = "$_TARGET_ID" ] || [ "$_CZID" = "$_TARGET_ID" ]; then
                _ZIP_FOUND="$_cand"
                break 2
            fi
        done
    done

    if [ -z "$_ZIP_FOUND" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"No USB package found for ${_TARGET_ID} in autox/plugins\"}"
        return 1
    fi

    _deploy_zip_core "$_TARGET_ID" "$_ZIP_FOUND" "" "$_MODE" "usb"
}

# On-Demand USB Packaged Plugin Scanner (reads manifest.json via unzip -p with zero NAND writes)
scan_usb_catalog() {
    _USB_MNT=""
    _USB_PDIR=""
    for _m in /tmp/mnt/sda1 /tmp/mnt/sdb1; do
        if [ -d "$_m/autox/plugins" ]; then
            _USB_MNT="$_m"
            _USB_PDIR="$_m/autox/plugins"
            break
        fi
    done

    if [ -z "$_USB_PDIR" ]; then
        echo "{\"status\":\"NO_USB\",\"packages\":[],\"message\":\"No USB drive with autox/plugins directory detected.\"}"
        return 0
    fi

    _PKGS_JSON="["
    _FIRST=1
    _USB_SEEN_IDS=" "
    for _z in "$_USB_PDIR"/*.zip; do
        [ -s "$_z" ] || continue
        _ZNAME=$(basename "$_z")
        _ZID=$(basename "$_z" .zip | sed 's/ *([0-9][0-9]*)$//' | tr -cd 'a-zA-Z0-9_' | tr '[:upper:]' '[:lower:]' | sed 's/^\(autox_\)*//; s/^\(installer_\)*//')
        [ -z "$_ZID" ] && continue
        _ZBYTES=$(wc -c < "$_z" 2>/dev/null | tr -cd '0-9')
        [ -z "$_ZBYTES" ] && _ZBYTES=0
        _MANIFEST=$(unzip -p "$_z" manifest.json 2>/dev/null | tr -d '\r' | awk '{ gsub(/,[ \t]*"/, "\n\""); print }')

        if [ -n "$_MANIFEST" ] && echo "$_MANIFEST" | grep -q '"id"'; then
            _MID=$(echo "$_MANIFEST" | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -cd 'a-zA-Z0-9_')
            _MTITLE=$(echo "$_MANIFEST" | sed -n 's/.*"title"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -d '"\\')
            _MSUB=$(echo "$_MANIFEST" | sed -n 's/.*"subtitle"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -d '"\\')
            _MAUTH=$(echo "$_MANIFEST" | sed -n 's/.*"author"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -d '"\\')
            _MCAT=$(echo "$_MANIFEST" | sed -n 's/.*"category"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -cd 'a-zA-Z0-9_-')
            _MVER=$(echo "$_MANIFEST" | sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1 | tr -d '"\\')
            _MORD=$(echo "$_MANIFEST" | sed -n 's/.*"order"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p' | head -n1 | tr -cd '0-9')
        else
            _MID="$_ZID"
            _MTITLE="autox_${_ZID}"
            _MSUB="USB Packaged Plugin ($_ZNAME)"
            _MAUTH="AutoX USB"
            _MCAT="access"
            _MVER="0.10"
            _MORD="50"
        fi

        [ -z "$_MID" ] && _MID="$_ZID"
        [ -z "$_MTITLE" ] && _MTITLE="$_MID"
        [ -z "$_MCAT" ] && _MCAT="access"
        [ -z "$_MVER" ] && _MVER="0.10"
        [ -z "$_MORD" ] && _MORD="50"

        if echo "$_USB_SEEN_IDS" | grep -q " $_MID "; then
            continue
        fi
        _USB_SEEN_IDS="$_USB_SEEN_IDS $_MID "

        _ITEM="{\"id\":\"$_MID\",\"title\":\"$_MTITLE\",\"subtitle\":\"$_MSUB\",\"author\":\"$_MAUTH\",\"category\":\"$_MCAT\",\"order\":$_MORD,\"version\":\"$_MVER\",\"size\":\"$_ZBYTES B\",\"target\":\"$_ZNAME\",\"source\":\"USB\"}"
        if [ $_FIRST -eq 0 ]; then
            _PKGS_JSON="${_PKGS_JSON},"
        fi
        _FIRST=0
        _PKGS_JSON="${_PKGS_JSON}${_ITEM}"
    done
    _PKGS_JSON="${_PKGS_JSON}]"

    echo "{\"status\":\"USB_OK\",\"mount\":\"$_USB_MNT\",\"path\":\"$_USB_PDIR\",\"packages\":$_PKGS_JSON}"
    return 0
}

# Remove Installed Plugin from Persistent Flash
remove_plugin() {
    _TARGET_ID="$1"
    if [ -z "$_TARGET_ID" ]; then
        echo "{\"status\":\"ERROR\",\"message\":\"No plugin ID specified for remove\"}"
        return 1
    fi
    _TARGET_ID=$(echo "$_TARGET_ID" | tr '[:upper:]' '[:lower:]')

    case "$_TARGET_ID" in
        drive|plugin_handler|console|recovery|wifi)
            log_event "[BLOCKED] Core protected plugin '$_TARGET_ID' cannot be uninstalled (upgrade only)."
            echo "{\"status\":\"ERROR\",\"message\":\"Protected core plugin '$_TARGET_ID' cannot be uninstalled\"}"
            return 1
            ;;
    esac

    acquire_lock
    trap 'mazda_watchdog_enable; cmu_remount_ro; release_lock' EXIT INT TERM HUP

    log_event "[REMOVE] Removing $_TARGET_ID from $PLUGINS_DIR..."
    cmu_remount_rw
    mazda_watchdog_disable

    _TARGET_SH=""
    if [ -f "$PLUGINS_DIR/autox_${_TARGET_ID}.sh" ]; then
        _TARGET_SH="$PLUGINS_DIR/autox_${_TARGET_ID}.sh"
    elif [ -f "$PLUGINS_DIR/${_TARGET_ID}.sh" ]; then
        _TARGET_SH="$PLUGINS_DIR/${_TARGET_ID}.sh"
    fi

    if [ -n "$_TARGET_SH" ]; then
        log_event "[UNINSTALL] Invoking /bin/sh $_TARGET_SH uninstall..."
        /bin/sh "$_TARGET_SH" uninstall >> "$LOG_DIR/${_TARGET_ID}_service.log" 2>&1
        rm -f "$_TARGET_SH" 2>/dev/null
    fi

    # Clean enabled flags, prerelease markers, and cached downloads
    rm -f "$ENABLED_DIR/${_TARGET_ID}_enabled" "$ENABLED_DIR/$_TARGET_ID" "$PRERELEASE_DIR/${_TARGET_ID}" 2>/dev/null
    rm -f "/tmp/autox_downloads/autox_${_TARGET_ID}.sh" "/tmp/autox_downloads/.autox_${_TARGET_ID}.prerelease" 2>/dev/null

    # Prune from recovery rollback journal (install_history.log)
    if [ -f "$HISTORY_LOG" ]; then
        grep -v "|${_TARGET_ID}$" "$HISTORY_LOG" > "$HISTORY_LOG.tmp" 2>/dev/null || true
        mv -f "$HISTORY_LOG.tmp" "$HISTORY_LOG" 2>/dev/null
    fi

    # Rebuild atomic plugin manifest and synchronous window.AUTOX_PLUGINS
    rebuild_registry

    mazda_watchdog_enable
    cmu_remount_ro
    release_lock
    trap - EXIT INT TERM HUP

    log_event "[REMOVE] $_TARGET_ID uninstalled and registry updated."
    echo "{\"status\":\"REMOVED\",\"plugin\":\"$_TARGET_ID\"}"
    return 0
}

do_enable() {
    mkdir -p "$ENABLED_DIR" 2>/dev/null
    touch "$FLAG" 2>/dev/null
    sync
    log_event "[ENABLE] Plugin Handler enabled."
    echo "Plugin Handler: ENABLED"
}

do_disable() {
    rm -f "$FLAG" 2>/dev/null
    sync
    log_event "[DISABLE] Plugin Handler disabled."
    echo "Plugin Handler: DISABLED"
}

do_install() {
    mkdir -p "$ENABLED_DIR" 2>/dev/null
    mkdir -p "$AUTOX_DIR/data/certs" 2>/dev/null
    chmod 755 "$0" 2>/dev/null
    do_enable
    log_event "[INSTALL] Plugin Handler installed successfully."
}

do_uninstall() {
    do_disable
    rm -rf /tmp/autox_downloads 2>/dev/null
    log_event "[UNINSTALL] Plugin Handler uninstalled."
}

case "$1" in
    status|--status|-s)       get_status ;;
    enable|--enable)          do_enable ;;
    disable|--disable)        do_disable ;;
    install|--install|-i)     do_install ;;
    uninstall|--uninstall|-u) do_uninstall ;;
    net_check|--net-check)    check_network "$2" ;;
    catalog|--catalog)        get_catalog "$2" ;;
    download|--download)      download_plugin "$2" "$3" ;;
    deploy|--deploy|install_pkg) deploy_plugin "$2" ;;
    install_zip|--install-zip) install_zip_package "$2" "$3" ;;
    install_usb|--install-usb) install_usb_plugin "$2" "$3" ;;
    usb_catalog|--usb-catalog) scan_usb_catalog ;;
    remove|--remove|delete|uninstall_pkg) remove_plugin "$2" ;;
    rebuild|--rebuild|rebuild_registry) rebuild_registry ;;
    meta|--meta|info|--info|json|--json) get_meta ;;
    help|--help|-h)
        echo "$PLUGIN_NAME v$VERSION"
        echo "Usage: $0 [status|net_check [branch]|download <id> [branch]|deploy <id>|install_zip <zip> [--batch]|install_usb <id>|usb_catalog|remove <id>|rebuild|install|uninstall|meta]"
        ;;
    *)
        check_network "$2"
        ;;
esac
