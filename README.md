# Claude Code — Proxmox LXC Helper

Deploys [Claude Code](https://claude.ai/code) inside an unprivileged Ubuntu 22.04 LXC on Proxmox VE, following the [tteck helper script](https://github.com/community-scripts/ProxmoxVE) pattern.

## One-liner Install

Run **on your Proxmox host** as root:

```bash
bash -c "$(wget -qLO - https://github.com/bobhogs/claudecode/raw/main/ct/claude-code.sh)"
```

The script will prompt for Default or Advanced settings, create the container, and install Claude Code automatically.

## Default Container Specs

| Setting  | Value         |
|----------|---------------|
| OS       | Ubuntu 22.04  |
| CPU      | 2 cores       |
| RAM      | 2048 MB       |
| Disk     | 8 GB          |
| Network  | DHCP (vmbr0)  |
| Type     | Unprivileged  |

## Post-Install

Enter the container and set your Anthropic API key:

```bash
pct enter <CTID>
echo 'ANTHROPIC_API_KEY=sk-ant-...' >> /etc/environment
source /etc/environment
claude
```

## Updating Claude Code

From the Proxmox host:

```bash
pct exec <CTID> -- update-claudecode
```

Or from inside the container:

```bash
update-claudecode
```

## Re-running the Install Script

The install script is idempotent — you can re-run it to repair or reinstall:

```bash
pct exec <CTID> -- bash -c \
  "$(wget -qLO - https://raw.githubusercontent.com/bobhogs/claudecode/main/install/claude-code-install.sh)"
```
