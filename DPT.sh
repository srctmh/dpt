#!/data/data/com.termux/files/usr/bin/bash
# ==========================================================
#   SRC TMH DPT - INSTALLER
#   Developed by @SRCTMH
#   Telegram: @srcmax | Channel: @srctmh
# ==========================================================
set -u

# ----------------------------------------------------------
# Paths (self-locating: works no matter where this file is)
# ----------------------------------------------------------
SCRIPT_SOURCE="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SOURCE")" && pwd)"

BASE="$HOME/.srctmh-dpt"
TMP="$BASE/tmp"
ZIP="$TMP/dpt-shell.zip"
EXTRACT="$BASE/runtime"
CONFIG="$BASE/config"
API="https://api.github.com/repos/luoyesiqiu/dpt-shell/releases/latest"
LAUNCHER_SRC="$SCRIPT_DIR/dpt"
TOOL_VERSION="1.0.0"

# ----------------------------------------------------------
# UI helpers
# ----------------------------------------------------------
BOLD=""; RESET=""; GREEN=""; RED=""; CYAN=""; YELLOW=""
if [ -t 1 ]; then
    BOLD="$(printf '\033[1m')"
    RESET="$(printf '\033[0m')"
    GREEN="$(printf '\033[32m')"
    RED="$(printf '\033[31m')"
    CYAN="$(printf '\033[36m')"
    YELLOW="$(printf '\033[33m')"
fi

box_top()    { printf "╔══════════════════════════════════════╗\n"; }
box_mid()    { printf "╠══════════════════════════════════════╣\n"; }
box_bot()    { printf "╚══════════════════════════════════════╝\n"; }
box_line() {
    # ANSI-safe padding: inner width 38, minus 1 leading + 1 trailing
    # space reserved = 36-char budget for visible text. Overly long
    # text is truncated so the box border never breaks.
    local raw="$1"
    local visible
    visible="$(printf '%s' "$raw" | sed -E 's/\x1b\[[0-9;]*m//g')"
    local len=${#visible}
    local width=36

    if [ "$len" -gt "$width" ]; then
        local truncated="${visible:0:$((width - 1))}…"
        printf "║ %s ║\n" "$truncated"
        return
    fi

    local pad=$((width - len))
    [ "$pad" -lt 0 ] && pad=0
    local spaces=""
    local i=0
    while [ "$i" -lt "$pad" ]; do
        spaces="$spaces "
        i=$((i + 1))
    done
    printf "║ %s%s ║\n" "$raw" "$spaces"
}

banner() {
    clear 2>/dev/null || true
    box_top
    box_line "${BOLD}SRC TMH DPT INSTALLER${RESET}"
    box_line "APK / AAB Protection Suite Setup"
    box_bot
    echo
}

step_ok()   { printf "  ${GREEN}[✓]${RESET} %s\n" "$1"; }
step_fail() { printf "  ${RED}[✗]${RESET} %s\n" "$1"; }
step_info() { printf "  ${CYAN}[i]${RESET} %s\n" "$1"; }

error_box() {
    local step="$1" reason="$2"
    echo
    box_top
    box_line "${RED}INSTALLATION FAILED ✗${RESET}"
    box_mid
    box_line "Step   : $step"
    box_line "Reason : $reason"
    box_bot
    echo
    echo "Please check the issue above and run this script again."
    echo "Need help? Contact @SRCTMH on Telegram (@srcmax)."
    echo
}

die() {
    error_box "${CURRENT_STEP:-Setup}" "$1"
    cleanup_partial
    exit 1
}

cleanup_partial() {
    rm -rf "$TMP" 2>/dev/null || true
}

on_interrupt() {
    echo
    echo
    box_top
    box_line "${YELLOW}Setup interrupted safely.${RESET}"
    box_line "No changes were left broken."
    box_mid
    box_line "Thanks for trying SRC TMH DPT!"
    box_line "Developed by @SRCTMH"
    box_bot
    cleanup_partial
    exit 130
}
trap on_interrupt INT TERM

# ----------------------------------------------------------
# Start
# ----------------------------------------------------------
banner
CURRENT_STEP="System Check"

box_top
box_line "${BOLD}SYSTEM CHECK${RESET}"
box_mid

command -v pkg >/dev/null 2>&1 || {
    box_bot
    die "Termux was not detected. Please run this inside Termux."
}
step_ok_line="Termux detected"
box_line "${GREEN}[✓]${RESET} Termux detected"

if [ -d "/storage/emulated/0" ]; then
    box_line "${GREEN}[✓]${RESET} Storage accessible"
else
    box_line "${YELLOW}[!]${RESET} Storage not accessible"
    box_bot
    echo
    echo "Run: termux-setup-storage"
    echo "Then run this installer again."
    exit 1
fi

CURRENT_STEP="Network Check"
if curl -fsS --connect-timeout 10 -o /dev/null "https://api.github.com" 2>/dev/null; then
    box_line "${GREEN}[✓]${RESET} Internet connection OK"
else
    box_bot
    die "No internet connection. Please check your network."
fi

CURRENT_STEP="Disk Space Check"
AVAIL_KB=$(df "$HOME" 2>/dev/null | awk 'NR==2 {print $4}')
if [ -n "${AVAIL_KB:-}" ] && [ "$AVAIL_KB" -lt 204800 ] 2>/dev/null; then
    box_bot
    die "Not enough free storage (need at least 200MB free)."
fi
box_line "${GREEN}[✓]${RESET} Sufficient storage available"
box_bot
echo

# ----------------------------------------------------------
# Dependencies
# ----------------------------------------------------------
CURRENT_STEP="Installing Dependencies"
box_top
box_line "${BOLD}INSTALLING DEPENDENCIES${RESET}"
box_mid

pkg update -y >/dev/null 2>&1 || true
box_line "${GREEN}[✓]${RESET} Package list updated"

if pkg install -y openjdk-21 curl wget unzip >/dev/null 2>&1; then
    box_line "${GREEN}[✓]${RESET} Core dependencies installed"
else
    box_bot
    die "Could not install required dependencies (Java/curl/wget/unzip)."
fi
box_bot
echo

CURRENT_STEP="Java Check"
box_top
box_line "${BOLD}VERIFYING JAVA${RESET}"
box_mid
if java -version >/dev/null 2>&1; then
    box_line "${GREEN}[✓]${RESET} Java runtime ready"
else
    box_bot
    die "Java is installed but not working correctly."
fi
box_bot
echo

# ----------------------------------------------------------
# Fetch official release
# ----------------------------------------------------------
CURRENT_STEP="Fetching Release Info"
box_top
box_line "${BOLD}DOWNLOADING DPT-SHELL ENGINE${RESET}"
box_mid

mkdir -p "$TMP"
RELEASE="$TMP/release.json"

if curl -fL --retry 5 --retry-delay 2 --connect-timeout 20 \
    -H "Accept: application/vnd.github+json" \
    "$API" -o "$RELEASE" 2>/dev/null; then
    box_line "${GREEN}[✓]${RESET} Release info fetched"
else
    box_bot
    die "Could not reach GitHub to fetch the latest release."
fi

ASSET_URL=$(
    grep -oE '"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]+\.zip"' "$RELEASE" 2>/dev/null |
    sed -E 's/.*"browser_download_url"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/' |
    head -n 1
)
RELEASE_TAG=$(
    grep -oE '"tag_name"[[:space:]]*:[[:space:]]*"[^"]+"' "$RELEASE" 2>/dev/null |
    sed -E 's/.*"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/' |
    head -n 1
)

if [ -z "$ASSET_URL" ]; then
    box_bot
    die "Could not find the official DPT-Shell package in the release."
fi
box_line "${GREEN}[✓]${RESET} Located package: ${RELEASE_TAG:-unknown}"

CURRENT_STEP="Downloading Package"
rm -f "$ZIP"
if curl -fL --retry 5 --retry-delay 3 --connect-timeout 20 --max-time 1800 \
    -o "$ZIP" "$ASSET_URL" 2>/dev/null; then
    box_line "${GREEN}[✓]${RESET} Package downloaded"
else
    box_bot
    die "Download failed. Check your connection and try again."
fi

if [ ! -s "$ZIP" ]; then
    box_bot
    die "Downloaded file is empty."
fi

CURRENT_STEP="Verifying Package"
if unzip -t "$ZIP" >/dev/null 2>&1; then
    box_line "${GREEN}[✓]${RESET} Package integrity verified"
else
    box_bot
    die "Downloaded package is corrupted. Please run the installer again."
fi
box_bot
echo

# ----------------------------------------------------------
# Extract
# ----------------------------------------------------------
CURRENT_STEP="Extracting Package"
box_top
box_line "${BOLD}FINALIZING SETUP${RESET}"
box_mid

rm -rf "$EXTRACT"
mkdir -p "$EXTRACT"

if unzip -q "$ZIP" -d "$EXTRACT"; then
    box_line "${GREEN}[✓]${RESET} Files extracted"
else
    box_bot
    die "Could not extract the DPT-Shell package."
fi

JAR=$(find "$EXTRACT" -type f -name "dpt.jar" -print | head -n 1)
if [ -z "$JAR" ]; then
    box_bot
    die "dpt.jar was not found inside the official package."
fi
RUNTIME_DIR="$(dirname "$JAR")"
box_line "${GREEN}[✓]${RESET} Engine located"

if [ ! -d "$RUNTIME_DIR/shell-files" ]; then
    SHELL_DIR=$(find "$EXTRACT" -type d -name "shell-files" -print | head -n 1)
    if [ -z "$SHELL_DIR" ]; then
        box_bot
        die "Required shell-files were missing from the official package."
    fi
fi
box_line "${GREEN}[✓]${RESET} Shell files verified"

# ----------------------------------------------------------
# Config
# ----------------------------------------------------------
mkdir -p "$BASE"
cat > "$CONFIG" <<EOF
DPT_JAR=$JAR
DPT_RUNTIME=$RUNTIME_DIR
DPT_ENGINE_VERSION=${RELEASE_TAG:-unknown}
TOOL_VERSION=$TOOL_VERSION
INSTALL_DIR=$SCRIPT_DIR
EOF
box_line "${GREEN}[✓]${RESET} Configuration saved"

# ----------------------------------------------------------
# Install launcher (self-locating — same folder as this script)
# ----------------------------------------------------------
CURRENT_STEP="Installing Launcher"

if [ ! -f "$LAUNCHER_SRC" ]; then
    box_bot
    die "Launcher file 'dpt' was not found next to DPT.sh. Keep both files in the same folder."
fi

chmod +x "$LAUNCHER_SRC" 2>/dev/null || true
mkdir -p "$PREFIX/bin"

if cp "$LAUNCHER_SRC" "$PREFIX/bin/dpt"; then
    chmod 755 "$PREFIX/bin/dpt"
    box_line "${GREEN}[✓]${RESET} Launcher installed"
else
    box_bot
    die "Could not install the 'dpt' command."
fi

box_line "${GREEN}[✓]${RESET} Cleaning temporary files"
rm -rf "$TMP"
box_bot
echo

# ----------------------------------------------------------
# Done
# ----------------------------------------------------------
box_top
box_line "${GREEN}${BOLD}INSTALLATION COMPLETE ✓${RESET}"
box_mid
box_line "Version  : $TOOL_VERSION"
box_line "Engine   : ${RELEASE_TAG:-unknown}"
box_line "Location : ~/.srctmh-dpt"
box_line "Command  : dpt"
box_bot
echo
echo "  Type ${BOLD}dpt${RESET} to launch the tool."
echo
echo "  Developed by @SRCTMH"
echo "  Telegram: @srcmax  |  Channel: @srctmh"
echo
