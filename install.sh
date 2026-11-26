#!/usr/bin/env bash
# ============================================================================
# RED-KITSUME-V1 - Bash Installation Script
# Supports: Linux, macOS, WSL
# ============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

log()   { echo -e "${CYAN}[*]${RESET} $*"; }
ok()    { echo -e "${GREEN}[✓]${RESET} $*"; }
warn()  { echo -e "${YELLOW}[!]${RESET} $*"; }
err()   { echo -e "${RED}[✗]${RESET} $*" >&2; }
die()   { err "$*"; exit 1; }

banner() {
    echo -e "${BOLD}${RED}"
    cat <<'EOF'
╔═══════════════════════════════════════════════════════════════════════════╗
║                                                                           ║
║   RED-KITSUME-V1 - Installation Script                                    ║
║   Advanced Cyber Security Threat Detection Tool                           ║
║                                                                           ║
╚═══════════════════════════════════════════════════════════════════════════╝
EOF
    echo -e "${RESET}"
}

detect_os() {
    if [[ "$(uname)" == "Darwin" ]]; then
        OS="macos"
    elif grep -qi microsoft /proc/version 2>/dev/null; then
        OS="wsl"
    elif [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS="${ID}"
    else
        OS="unknown"
    fi
    ok "Detected OS: $OS"
}

install_system_deps() {
    log "Installing system dependencies..."

    case "$OS" in
        ubuntu|debian|linuxmint|pop)
            sudo apt-get update -qq
            sudo apt-get install -y --no-install-recommends \
                python3 python3-pip python3-venv python3-dev \
                build-essential libffi-dev libssl-dev \
                libfreetype6-dev libpng-dev libjpeg-dev zlib1g-dev \
                tcpdump iproute2 net-tools curl ca-certificates
            ;;
        fedora|rhel|centos|rocky|almalinux)
            sudo dnf install -y \
                python3 python3-pip python3-devel \
                gcc make libffi-devel openssl-devel \
                freetype-devel libpng-devel libjpeg-turbo-devel zlib-devel \
                tcpdump iproute curl ca-certificates
            ;;
        arch|manjaro)
            sudo pacman -Sy --noconfirm \
                python python-pip base-devel libffi openssl \
                freetype2 libpng libjpeg-turbo zlib \
                tcpdump iproute2 curl ca-certificates
            ;;
        alpine)
            sudo apk add --no-cache \
                python3 python3-dev py3-pip \
                build-base libffi-dev openssl-dev \
                freetype-dev libpng-dev jpeg-dev zlib-dev \
                tcpdump iproute2 curl ca-certificates
            ;;
        macos)
            if ! command -v brew &>/dev/null; then
                die "Homebrew not found. Install from https://brew.sh"
            fi
            brew install python@3.11 libffi openssl freetype libpng jpeg zlib curl
            ;;
        wsl)
            log "WSL detected — installing Debian/Ubuntu dependencies..."
            sudo apt-get update -qq
            sudo apt-get install -y --no-install-recommends \
                python3 python3-pip python3-venv python3-dev \
                build-essential libffi-dev libssl-dev \
                libfreetype6-dev libpng-dev libjpeg-dev zlib1g-dev \
                tcpdump iproute2 net-tools curl ca-certificates
            ;;
        *)
            warn "Unknown OS — skipping system dependency installation."
            warn "Please install Python 3.9+ and pip manually."
            ;;
    esac

    ok "System dependencies installed."
}

create_venv() {
    log "Creating Python virtual environment..."
    if [[ ! -d ".venv" ]]; then
        python3 -m venv .venv
        ok "Virtual environment created at .venv/"
    else
        warn "Virtual environment already exists — reusing."
    fi

    # shellcheck disable=SC1091
    source .venv/bin/activate
    log "Upgrading pip, setuptools, wheel..."
    pip install --quiet --upgrade pip setuptools wheel
    ok "Pip upgraded."
}

install_python_deps() {
    log "Installing Python dependencies..."
    if [[ ! -f "requirements.txt" ]]; then
        die "requirements.txt not found in $SCRIPT_DIR"
    fi
    pip install --quiet -r requirements.txt
    ok "Python dependencies installed."
}

setup_config() {
    log "Setting up configuration..."
    mkdir -p .red_kitsume red_kitsume_reports red_kitsume_temp

    if [[ ! -f ".red_kitsume/config.json" ]]; then
        if [[ -f "config.example.json" ]]; then
            cp config.example.json .red_kitsume/config.json
            ok "Config created from config.example.json"
            warn "Edit .red_kitsume/config.json to add your bot tokens."
        else
            cat > .red_kitsume/config.json <<'JSON'
{
    "discord": { "enabled": false, "token": "", "channel_id": "", "admin_role": "Admin" },
    "telegram": { "enabled": false, "token": "", "chat_id": "" },
    "slack": { "enabled": false, "bot_token": "", "app_token": "", "channel_id": "" },
    "google_chat": { "enabled": false, "credentials": "", "space_id": "" },
    "web": { "enabled": true, "host": "0.0.0.0", "port": 8080, "secret_key": "" },
    "detection": {
        "auto_block_threshold": 5,
        "scan_timeout": 30,
        "monitoring_duration": 60,
        "threat_sensitivity": "medium",
        "enable_real_time_monitoring": true,
        "enable_packet_capture": false
    },
    "reports": { "format": "both", "generate_graphics": true, "auto_generate": true },
    "notifications": { "critical": true, "high": true, "medium": false }
}
JSON
            ok "Default config created."
        fi
    else
        warn "Config already exists — leaving untouched."
    fi
}

run_verification() {
    log "Running dependency verification..."
    python3 requirements-check.py || warn "Some optional dependencies missing."
}

run_tests() {
    log "Running command test suite..."
    python3 test-commands.py || warn "Some tests failed (may be due to missing optional deps)."
}

print_summary() {
    echo
    echo -e "${GREEN}${BOLD}═══════════════════════════════════════════════════════════════${RESET}"
    echo -e "${GREEN}${BOLD}  ✓ RED-KITSUME-V1 installed successfully!${RESET}"
    echo -e "${GREEN}${BOLD}═══════════════════════════════════════════════════════════════${RESET}"
    echo
    echo -e "${BOLD}Next steps:${RESET}"
    echo -e "  1. ${CYAN}source .venv/bin/activate${RESET}"
    echo -e "  2. Edit ${CYAN}.red_kitsume/config.json${RESET} to add platform tokens"
    echo -e "  3. Run: ${CYAN}python3 red_kitsume.py --help${RESET}"
    echo -e "  4. Run web dashboard: ${CYAN}python3 red_kitsume.py web --port 8080${RESET}"
    echo
    echo -e "${BOLD}Packet capture (needs root):${RESET}"
    echo -e "  ${CYAN}sudo setcap cap_net_raw,cap_net_admin=eip \$(readlink -f \$(which python3))${RESET}"
    echo
    echo -e "${BOLD}Docker alternative:${RESET}"
    echo -e "  ${CYAN}docker compose up --build${RESET}"
    echo
}

main() {
    banner
    detect_os

    if [[ "${EUID}" -eq 0 ]]; then
        warn "Running as root — proceeding."
    fi

    install_system_deps
    create_venv
    install_python_deps
    setup_config
    run_verification
    run_tests
    print_summary
}

main "$@"
