#!/bin/sh
# ==============================================================================
# AutoX System Tools Wi-Fi OTA Updater & MD5 Verification CGI Endpoint
# Target Platform: Mazda Connect FW 74.00.324 (BusyBox / OpenSSL 1.0.1u)
# ==============================================================================

PATH=/bin:/usr/bin:/sbin:/usr/sbin:$PATH
export PATH

echo "Content-Type: application/json"
echo "Access-Control-Allow-Origin: *"
echo ""

AUTOX_DIR="/tmp/mnt/data_persist/autox"
ENABLED_DIR="$AUTOX_DIR/plugins/enabled"
LOCK_FILE="/tmp/autox_sys_update.lock"
OTA_DIR="/tmp/autox_sys_ota"
GH_HOST="raw.githubusercontent.com"
GH_REPO="AutoXTools/AutoX-System-Tools"

[ -f "$AUTOX_DIR/lib/autox_lib.sh" ] && . "$AUTOX_DIR/lib/autox_lib.sh"

json_escape() {
    printf '%s' "$1" | tr '\r\n' '  ' | sed 's/\\/\\\\/g; s/"/\\"/g'
}

parse_param() {
    _P_NAME="$1"
    echo "$QUERY_STRING" | sed -n "s/.*[?&]${_P_NAME}=\([^&]*\).*/\1/p; s/^${_P_NAME}=\([^&]*\).*/\1/p" | head -n 1
}

ACTION=$(parse_param "action")
[ -z "$ACTION" ] && ACTION="check"

RAW_CHANNEL=$(parse_param "channel")
RAW_BRANCH=$(parse_param "branch")
if [ "$RAW_CHANNEL" = "nonprod" ] || [ "$RAW_BRANCH" = "PreRelease-Branch" ] || [ "$RAW_BRANCH" = "Prerelease-Branch" ]; then
    GH_BRANCH="PreRelease-Branch"
else
    GH_BRANCH="Release-Branch"
fi

get_installed_version() {
    if [ -f "$AUTOX_DIR/VERSION" ]; then
        tr -d ' \t\r\n' < "$AUTOX_DIR/VERSION" | sed 's/^[vV]//'
        return 0
    fi
    return 1
}

# Compare semver A vs B: prints 1 if A > B, -1 if A < B, 0 if equal
compare_versions() {
    awk -v a="$1" -v b="$2" 'BEGIN {
        gsub(/^[vV]/, "", a); gsub(/^[vV]/, "", b);
        gsub(/-.*/, "", a); gsub(/-.*/, "", b);
        na = split(a, pa, "."); nb = split(b, pb, ".");
        m = (na > nb ? na : nb);
        for (i = 1; i <= m; i++) {
            va = pa[i] + 0; vb = pb[i] + 0;
            if (va > vb) { print 1; exit; }
            if (va < vb) { print -1; exit; }
        }
        print 0;
    }'
}

ensure_dns_resolvers() {
    if ! awk '/^nameserver[ \t]+/ && $2 != "127.0.0.1" && $2 != "0.0.0.0" && $2 != "192.168.53.1" {found=1; exit} END{exit !found}' /etc/resolv.conf 2>/dev/null; then
        if { echo "nameserver 8.8.8.8" > /etc/resolv.conf 2>/dev/null && echo "nameserver 1.1.1.1" >> /etc/resolv.conf 2>/dev/null; }; then
            return 0
        fi
        mount -o remount,rw / 2>/dev/null
        echo "nameserver 8.8.8.8" > /etc/resolv.conf 2>/dev/null
        echo "nameserver 1.1.1.1" >> /etc/resolv.conf 2>/dev/null
        sync
        mount -o remount,ro / 2>/dev/null
    fi
}

check_wifi_ready() {
    _WIFI_CONF="$AUTOX_DIR/data/wifi.conf"
    if [ -f "$_WIFI_CONF" ]; then
        if grep -q '^CLIENT_SSID="YourSSID"' "$_WIFI_CONF" 2>/dev/null || grep -q '^CLIENT_PSK="YourHomeWiFiPassword"' "$_WIFI_CONF" 2>/dev/null; then
            echo "{\"status\":\"OFFLINE\",\"reason\":\"DEFAULT_WIFI_CREDENTIALS\",\"message\":\"Default wifi.conf credentials detected.\"}"
            return 1
        fi
    fi

    _WIFI_ON=0
    if [ -f "$ENABLED_DIR/wifi_enabled" ] || [ -f "$ENABLED_DIR/wifi" ]; then
        _WIFI_ON=1
    fi
    if [ "$_WIFI_ON" -eq 0 ]; then
        echo "{\"status\":\"OFFLINE\",\"reason\":\"WIFI_PLUGIN_DISABLED\",\"message\":\"AutoX Wi-Fi Plugin is disabled.\"}"
        return 1
    fi

    _IFACE=$(awk '$2 == "00000000" {print $1; exit}' /proc/net/route 2>/dev/null)
    if [ -z "$_IFACE" ]; then
        echo "{\"status\":\"ONLINE_NO_ACCESS\",\"reason\":\"NO_DEFAULT_ROUTE\",\"message\":\"Wi-Fi enabled but no default route.\"}"
        return 1
    fi

    _IP=$(ifconfig "$_IFACE" 2>/dev/null | grep -o 'inet addr:[0-9.]*' | cut -d: -f2)
    if [ -z "$_IP" ]; then
        echo "{\"status\":\"ONLINE_NO_ACCESS\",\"reason\":\"NO_IP\",\"message\":\"$_IFACE has no IPv4 address.\"}"
        return 1
    fi

    ensure_dns_resolvers 2>/dev/null
    if ! awk '/^nameserver[ \t]+/ && $2 != "127.0.0.1" && $2 != "0.0.0.0" && $2 != "192.168.53.1" {found=1; exit} END{exit !found}' /etc/resolv.conf 2>/dev/null; then
        echo "{\"status\":\"ONLINE_NO_ACCESS\",\"reason\":\"DNS_RESOLVER_INVALID\",\"message\":\"No valid external nameserver in /etc/resolv.conf.\"}"
        return 1
    fi
    return 0
}

https_get_strict() {
    _HG_PATH="$1"
    _HG_DEST="$2"
    _HG_ERR_OUT="$3"
    [ -z "$_HG_PATH" ] || [ -z "$_HG_DEST" ] && return 1

    rm -f "$_HG_DEST" 2>/dev/null
    _TMP_RAW="/tmp/.autox_sys_raw_$$.tmp"
    _TMP_ERR="/tmp/.autox_sys_err_$$.tmp"
    rm -f "$_TMP_RAW" "$_TMP_ERR" 2>/dev/null

    printf "GET %s HTTP/1.0\r\nHost: %s\r\nUser-Agent: AutoX-OTA/1.0 (Mazda-CMU)\r\nConnection: close\r\n\r\n" "$_HG_PATH" "$GH_HOST" | \
    openssl s_client -tls1_2 -ign_eof -connect "${GH_HOST}:443" -servername "${GH_HOST}" -quiet 2>"$_TMP_ERR" > "$_TMP_RAW"

    HTTPS_HTTP_CODE=""
    HTTPS_CONTENT_LEN=""
    if [ -s "$_TMP_RAW" ]; then
        HTTPS_HTTP_CODE=$(grep -m1 '^HTTP/' "$_TMP_RAW" 2>/dev/null | awk '{print $2}' | tr -cd '0-9')
    fi

    if [ "$HTTPS_HTTP_CODE" != "200" ]; then
        if [ -n "$_HG_ERR_OUT" ]; then
            if [ -n "$HTTPS_HTTP_CODE" ]; then
                echo "HTTP ${HTTPS_HTTP_CODE}" > "$_HG_ERR_OUT" 2>/dev/null
            else
                _ERR_TXT=$(head -n 2 "$_TMP_ERR" 2>/dev/null | tr '\r\n' '  ')
                echo "TLS ${_ERR_TXT:-Connection failed}" > "$_HG_ERR_OUT" 2>/dev/null
            fi
        fi
        rm -f "$_TMP_RAW" "$_TMP_ERR" 2>/dev/null
        return 1
    fi

    HTTPS_CONTENT_LEN=$(awk '
        BEGIN{IGNORECASE=1; in_hdr=1}
        /^\r?$/ {exit}
        in_hdr && /^Content-Length:/ {
            gsub(/[^0-9]/, "", $2);
            print $2;
            exit
        }
    ' "$_TMP_RAW" 2>/dev/null)

    _HDR_BYTES=$(awk 'BEGIN{len=0} {len += length($0) + 1; if (/^\r?$/) {print len; exit}}' "$_TMP_RAW" 2>/dev/null)
    if [ -z "$_HDR_BYTES" ] || [ "$_HDR_BYTES" -le 0 ] 2>/dev/null; then
        rm -f "$_TMP_RAW" "$_TMP_ERR" "$_HG_DEST" 2>/dev/null
        return 1
    fi

    _START_BYTE=$((_HDR_BYTES + 1))
    tail -c +"$_START_BYTE" "$_TMP_RAW" > "$_HG_DEST" 2>/dev/null
    rm -f "$_TMP_RAW" "$_TMP_ERR" 2>/dev/null

    [ -s "$_HG_DEST" ] && return 0
    rm -f "$_HG_DEST" 2>/dev/null
    return 1
}

extract_manifest_field() {
    _MF_FILE="$1"
    _MF_KEY="$2"
    awk -v k="\"${_MF_KEY}\"" '
        BEGIN { in_zip=0; in_files=0 }
        /"zip"[ \t]*:/ { in_zip=1; next }
        /"files"[ \t]*:/ { in_zip=0; in_files=1 }
        in_zip && /\}/ { in_zip=0 }
        !in_zip && !in_files && index($0, k) > 0 {
            sub(/^[^:]*:[ \t]*/, "");
            sub(/,[ \t]*$/, "");
            gsub(/^"|"$/, "");
            print;
            exit;
        }
    ' "$_MF_FILE" 2>/dev/null
}

extract_zip_field() {
    _ZF_FILE="$1"
    _ZF_KEY="$2"
    awk -v k="\"${_ZF_KEY}\"" '
        BEGIN { in_zip=0 }
        /"zip"[ \t]*:/ { in_zip=1; next }
        in_zip && /\}/ { in_zip=0 }
        in_zip && index($0, k) > 0 {
            sub(/^[^:]*:[ \t]*/, "");
            sub(/,[ \t]*$/, "");
            gsub(/^"|"$/, "");
            print;
            exit;
        }
    ' "$_ZF_FILE" 2>/dev/null
}

extract_file_md5() {
    _EF_FILE="$1"
    _EF_PATH="$2"
    awk -v target="\"path\": \"${_EF_PATH}\"" '
        index($0, target) > 0 { found=1; next }
        found && /"md5"[ \t]*:/ {
            sub(/^[^:]*:[ \t]*/, "");
            sub(/,[ \t]*$/, "");
            gsub(/^"|"$/, "");
            print;
            exit;
        }
        found && /\}/ { found=0 }
    ' "$_EF_FILE" 2>/dev/null
}

is_valid_md5() {
    echo "$1" | grep -qE '^[a-f0-9]{32}$'
}

abort_update() {
    _ERR_MSG="$1"
    rm -rf "$OTA_DIR" "$LOCK_FILE" 2>/dev/null
    _ESCAPED=$(json_escape "$_ERR_MSG")
    echo "{\"status\":\"ERROR\",\"branch\":\"$GH_BRANCH\",\"message\":\"$_ESCAPED\"}"
    exit 0
}

# ------------------------------------------------------------------------------
# ACTION: CHECK FOR SYSTEM TOOLS OTA UPDATE
# ------------------------------------------------------------------------------
if [ "$ACTION" = "check" ]; then
    INSTALLED_VER=$(get_installed_version)
    if [ -z "$INSTALLED_VER" ]; then
        echo "{\"status\":\"ERROR\",\"branch\":\"$GH_BRANCH\",\"message\":\"Missing installed VERSION at $AUTOX_DIR/VERSION\"}"
        exit 0
    fi

    if ! check_wifi_ready; then
        exit 0
    fi

    _TMP_MANIFEST="/tmp/.autox_sys_manifest_chk_$$.json"
    _TMP_HTTP_ERR="/tmp/.autox_sys_chk_err_$$.txt"
    if ! https_get_strict "/${GH_REPO}/${GH_BRANCH}/system_manifest.json" "$_TMP_MANIFEST" "$_TMP_HTTP_ERR"; then
        _DETAIL=$(cat "$_TMP_HTTP_ERR" 2>/dev/null | tr '\r\n' '  ')
        rm -f "$_TMP_MANIFEST" "$_TMP_HTTP_ERR" 2>/dev/null
        echo "{\"status\":\"UNAVAILABLE\",\"repo\":\"$GH_REPO\",\"branch\":\"$GH_BRANCH\",\"installed_version\":\"$INSTALLED_VER\",\"reason\":\"MANIFEST_UNREACHABLE\",\"message\":\"$(json_escape "No System Tools OTA manifest on ${GH_BRANCH} (${_DETAIL:-HTTP Error}).")\"}"
        exit 0
    fi
    rm -f "$_TMP_HTTP_ERR" 2>/dev/null

    REMOTE_VER=$(extract_manifest_field "$_TMP_MANIFEST" "version" | tr -d ' \t\r\n')
    COMMIT_NOTES=$(extract_manifest_field "$_TMP_MANIFEST" "commitNotes")
    PUBLISHED_AT=$(extract_manifest_field "$_TMP_MANIFEST" "publishedAt")
    ZIP_FILENAME=$(extract_zip_field "$_TMP_MANIFEST" "filename")
    ZIP_MD5=$(extract_zip_field "$_TMP_MANIFEST" "md5" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-f0-9')
    ZIP_BYTES=$(extract_zip_field "$_TMP_MANIFEST" "bytes" | tr -cd '0-9')
    rm -f "$_TMP_MANIFEST" 2>/dev/null

    if [ -z "$REMOTE_VER" ] || ! is_valid_md5 "$ZIP_MD5" || [ -z "$ZIP_FILENAME" ] || [ -z "$ZIP_BYTES" ]; then
        echo "{\"status\":\"ERROR\",\"repo\":\"$GH_REPO\",\"branch\":\"$GH_BRANCH\",\"installed_version\":\"$INSTALLED_VER\",\"reason\":\"MISSING_MD5_METADATA\",\"message\":\"Remote system_manifest.json on $GH_BRANCH lacks valid ZIP MD5 metadata.\"}"
        exit 0
    fi

    _CMP=$(compare_versions "$REMOTE_VER" "$INSTALLED_VER")
    _HAS_UPDATE="false"
    [ "$_CMP" = "1" ] && _HAS_UPDATE="true"

    echo "{\"status\":\"READY\",\"repo\":\"$GH_REPO\",\"branch\":\"$GH_BRANCH\",\"installed_version\":\"$INSTALLED_VER\",\"available_version\":\"$REMOTE_VER\",\"update_available\":$_HAS_UPDATE,\"zip_filename\":\"$(json_escape "$ZIP_FILENAME")\",\"zip_md5\":\"$ZIP_MD5\",\"zip_bytes\":$ZIP_BYTES,\"published_at\":\"$(json_escape "$PUBLISHED_AT")\",\"notes\":\"$(json_escape "$COMMIT_NOTES")\"}"
    exit 0
fi

# ------------------------------------------------------------------------------
# ACTION: DOWNLOAD, VERIFY MD5, EXTRACT & TRIGGER SILENT REINSTALL
# ------------------------------------------------------------------------------
if [ "$ACTION" = "update" ]; then
    if [ -f "$LOCK_FILE" ]; then
        _LPID=$(cat "$LOCK_FILE" 2>/dev/null | tr -cd '0-9')
        if [ -n "$_LPID" ] && kill -0 "$_LPID" 2>/dev/null; then
            echo "{\"status\":\"ERROR\",\"branch\":\"$GH_BRANCH\",\"message\":\"System Tools OTA update already in progress.\"}"
            exit 0
        fi
    fi
    echo $$ > "$LOCK_FILE" 2>/dev/null

    if ! check_wifi_ready >/dev/null; then
        abort_update "Wi-Fi connection or DNS resolver not ready."
    fi

    [ -x /usr/bin/md5sum ] || abort_update "Required binary /usr/bin/md5sum missing on CMU."
    [ -x /usr/bin/unzip ] || abort_update "Required binary /usr/bin/unzip missing on CMU."

    rm -rf "$OTA_DIR" 2>/dev/null
    mkdir -p "$OTA_DIR/pkg" 2>/dev/null || abort_update "Failed to create /tmp staging directory."

    _MANIFEST_FILE="$OTA_DIR/system_manifest.json"
    _MD5_SIDECAR="$OTA_DIR/autox_system_tools.zip.md5"
    _HTTP_ERR_F="$OTA_DIR/http_err.txt"

    if ! https_get_strict "/${GH_REPO}/${GH_BRANCH}/system_manifest.json" "$_MANIFEST_FILE" "$_HTTP_ERR_F"; then
        _E=$(cat "$_HTTP_ERR_F" 2>/dev/null)
        abort_update "Failed downloading system_manifest.json from $GH_BRANCH ($_E)."
    fi

    REMOTE_VER=$(extract_manifest_field "$_MANIFEST_FILE" "version" | tr -d ' \t\r\n')
    ZIP_FILENAME=$(extract_zip_field "$_MANIFEST_FILE" "filename")
    MANIFEST_MD5=$(extract_zip_field "$_MANIFEST_FILE" "md5" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-f0-9')
    ZIP_BYTES=$(extract_zip_field "$_MANIFEST_FILE" "bytes" | tr -cd '0-9')

    if [ -z "$REMOTE_VER" ] || [ -z "$ZIP_FILENAME" ] || ! is_valid_md5 "$MANIFEST_MD5" || [ -z "$ZIP_BYTES" ] || [ "$ZIP_BYTES" -le 0 ] 2>/dev/null; then
        abort_update "Manifest on $GH_BRANCH missing valid version, zip.filename, zip.md5, or zip.bytes."
    fi

    if ! https_get_strict "/${GH_REPO}/${GH_BRANCH}/${ZIP_FILENAME}.md5" "$_MD5_SIDECAR" "$_HTTP_ERR_F"; then
        _E=$(cat "$_HTTP_ERR_F" 2>/dev/null)
        abort_update "Missing required ${ZIP_FILENAME}.md5 sidecar on $GH_BRANCH ($_E)."
    fi

    SIDECAR_MD5=$(awk '{print $1; exit}' "$_MD5_SIDECAR" 2>/dev/null | tr '[:upper:]' '[:lower:]' | tr -cd 'a-f0-9')
    if ! is_valid_md5 "$SIDECAR_MD5" || [ "$SIDECAR_MD5" != "$MANIFEST_MD5" ]; then
        abort_update "MD5 sidecar mismatch vs system_manifest.json (${SIDECAR_MD5} != ${MANIFEST_MD5})."
    fi

    # Check /tmp tmpfs headroom: require >= 3x archive size + 4096 KB
    _TMP_FREE_KB=$(df -k /tmp 2>/dev/null | tail -n 1 | awk '{print $4}' | tr -cd '0-9')
    _REQ_KB=$(( (ZIP_BYTES * 3 / 1024) + 4096 ))
    if [ -z "$_TMP_FREE_KB" ] || [ "$_TMP_FREE_KB" -lt "$_REQ_KB" ] 2>/dev/null; then
        abort_update "Insufficient RAM in /tmp (${_TMP_FREE_KB:-0} KB free, need ${_REQ_KB} KB)."
    fi

    _ZIP_DEST="$OTA_DIR/$ZIP_FILENAME"
    if ! https_get_strict "/${GH_REPO}/${GH_BRANCH}/${ZIP_FILENAME}" "$_ZIP_DEST" "$_HTTP_ERR_F"; then
        _E=$(cat "$_HTTP_ERR_F" 2>/dev/null)
        abort_update "Failed downloading ${ZIP_FILENAME} from $GH_BRANCH ($_E)."
    fi

    _ACTUAL_BYTES=$(wc -c < "$_ZIP_DEST" 2>/dev/null | tr -cd '0-9')
    if [ "$_ACTUAL_BYTES" != "$ZIP_BYTES" ]; then
        abort_update "Downloaded ZIP size mismatch (expected $ZIP_BYTES bytes, got ${_ACTUAL_BYTES:-0})."
    fi

    _ACTUAL_MD5=$(/usr/bin/md5sum "$_ZIP_DEST" 2>/dev/null | awk '{print $1}' | tr '[:upper:]' '[:lower:]' | tr -cd 'a-f0-9')
    if ! is_valid_md5 "$_ACTUAL_MD5" || [ "$_ACTUAL_MD5" != "$MANIFEST_MD5" ]; then
        abort_update "MD5 verification FAILED for ${ZIP_FILENAME} (expected ${MANIFEST_MD5}, got ${_ACTUAL_MD5:-none})."
    fi

    if ! /usr/bin/unzip -o -q "$_ZIP_DEST" -d "$OTA_DIR/pkg" 2>/dev/null; then
        abort_update "unzip extraction failed after MD5 verification."
    fi

    # Verify extracted core entrypoints against per-file MD5 checksums in manifest
    for _CORE_REL in "autorun.sh" "autox/autoxrun.sh" "autox/VERSION"; do
        _CORE_FILE="$OTA_DIR/pkg/$_CORE_REL"
        [ -s "$_CORE_FILE" ] || abort_update "Extracted archive missing required file: $_CORE_REL"
        _EXP_CORE_MD5=$(extract_file_md5 "$_MANIFEST_FILE" "$_CORE_REL" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-f0-9')
        if is_valid_md5 "$_EXP_CORE_MD5"; then
            _ACT_CORE_MD5=$(/usr/bin/md5sum "$_CORE_FILE" 2>/dev/null | awk '{print $1}' | tr '[:upper:]' '[:lower:]' | tr -cd 'a-f0-9')
            [ "$_ACT_CORE_MD5" = "$_EXP_CORE_MD5" ] || abort_update "Extracted file MD5 mismatch on $_CORE_REL"
        fi
    done

    # Reclaim tmpfs space before launching reinstaller
    rm -f "$_ZIP_DEST" "$_MD5_SIDECAR" "$_HTTP_ERR_F" 2>/dev/null

    RUNNER="$OTA_DIR/pkg/autox/autoxrun.sh"
    cp -f "$RUNNER" /tmp/autox_reinstaller.sh 2>/dev/null || abort_update "Failed staging autox_reinstaller.sh."
    chmod 755 /tmp/autox_reinstaller.sh 2>/dev/null

    rm -f /tmp/autox_uninstall.lock /tmp/autox_reinstall.lock 2>/dev/null
    _TS=$(date +%s 2>/dev/null || echo "0")
    echo "$_TS UNINSTALL STATUS 1 Wi-Fi OTA verified v$REMOTE_VER (MD5 $_ACTUAL_MD5)" > /tmp/autox_com_bus.tmp 2>/dev/null
    mv -f /tmp/autox_com_bus.tmp /tmp/autox_com_bus 2>/dev/null

    (
        trap '' HUP INT TERM CLD
        cd /tmp 2>/dev/null || true
        REINST_LOG="/tmp/autox_reinstall.log"
        export AUTOX_NEW_PASS=""
        export AUTOX_BACKUP_NAND="0"
        export AUTOX_REINSTALL_SOURCE="Wi-Fi OTA"
        export AUTOX_SILENT_MODE="1"
        export AUTOX_USB_DIR="$OTA_DIR/pkg/autox"
        export AUTOX_USB_MOUNT="$OTA_DIR/pkg"

        if command -v setsid >/dev/null 2>&1; then
            setsid /bin/sh /tmp/autox_reinstaller.sh reinstall silent "$OTA_DIR/pkg" </dev/null >>"$REINST_LOG" 2>&1 &
        elif command -v nohup >/dev/null 2>&1; then
            nohup /bin/sh /tmp/autox_reinstaller.sh reinstall silent "$OTA_DIR/pkg" </dev/null >>"$REINST_LOG" 2>&1 &
        else
            (/bin/sh /tmp/autox_reinstaller.sh reinstall silent "$OTA_DIR/pkg" </dev/null >>"$REINST_LOG" 2>&1 &)
        fi
        echo $! > /tmp/autox_reinstall.lock 2>/dev/null
    ) </dev/null >/dev/null 2>&1

    rm -f "$LOCK_FILE" 2>/dev/null
    echo "{\"status\":\"STARTED\",\"repo\":\"$GH_REPO\",\"branch\":\"$GH_BRANCH\",\"version\":\"$REMOTE_VER\",\"md5\":\"$_ACTUAL_MD5\",\"bytes\":$ZIP_BYTES,\"verified\":true}"
    exit 0
fi

echo "{\"status\":\"ERROR\",\"message\":\"Unknown action: $(json_escape "$ACTION")\"}"
exit 0
