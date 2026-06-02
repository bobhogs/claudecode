#!/usr/bin/env bash
# Claude Code — LXC Install Script
# Runs inside the Ubuntu 22.04 container.
# Can also be re-run to update: bash -c "$(wget -qLO - https://raw.githubusercontent.com/bobhogs/claudecode/main/install/claude-code-install.sh)"

set -euo pipefail

# ─── Colors ───────────────────────────────────────────────────────────────────
YW='\033[33m'; GN='\033[1;92m'; RD='\033[01;31m'; CL='\033[m'
BFR="\\r\\033[K"; CM="${GN}✓${CL}"; CROSS="${RD}✗${CL}"; HOLD=" "

msg_info()  { echo -ne " ${HOLD} ${YW}${1}...${CL}"; }
msg_ok()    { echo -e  "${BFR} ${CM} ${GN}${1}${CL}"; }
msg_error() { echo -e  "${BFR} ${CROSS} ${RD}${1}${CL}"; exit 1; }

NODE_MAJOR=20

# ─── System update ────────────────────────────────────────────────────────────
msg_info "Updating package lists"
apt-get update -qq
msg_ok "Package lists updated"

msg_info "Installing prerequisites"
apt-get install -y -qq \
  curl wget ca-certificates gnupg \
  git unzip build-essential \
  >/dev/null
msg_ok "Prerequisites installed"

# ─── Node.js via NodeSource ───────────────────────────────────────────────────
msg_info "Setting up Node.js ${NODE_MAJOR} repository"
curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash - >/dev/null 2>&1
msg_ok "NodeSource repository configured"

msg_info "Installing Node.js ${NODE_MAJOR}"
apt-get install -y -qq nodejs >/dev/null
msg_ok "Node.js $(node --version) installed"

# ─── Claude Code ──────────────────────────────────────────────────────────────
msg_info "Installing Claude Code"
npm install -g @anthropic-ai/claude-code --quiet >/dev/null 2>&1
CLAUDE_VER=$(claude --version 2>/dev/null || echo "unknown")
msg_ok "Claude Code ${CLAUDE_VER} installed"

# ─── update-claudecode helper ─────────────────────────────────────────────────
msg_info "Installing update-claudecode command"
cat > /usr/local/bin/update-claudecode << 'UPDATESCRIPT'
#!/usr/bin/env bash
set -euo pipefail

YW='\033[33m'; GN='\033[1;92m'; RD='\033[01;31m'; CL='\033[m'
BFR="\\r\\033[K"; CM="${GN}✓${CL}"; CROSS="${RD}✗${CL}"; HOLD=" "

msg_info()  { echo -ne " ${HOLD} ${YW}${1}...${CL}"; }
msg_ok()    { echo -e  "${BFR} ${CM} ${GN}${1}${CL}"; }
msg_error() { echo -e  "${BFR} ${CROSS} ${RD}${1}${CL}"; exit 1; }

echo -e "${GN}Claude Code — Updater${CL}"
echo ""

OLD_VER=$(claude --version 2>/dev/null || echo "unknown")
msg_info "Updating Claude Code (currently ${OLD_VER})"
npm install -g @anthropic-ai/claude-code --quiet >/dev/null 2>&1
NEW_VER=$(claude --version 2>/dev/null || echo "unknown")
msg_ok "Claude Code updated to ${NEW_VER}"

if [[ "$OLD_VER" == "$NEW_VER" ]]; then
  echo -e "  Already on the latest version."
fi
echo ""
UPDATESCRIPT

chmod +x /usr/local/bin/update-claudecode
msg_ok "update-claudecode command installed"

# ─── Persist API key helper ───────────────────────────────────────────────────
if [[ ! -f /etc/environment ]] || ! grep -q "ANTHROPIC_API_KEY" /etc/environment 2>/dev/null; then
  # Add a placeholder comment — user fills this in
  grep -q "ANTHROPIC_API_KEY" /etc/environment 2>/dev/null || \
    echo '# ANTHROPIC_API_KEY=sk-ant-...' >> /etc/environment
fi

# ─── Summary ──────────────────────────────────────────────────────────────────
echo ""
echo -e "  ${GN}Claude Code installed successfully!${CL}"
echo -e "  Version: ${YW}$(claude --version 2>/dev/null)${CL}"
echo ""
echo -e "  ${YW}Next steps:${CL}"
echo -e "  1. Set your API key:"
echo -e "       echo 'ANTHROPIC_API_KEY=sk-ant-...' >> /etc/environment"
echo -e "       source /etc/environment"
echo -e "  2. Run Claude Code:   ${GN}claude${CL}"
echo -e "  3. Update later:      ${GN}update-claudecode${CL}"
echo ""
