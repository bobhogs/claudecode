#!/usr/bin/env bash
# Claude Code LXC - Proxmox VE Helper Script
# Usage: bash -c "$(wget -qLO - https://github.com/bobhogs/claudecode/raw/main/ct/claude-code.sh)"

source /dev/stdin <<< "$(wget -qLO - https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/misc/build.func)" 2>/dev/null || true

APP="Claude Code"
var_disk="8"
var_cpu="2"
var_ram="2048"
var_os="ubuntu"
var_version="22.04"

# ─── Colors ───────────────────────────────────────────────────────────────────
YW=$(echo "\033[33m")
BL=$(echo "\033[36m")
RD=$(echo "\033[01;31m")
GN=$(echo "\033[1;92m")
CL=$(echo "\033[m")
BFR="\\r\\033[K"
HOLD=" "
CM="${GN}✓${CL}"
CROSS="${RD}✗${CL}"
SPINNER="/-\\|"

# ─── Helpers ──────────────────────────────────────────────────────────────────
msg_info() {
  local msg="$1"
  echo -ne " ${HOLD} ${YW}${msg}...${CL}"
}
msg_ok() {
  local msg="$1"
  echo -e "${BFR} ${CM} ${GN}${msg}${CL}"
}
msg_error() {
  local msg="$1"
  echo -e "${BFR} ${CROSS} ${RD}${msg}${CL}"
}

header_info() {
  clear
  echo -e "${BL}
   _____ _                 _        ___         _
  / ____| |               | |      / __|___  __| |___
 | |    | | __ _ _   _  __| | ___  \__ \/ _ \/ _  / -_)
 | |____| |/ _\` | | | |/ _\` |/ _ \  ___/\___/\__,_\___|
  \_____|_|\__,_|\__,_|\__,_|\___/ |____/

${CL}"
  echo -e "  ${GN}Proxmox LXC Installer${CL} — github.com/bobhogs/claudecode"
  echo ""
}

# ─── Sanity checks ────────────────────────────────────────────────────────────
if [[ "$(id -u)" -ne 0 ]]; then
  msg_error "Run as root on the Proxmox host"
  exit 1
fi

if ! command -v pct &>/dev/null; then
  msg_error "pct not found — this script must run on a Proxmox VE host"
  exit 1
fi

header_info

# ─── Select next available CT ID ─────────────────────────────────────────────
CTID=$(pvesh get /cluster/nextid 2>/dev/null || echo "200")

# ─── Settings dialog ──────────────────────────────────────────────────────────
CHOICE=$(whiptail --backtitle "Claude Code LXC" \
  --title "Settings" \
  --menu "Choose setup type:" 12 58 2 \
  "1" "Default  (${var_cpu} CPU | ${var_ram}MB RAM | ${var_disk}GB Disk)" \
  "2" "Advanced (custom CPU, RAM, disk, bridge, VLAN)" \
  3>&1 1>&2 2>&3) || { msg_error "Cancelled"; exit 0; }

# Defaults
CT_HOSTNAME="claude-code"
CT_CPU=$var_cpu
CT_RAM=$var_ram
CT_DISK=$var_disk
CT_BRIDGE="vmbr0"
CT_VLAN=""
CT_STORAGE=$(pvesm status -content rootdir 2>/dev/null | awk 'NR>1 {print $1; exit}')
CT_STORAGE=${CT_STORAGE:-"local-lvm"}

if [[ "$CHOICE" == "2" ]]; then
  CT_HOSTNAME=$(whiptail --backtitle "Claude Code LXC" --inputbox "Hostname:" 8 58 "$CT_HOSTNAME" 3>&1 1>&2 2>&3) || exit 0
  CT_CPU=$(whiptail --backtitle "Claude Code LXC" --inputbox "CPU cores:" 8 58 "$CT_CPU" 3>&1 1>&2 2>&3) || exit 0
  CT_RAM=$(whiptail --backtitle "Claude Code LXC" --inputbox "RAM (MB):" 8 58 "$CT_RAM" 3>&1 1>&2 2>&3) || exit 0
  CT_DISK=$(whiptail --backtitle "Claude Code LXC" --inputbox "Disk (GB):" 8 58 "$CT_DISK" 3>&1 1>&2 2>&3) || exit 0

  # Storage selection
  STORAGE_LIST=()
  while IFS= read -r line; do
    STORAGE_LIST+=("$line" "")
  done < <(pvesm status -content rootdir 2>/dev/null | awk 'NR>1 {print $1}')
  CT_STORAGE=$(whiptail --backtitle "Claude Code LXC" \
    --title "Storage" --menu "Select storage:" 12 58 4 \
    "${STORAGE_LIST[@]}" 3>&1 1>&2 2>&3) || exit 0

  CT_BRIDGE=$(whiptail --backtitle "Claude Code LXC" --inputbox "Network bridge:" 8 58 "$CT_BRIDGE" 3>&1 1>&2 2>&3) || exit 0
  CT_VLAN=$(whiptail --backtitle "Claude Code LXC" --inputbox "VLAN tag (blank = none):" 8 58 "" 3>&1 1>&2 2>&3) || exit 0
fi

# ─── Download Ubuntu template if needed ──────────────────────────────────────
TEMPLATE_STORAGE=$(pvesm status -content vztmpl 2>/dev/null | awk 'NR>1 {print $1; exit}')
TEMPLATE_STORAGE=${TEMPLATE_STORAGE:-"local"}
TEMPLATE="ubuntu-22.04-standard_22.04-1_amd64.tar.zst"
TEMPLATE_PATH="${TEMPLATE_STORAGE}:vztmpl/${TEMPLATE}"

if ! pveam list "$TEMPLATE_STORAGE" 2>/dev/null | grep -q "$TEMPLATE"; then
  msg_info "Downloading Ubuntu 22.04 template"
  pveam download "$TEMPLATE_STORAGE" "$TEMPLATE" &>/dev/null || {
    msg_error "Template download failed"
    exit 1
  }
  msg_ok "Downloaded Ubuntu 22.04 template"
fi

# ─── Build pct create args ───────────────────────────────────────────────────
NET_OPTS="name=eth0,bridge=${CT_BRIDGE},ip=dhcp,ip6=auto"
[[ -n "$CT_VLAN" ]] && NET_OPTS="${NET_OPTS},tag=${CT_VLAN}"

PCT_ARGS=(
  "$CTID" "$TEMPLATE_PATH"
  --arch amd64
  --cores "$CT_CPU"
  --hostname "$CT_HOSTNAME"
  --memory "$CT_RAM"
  --net0 "$NET_OPTS"
  --onboot 1
  --ostype ubuntu
  --rootfs "${CT_STORAGE}:${CT_DISK}"
  --unprivileged 1
  --features nesting=1
)

# ─── Create container ─────────────────────────────────────────────────────────
msg_info "Creating LXC container ${CTID}"
pct create "${PCT_ARGS[@]}" &>/dev/null || { msg_error "pct create failed"; exit 1; }
msg_ok "Created LXC container ${CTID}"

msg_info "Starting container"
pct start "$CTID" &>/dev/null
sleep 5
msg_ok "Container started"

# ─── Run install script inside container ─────────────────────────────────────
msg_info "Running Claude Code installer inside container"
pct exec "$CTID" -- bash -c \
  "$(wget -qLO - https://raw.githubusercontent.com/bobhogs/claudecode/main/install/claude-code-install.sh)" \
  2>&1 | while IFS= read -r line; do echo "    $line"; done

msg_ok "Claude Code installed"

# ─── Summary ──────────────────────────────────────────────────────────────────
IP=$(pct exec "$CTID" -- ip -4 addr show eth0 2>/dev/null \
  | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -1)
IP=${IP:-"(check with: pct exec ${CTID} -- ip a)"}

echo ""
echo -e "  ${GN}Done!${CL}"
echo -e "  Container ID : ${BL}${CTID}${CL}"
echo -e "  Hostname     : ${BL}${CT_HOSTNAME}${CL}"
echo -e "  IP Address   : ${BL}${IP}${CL}"
echo ""
echo -e "  ${YW}To access the container:${CL}"
echo -e "    pct enter ${CTID}"
echo ""
echo -e "  ${YW}To update Claude Code later:${CL}"
echo -e "    pct exec ${CTID} -- update-claudecode"
echo ""
echo -e "  ${YW}Set your API key inside the container:${CL}"
echo -e "    export ANTHROPIC_API_KEY=\"sk-ant-...\""
echo -e "    # Or add it to /etc/environment for persistence"
echo ""
