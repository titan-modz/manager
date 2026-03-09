#!/bin/bash
# HyzexNodes Installer · Potterheader / AsheoCloud
# Run via install.sh key "flashzznodess". Same menu as Eagle: LXC/LXD, FVM, HVM, LXC Bot.

set -e

SCRIPT_BASE="${HYZEX_SCRIPT_BASE:-https://raw.githubusercontent.com/systematicCoder/asheocloud-tools/main}"
INSTALL_DIR="${HYZEX_INSTALL_DIR:-/root/hyzex}"
NODE_INSTALL_DIR="${HYZEX_NODE_INSTALL_DIR:-/root/hyzex-node}"
LXC_BOT_DIR="${LXC_BOT_DIR:-/root/lxcv6}"
HVM_BOT_DIR="${HVM_BOT_DIR:-/root/hvm-dc-bot}"
WHITE='\033[1;37m'
GRAY='\033[0;37m'
NC='\033[0m'

line() { echo -e "${WHITE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; }
ok() { echo -e "${WHITE}✔ $1${NC}"; }
step() { echo -e "${GRAY}➜ $1${NC}"; }
err() { echo -e "${WHITE}❌ $1${NC}"; }

detect_os() {
  OS_ID=""
  OS_VERSION_ID=""
  if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS_ID="$ID"
    OS_VERSION_ID="$VERSION_ID"
  fi
}

ensure_python_and_pip() {
  step "Checking / installing Python3 and pip..."
  detect_os

  if ! command -v python3 >/dev/null 2>&1; then
    case "$OS_ID" in
      ubuntu)
        apt-get update -qq 2>/dev/null || true
        if echo "$OS_VERSION_ID" | grep -q '^22\.'; then
          apt-get install -y -qq software-properties-common 2>/dev/null || true
          add-apt-repository -y ppa:deadsnakes/ppa 2>/dev/null || true
          apt-get update -qq 2>/dev/null || true
          apt-get install -y -qq python3.13 python3.13-venv python3.13-distutils 2>/dev/null || true
        fi
        apt-get install -y -qq python3 python3-venv python3-pip 2>/dev/null || \
        apt-get install -y python3 python3-pip
        ;;
      debian)
        apt-get update -qq 2>/dev/null || true
        apt-get install -y -qq python3 python3-venv python3-pip 2>/dev/null || \
        apt-get install -y python3 python3-pip
        ;;
      *)
        apt-get update -qq 2>/dev/null || true
        apt-get install -y -qq python3 python3-pip 2>/dev/null || true
        ;;
    esac
  fi

  if ! command -v python3 >/dev/null 2>&1; then
    for ver in 3.13 3.12 3.11 3.10; do
      if command -v python$ver >/dev/null 2>&1; then
        ln -sf "$(command -v python$ver)" /usr/bin/python3 2>/dev/null || true
        break
      fi
    done
  fi

  if ! command -v python >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
    mkdir -p /usr/local/bin 2>/dev/null || true
    ln -sf "$(command -v python3)" /usr/local/bin/python 2>/dev/null || true
  fi

  if [ "$OS_ID" = "ubuntu" ] && echo "$OS_VERSION_ID" | grep -q '^22\.'; then
    if command -v python3.13 >/dev/null 2>&1; then
      if ! grep -q 'alias python3=' /root/.bashrc 2>/dev/null; then
        {
          echo ""
          echo "# Prefer Python 3.13 for HVM/FVM tools"
          echo "alias python3=python3.13"
        } >> /root/.bashrc
      fi
      if ! grep -q 'alias pip3=' /root/.bashrc 2>/dev/null; then
        {
          echo "alias pip3='python3.13 -m pip'"
        } >> /root/.bashrc
      fi
    fi
  fi

  if ! python3 -m pip --version >/dev/null 2>&1; then
    case "$OS_ID" in
      ubuntu|debian)
        apt-get install -y -qq python3-pip 2>/dev/null || \
        python3 -m ensurepip 2>/dev/null || true
        ;;
      *)
        python3 -m ensurepip 2>/dev/null || true
        ;;
    esac
  fi

  mkdir -p /root/.config/pip
  printf '[global]\nbreak-system-packages = true\n' > /root/.config/pip/pip.conf 2>/dev/null || true
  ok "Python3 and pip ready"
}

banner() {
  clear
  echo -e "${WHITE}"
  # Note: If you want to keep the remote curl, you must update 'hyzexascii' on your repo.
  # Otherwise, it falls back to this local ASCII art:
  curl -fsSL "${SCRIPT_BASE}/hyzexascii" 2>/dev/null || cat << 'ASCII'
 _   _                       _   _           _           
| | | |_   _  ___ ___ _   _ | \ | | ___   __| | ___  ___ 
| |_| | | |  |_  / _ \ \/ / |  \| |/ _ \ / _` |/ _ \/ __|
|  _  | |_| | / /  __/>  <  | |\  | (_) | (_| |  __/\__ \
|_| |_|\__, / ___\___/_/\_\ |_| \_|\___/ \__,_|\___||___/
       |___/                                             
ASCII
  echo -e "${NC}"
  line
  echo -e "${WHITE}    HyzexNodes Installer · Potterheader${NC}"
  line
  echo ""
}

do_lxd_setup() {
  line
  echo -e "${WHITE}  LXC/LXD setup${NC}"
  step "Installing snapd and LXD..."
  if ! command -v snap >/dev/null 2>&1; then
    apt-get install -y -qq snapd
  fi
  systemctl enable --now snapd.socket 2>/dev/null || true
  if [ ! -L /snap ] && [ -d /var/lib/snapd/snap ]; then
    ln -sf /var/lib/snapd/snap /snap 2>/dev/null || true
  fi
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    snap list >/dev/null 2>&1 && break
    sleep 1
  done
  if ! snap list lxd >/dev/null 2>&1; then
    snap install lxd --channel=latest/stable
  fi
  ok "LXD installed"

  echo ""
  echo -e "${WHITE}  Storage directory for LXD (dir backend). Press Enter for default.${NC}"
  echo -e "${GRAY}  Default: /var/lib/lxd${NC}"
  printf "  Path: "
  read -r LXD_STORAGE_DIR
  LXD_STORAGE_DIR="${LXD_STORAGE_DIR:-/var/lib/lxd}"
  LXD_STORAGE_DIR="$(echo "$LXD_STORAGE_DIR" | xargs)"
  [ -z "$LXD_STORAGE_DIR" ] && LXD_STORAGE_DIR="/var/lib/lxd"
  mkdir -p "$LXD_STORAGE_DIR"

  step "Initializing LXD (preseed YAML)..."
  LXD_PRESEED="$(mktemp)"
  cat > "$LXD_PRESEED" << EOF
config: {}
cluster: null
networks:
- config: {}
  description: ""
  name: lxdbr0
  type: ""
  project: default
storage_pools:
- config:
    source: $LXD_STORAGE_DIR
  description: ""
  name: default
  driver: dir
profiles:
- config: {}
  description: ""
  devices:
    eth0:
      name: eth0
      network: lxdbr0
      type: nic
    root:
      path: /
      pool: default
      type: disk
  name: default
projects: []
EOF
  if lxd init --preseed < "$LXD_PRESEED" 2>/dev/null; then
    ok "LXD initialized"
  else
    echo -e "${GRAY}  Preseed failed; trying auto init...${NC}"
    lxd init --auto --storage-backend=dir --storage-pool=default --storage-pool-source="$LXD_STORAGE_DIR" 2>/dev/null && ok "LXD initialized" || echo -e "${GRAY}  Run 'lxd init' manually if needed.${NC}"
  fi
  rm -f "$LXD_PRESEED"

  CUR_USER="${SUDO_USER:-$(whoami)}"
  if groups "$CUR_USER" 2>/dev/null | grep -q '\blxd\b'; then
    echo -e "${GRAY}  User $CUR_USER already in lxd group.${NC}"
  else
    usermod -aG lxd "$CUR_USER" 2>/dev/null && ok "Added $CUR_USER to lxd group" || echo -e "${GRAY}  Add yourself later: sudo usermod -aG lxd \$USER${NC}"
  fi
  line
  echo -e "${WHITE}  LXC/LXD setup done.${NC}"
  line
}

LXC_BOT_ENV="${LXC_BOT_DIR}/.env"
lxc_bot_env_defaults() {
  cat << EOF
DISCORD_TOKEN=urtoken
BOT_NAME=Hyzex Development
PREFIX=!
YOUR_SERVER_IP=127.0.0.1
MAIN_ADMIN_ID=1421860082894766183
VPS_USER_ROLE_ID=1439255320395513977
DEFAULT_STORAGE_POOL=default
BOT_VERSION=4.0
BOT_DEVELOPER=@potterheader
EOF
}

do_lxc_bot_install() {
  line
  echo -e "${WHITE}  LXC Discord Bot install${NC}"
  step "Creating ${LXC_BOT_DIR}..."
  mkdir -p "$LXC_BOT_DIR"
  step "Downloading bot.py..."
  WORKER_BASE="${HYZEX_WORKER_BASE:-https://manager.asheocloud.workers.dev}"
  if ! curl -fsSL -o "${LXC_BOT_DIR}/bot.py" "${SCRIPT_BASE}/LXC%20Bot/bot.py" 2>/dev/null; then
    if ! curl -fsSL -o "${LXC_BOT_DIR}/bot.py" "${WORKER_BASE}/LXC%20Bot/bot.py" 2>/dev/null; then
      err "Could not download bot.py. Ensure 'LXC Bot/bot.py' exists in the repo."
      return 1
    fi
  fi
  ok "bot.py installed"
  ensure_python_and_pip
  step "Installing discord and PyNaCl..."
  if ! python3 -m pip install --break-system-packages discord PyNaCl -q 2>/dev/null; then
    python3 -m pip install discord PyNaCl -q 2>/dev/null || true
  fi
  ok "Dependencies installed"
  if [ ! -f "$LXC_BOT_ENV" ]; then
    step "Creating .env with defaults..."
    lxc_bot_env_defaults > "$LXC_BOT_ENV"
    ok ".env created"
  fi
  step "Creating systemd service (lxc-v6.service)..."
  cat > /etc/systemd/system/lxc-v6.service << EOF
[Unit]
Description=LXC V6 Discord Bot
After=network.target

[Service]
User=root
WorkingDirectory=${LXC_BOT_DIR}
EnvironmentFile=${LXC_BOT_ENV}
Environment="PYTHONUNBUFFERED=1"
ExecStart=/usr/bin/python3 ${LXC_BOT_DIR}/bot.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
  ok "Service file created"
  systemctl daemon-reload
  systemctl enable lxc-v6
  systemctl start lxc-v6 2>/dev/null || true
  ok "LXC Bot service enabled"
  line
  echo -e "${WHITE}  LXC Bot installed at ${LXC_BOT_DIR}${NC}"
  echo -e "${GRAY}  Edit settings: run this script and choose 'Edit LXC Bot settings'${NC}"
  line
}

do_lxc_bot_edit() {
  if [ ! -d "$LXC_BOT_DIR" ] || [ ! -f "${LXC_BOT_DIR}/bot.py" ]; then
    line
    err "LXC Bot not installed. Choose 'Install LXC Bot' first."
    line
    return
  fi
  [ -f "$LXC_BOT_ENV" ] || lxc_bot_env_defaults > "$LXC_BOT_ENV"
  while true; do
    line
    echo -e "${WHITE}  LXC Bot — Edit settings${NC}"
    echo -e "${WHITE}1)${NC} View current settings"
    echo -e "${WHITE}2)${NC} Update Discord token"
    echo -e "${WHITE}3)${NC} Update BOT_NAME"
    echo -e "${WHITE}4)${NC} Update PREFIX"
    echo -e "${WHITE}5)${NC} Update YOUR_SERVER_IP"
    echo -e "${WHITE}6)${NC} Update MAIN_ADMIN_ID"
    echo -e "${WHITE}7)${NC} Update VPS_USER_ROLE_ID"
    echo -e "${WHITE}8)${NC} Update DEFAULT_STORAGE_POOL"
    echo -e "${WHITE}0)${NC} Back to main menu"
    line
    printf "${GRAY}Select [0-8]: ${NC}"
    read -r sub
    case "$sub" in
      1)
        echo ""
        if [ -f "$LXC_BOT_ENV" ]; then
          while IFS= read -r l; do
            [ -z "$l" ] && continue
            if [[ "$l" == DISCORD_TOKEN=* ]]; then echo "DISCORD_TOKEN=***REDACTED***"; else echo "$l"; fi
          done < "$LXC_BOT_ENV"
        else
          echo "No .env found"
        fi
        echo ""
        ;;
      2) printf "  New DISCORD_TOKEN: "; read -r val; [ -n "$val" ] && (grep -q '^DISCORD_TOKEN=' "$LXC_BOT_ENV" 2>/dev/null && sed -i "s|^DISCORD_TOKEN=.*|DISCORD_TOKEN=$val|" "$LXC_BOT_ENV" || echo "DISCORD_TOKEN=$val" >> "$LXC_BOT_ENV"); systemctl restart lxc-v6 2>/dev/null; ok "Token updated" ;;
      3) printf "  New BOT_NAME: "; read -r val; [ -n "$val" ] && (grep -q '^BOT_NAME=' "$LXC_BOT_ENV" 2>/dev/null && sed -i "s|^BOT_NAME=.*|BOT_NAME=$val|" "$LXC_BOT_ENV" || echo "BOT_NAME=$val" >> "$LXC_BOT_ENV"); systemctl restart lxc-v6 2>/dev/null; ok "Updated" ;;
      4) printf "  New PREFIX: "; read -r val; [ -n "$val" ] && (grep -q '^PREFIX=' "$LXC_BOT_ENV" 2>/dev/null && sed -i "s|^PREFIX=.*|PREFIX=$val|" "$LXC_BOT_ENV" || echo "PREFIX=$val" >> "$LXC_BOT_ENV"); systemctl restart lxc-v6 2>/dev/null; ok "Updated" ;;
      5) printf "  New YOUR_SERVER_IP: "; read -r val; [ -n "$val" ] && (grep -q '^YOUR_SERVER_IP=' "$LXC_BOT_ENV" 2>/dev/null && sed -i "s|^YOUR_SERVER_IP=.*|YOUR_SERVER_IP=$val|" "$LXC_BOT_ENV" || echo "YOUR_SERVER_IP=$val" >> "$LXC_BOT_ENV"); systemctl restart lxc-v6 2>/dev/null; ok "Updated" ;;
      6) printf "  New MAIN_ADMIN_ID: "; read -r val; [ -n "$val" ] && (grep -q '^MAIN_ADMIN_ID=' "$LXC_BOT_ENV" 2>/dev/null && sed -i "s|^MAIN_ADMIN_ID=.*|MAIN_ADMIN_ID=$val|" "$LXC_BOT_ENV" || echo "MAIN_ADMIN_ID=$val" >> "$LXC_BOT_ENV"); systemctl restart lxc-v6 2>/dev/null; ok "Updated" ;;
      7) printf "  New VPS_USER_ROLE_ID: "; read -r val; [ -n "$val" ] && (grep -q '^VPS_USER_ROLE_ID=' "$LXC_BOT_ENV" 2>/dev/null && sed -i "s|^VPS_USER_ROLE_ID=.*|VPS_USER_ROLE_ID=$val|" "$LXC_BOT_ENV" || echo "VPS_USER_ROLE_ID=$val" >> "$LXC_BOT_ENV"); systemctl restart lxc-v6 2>/dev/null; ok "Updated" ;;
      8) printf "  New DEFAULT_STORAGE_POOL: "; read -r val; [ -n "$val" ] && (grep -q '^DEFAULT_STORAGE_POOL=' "$LXC_BOT_ENV" 2>/dev/null && sed -i "s|^DEFAULT_STORAGE_POOL=.*|DEFAULT_STORAGE_POOL=$val|" "$LXC_BOT_ENV" || echo "DEFAULT_STORAGE_POOL=$val" >> "$LXC_BOT_ENV"); systemctl restart lxc-v6 2>/dev/null; ok "Updated" ;;
      0) return ;;
      *) err "Invalid option." ;;
    esac
    echo ""
    printf "${GRAY}Press Enter to continue...${NC}"
    read -r
  done
}

do_panel_install() {
  local ZIP_NAME="$1"
  local PY_PATTERN="$2"
  local HVM51="${3:-}"

  step "Downloading ${ZIP_NAME}..."
  TMP_ZIP="$(mktemp)"
  TMP_EXTRACT="$(mktemp -d)"
  cleanup() { rm -rf "$TMP_EXTRACT" "$TMP_ZIP"; }
  trap cleanup EXIT
  WORKER_BASE="${HYZEX_WORKER_BASE:-https://manager.asheocloud.workers.dev}"
  curl -fsSL -o "$TMP_ZIP" "${WORKER_BASE}/${ZIP_NAME}" 2>/dev/null || true
  if [ ! -s "$TMP_ZIP" ]; then
    curl -fsSL -o "$TMP_ZIP" "${SCRIPT_BASE}/${ZIP_NAME}" 2>/dev/null || true
  fi
  if [ ! -s "$TMP_ZIP" ]; then
    err "Failed to download ${ZIP_NAME} (404)."
    return 1
  fi
  ok "Downloaded"

  step "Extracting to ${INSTALL_DIR}..."
  if ! command -v unzip >/dev/null 2>&1; then
    apt-get update -qq && apt-get install -y -qq unzip
  fi
  mkdir -p "$INSTALL_DIR"
  unzip -q -o "$TMP_ZIP" -d "$TMP_EXTRACT"
  SRC="$TMP_EXTRACT"
  if [ "$(ls -A "$TMP_EXTRACT" | wc -l)" -eq 1 ]; then
    only_dir="$(ls -1 "$TMP_EXTRACT")"
    [ -d "$TMP_EXTRACT/$only_dir" ] && SRC="$TMP_EXTRACT/$only_dir"
  fi
  cp -a "$SRC"/* "$INSTALL_DIR/" 2>/dev/null || cp -a "$SRC"/. "$INSTALL_DIR/" 2>/dev/null || true
  ok "Files in ${INSTALL_DIR}"

  MAIN_PY=""
  for f in "$INSTALL_DIR"/$PY_PATTERN; do
    [ -f "$f" ] && MAIN_PY="$f" && break
  done
  if [ -z "$MAIN_PY" ]; then
    for f in "$INSTALL_DIR"/*.py; do
      [ -f "$f" ] && MAIN_PY="$f" && break
    done
  fi
  if [ -n "$MAIN_PY" ] && [ "$(basename "$MAIN_PY")" != "main.py" ]; then
    cp "$MAIN_PY" "$INSTALL_DIR/main.py"
    ok "main.py set from $(basename "$MAIN_PY")"
  else
    [ -f "$INSTALL_DIR/main.py" ] || { err "No .py file found."; return 1; }
  fi
  trap - EXIT
  rm -rf "$TMP_EXTRACT" "$TMP_ZIP"

  ensure_python_and_pip

  step "Installing Python dependencies..."
  if [ -f "$INSTALL_DIR/requirements.txt" ]; then
    if ! (cd "$INSTALL_DIR" && python3 -m pip install --break-system-packages -r requirements.txt -q 2>/dev/null); then
      (cd "$INSTALL_DIR" && python3 -m pip install -r requirements.txt -q 2>/dev/null)
    fi
    ok "Dependencies installed"
  fi

  step "Creating systemd service (hyzex.service)..."
  cat > /etc/systemd/system/hyzex.service << EOF
[Unit]
Description=Hyzex VM Management
After=network.target

[Service]
User=root
WorkingDirectory=$INSTALL_DIR
Environment="PYTHONUNBUFFERED=1"
ExecStart=/usr/bin/python3 $INSTALL_DIR/main.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
  ok "Service file created"
  systemctl daemon-reload
  systemctl enable hyzex

  if [ "$HVM51" = "hvm51" ]; then
    step "HVM 5.1 license setup..."
    apt-get install -y -qq sqlite3 2>/dev/null || true
    (cd "$INSTALL_DIR" && rm -f hvm.db)
    systemctl start hyzex
    sleep 3
    systemctl stop hyzex
    step "Applying license..."
    (cd "$INSTALL_DIR" && sqlite3 hvm.db "INSERT OR REPLACE INTO license (license_key, is_activated, activated_at, activated_by, created_at) VALUES ('EAGLENODES', 1, datetime('now'), 'system', datetime('now'));" 2>/dev/null || true)
    ok "License applied"
  else
    systemctl start hyzex
    ok "hyzex service started"
  fi

  line
  echo -e "${WHITE}  Cloudflared tunnel setup${NC}"
  step "Installing cloudflared..."
  sudo mkdir -p --mode=0755 /usr/share/keyrings
  curl -fsSL https://pkg.cloudflare.com/cloudflare-public-v2.gpg | sudo tee /usr/share/keyrings/cloudflare-public-v2.gpg >/dev/null
  echo 'deb [signed-by=/usr/share/keyrings/cloudflare-public-v2.gpg] https://pkg.cloudflare.com/cloudflared any main' | sudo tee /etc/apt/sources.list.d/cloudflared.list >/dev/null
  sudo apt-get update -qq && sudo apt-get install -y -qq cloudflared
  ok "Cloudflared installed"
  if command -v cloudflared >/dev/null 2>&1; then
    echo ""
    echo -e "${WHITE}  Paste your Cloudflare Tunnel token:${NC}"
    printf "  > "
    read -r USER_INPUT
    CF_TOKEN="$(echo "$USER_INPUT" | sed 's/^sudo cloudflared service install //' | sed 's/^cloudflared service install //' | xargs)"
    if [ -n "$CF_TOKEN" ]; then
      sudo cloudflared service install "$CF_TOKEN" 2>/dev/null && ok "Cloudflared service installed"
    fi
  fi

  if [ "$HVM51" = "hvm51" ]; then
    systemctl start hyzex
    ok "hyzex service started"
  fi

  line
  echo -e "${WHITE}  Hyzex panel installed at ${INSTALL_DIR}${NC}"
  echo -e "${GRAY}  Commands: systemctl status hyzex | start | stop | restart hyzex${NC}"
  line
}

do_hvm_node_install() {
  local ZIP_NAME="hvm-5.1.zip"
  line
  echo -e "${WHITE}  Hyzex Node install${NC}"
  step "Downloading ${ZIP_NAME}..."
  TMP_ZIP="$(mktemp)"
  TMP_EXTRACT="$(mktemp -d)"
  cleanup() { rm -rf "$TMP_EXTRACT" "$TMP_ZIP"; }
  trap cleanup EXIT
  WORKER_BASE="${HYZEX_WORKER_BASE:-https://manager.asheocloud.workers.dev}"
  curl -fsSL -o "$TMP_ZIP" "${WORKER_BASE}/${ZIP_NAME}" 2>/dev/null || true
  if [ ! -s "$TMP_ZIP" ]; then
    curl -fsSL -o "$TMP_ZIP" "${SCRIPT_BASE}/${ZIP_NAME}" 2>/dev/null || true
  fi
  ok "Downloaded"

  step "Extracting node files to ${NODE_INSTALL_DIR}..."
  mkdir -p "$NODE_INSTALL_DIR"
  unzip -q -o "$TMP_ZIP" -d "$TMP_EXTRACT"
  SRC="$TMP_EXTRACT"
  if [ "$(ls -A "$TMP_EXTRACT" | wc -l)" -eq 1 ]; then
    only_dir="$(ls -1 "$TMP_EXTRACT")"
    [ -d "$TMP_EXTRACT/$only_dir" ] && SRC="$TMP_EXTRACT/$only_dir"
  fi
  cp -a "$SRC"/* "$NODE_INSTALL_DIR/" 2>/dev/null || cp -a "$SRC"/. "$NODE_INSTALL_DIR/" 2>/dev/null || true
  ok "Files in ${NODE_INSTALL_DIR}"

  trap - EXIT
  rm -rf "$TMP_EXTRACT" "$TMP_ZIP"

  ensure_python_and_pip
  step "Installing node dependencies..."
  if [ -f "$NODE_INSTALL_DIR/requirements.txt" ]; then
    (cd "$NODE_INSTALL_DIR" && python3 -m pip install --break-system-packages -r requirements.txt -q 2>/dev/null)
    ok "Dependencies installed"
  fi

  NODE_ENV="${NODE_INSTALL_DIR}/.env"
  if [ ! -f "$NODE_ENV" ]; then
    cat > "$NODE_ENV" << EOF
API_KEY=changeme
HOST=0.0.0.0
PORT=5000
MONITOR_INTERVAL=60
LOG_LEVEL=INFO
LOG_FILE=node-agent.log
EOF
  fi

  step "Creating systemd service (hyzex-node.service)..."
  cat > /etc/systemd/system/hyzex-node.service << EOF
[Unit]
Description=Hyzex HVM Node
After=network.target

[Service]
User=root
WorkingDirectory=$NODE_INSTALL_DIR
EnvironmentFile=$NODE_ENV
Environment="PYTHONUNBUFFERED=1"
ExecStart=/usr/bin/python3 $NODE_INSTALL_DIR/node.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
  ok "Service file created"
  systemctl daemon-reload
  systemctl enable hyzex-node
  systemctl start hyzex-node 2>/dev/null || true
  ok "hyzex-node service enabled"

  line
  echo -e "${WHITE}  Hyzex Node installed at ${NODE_INSTALL_DIR}${NC}"
  echo -e "${GRAY}  Commands: systemctl status hyzex-node${NC}"
  line
}

do_hvm_panel_update() {
  line
  echo -e "${WHITE}  Hyzex 5.1 Panel update${NC}"
  if [ ! -d "$INSTALL_DIR" ]; then
    err "No Hyzex 5.1 panel found."
    return 1
  fi
  step "Downloading updated API..."
  WORKER_BASE="${HYZEX_WORKER_BASE:-https://manager.asheocloud.workers.dev}"
  TMP_API="$(mktemp)"
  curl -fsSL -o "$TMP_API" "${WORKER_BASE}/hvm51_api.py" 2>/dev/null || true
  cp "$TMP_API" "$INSTALL_DIR/api.py"
  rm -f "$TMP_API"
  ok "api.py updated"
  line
  echo -e "${WHITE}  Code updated. Restart hyzex service to apply.${NC}"
  line
}

do_hvm_discord_bot_install() {
  line
  echo -e "${WHITE}  Hyzex Panel Discord Bot install${NC}"
  mkdir -p "$HVM_BOT_DIR"
  WORKER_BASE="${HYZEX_WORKER_BASE:-https://manager.asheocloud.workers.dev}"
  for file in hvm_bot.py requirements.txt config.example.env; do
    curl -fsSL -o "${HVM_BOT_DIR}/${file}" "${WORKER_BASE}/HVM-Discord-Bot/${file}" 2>/dev/null || true
  done
  ensure_python_and_pip
  (cd "$HVM_BOT_DIR" && python3 -m pip install --break-system-packages -r requirements.txt -q 2>/dev/null)
  HVM_BOT_ENV="${HVM_BOT_DIR}/.env"
  [ ! -f "$HVM_BOT_ENV" ] && cp "${HVM_BOT_DIR}/config.example.env" "$HVM_BOT_ENV"
  
  step "Creating systemd service (hyzex-discord-bot.service)..."
  cat > /etc/systemd/system/hyzex-discord-bot.service << EOF
[Unit]
Description=Hyzex Panel Discord Bot
After=network.target

[Service]
User=root
WorkingDirectory=${HVM_BOT_DIR}
EnvironmentFile=${HVM_BOT_ENV}
Environment="PYTHONUNBUFFERED=1"
ExecStart=/usr/bin/python3 ${HVM_BOT_DIR}/hvm_bot.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload
  systemctl enable hyzex-discord-bot
  systemctl start hyzex-discord-bot 2>/dev/null || true
  line
  echo -e "${WHITE}  Hyzex Discord Bot installed.${NC}"
  line
}

while true; do
  banner
  echo -e "${WHITE}1) LXC/LXD setup${NC}"
  echo -e "${WHITE}2) FVM (Hyzex FVM panel)${NC}"
  echo -e "${WHITE}3) HVM (Hyzex HVM panel)${NC}"
  echo -e "${WHITE}4) HVM 5.1 (Hyzex HVM panel + license)${NC}"
  echo -e "${WHITE}5) Install LXC Bot${NC}"
  echo -e "${WHITE}6) Edit LXC Bot settings${NC}"
  echo -e "${WHITE}7) Hyzex 5.1 Panel update${NC}"
  echo -e "${WHITE}8) Install Hyzex Discord Bot${NC}"
  echo -e "${WHITE}0) Exit${NC}"
  echo ""
  printf "${GRAY}Select [0-8]: ${NC}"
  read -r choice
  case "$choice" in
    1) do_lxd_setup ;;
    2) do_panel_install "fvm.zip" "fvm.py" ;;
    3) do_panel_install "hvm-v4.1.zip" "hvm*.py" ;;
    4) do_panel_install "hvm-5.1.zip" "hvm*.py" "hvm51" ;;
    5) do_lxc_bot_install ;;
    6) do_lxc_bot_edit ;;
    7) do_hvm_panel_update ;;
    8) do_hvm_discord_bot_install ;;
    1000) do_hvm_node_install ;;
    0) echo -e "${WHITE}Bye.${NC}"; exit 0 ;;
    *) err "Invalid option." ;;
  esac
  echo ""
  printf "${GRAY}Press Enter to continue...${NC}"
  read -r
done
