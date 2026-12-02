#!/usr/bin/env bash
# Hardens a fresh Ubuntu Server: admin user, key-only SSH, firewall, automatic security updates.
set -euo pipefail

ADMIN_USER="${1:-}"
PUBKEY_FILE="${2:-}"
SSH_PORT="${SSH_PORT:-22}"

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*"; }
die() { log "ERROR: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run as root (sudo $0 ...)"
[[ -n "$ADMIN_USER" && -n "$PUBKEY_FILE" ]] || die "usage: $0 <admin-user> <public-key-file>"
[[ -f "$PUBKEY_FILE" ]] || die "public key not found: $PUBKEY_FILE"

log "Updating packages"
apt-get update -q
DEBIAN_FRONTEND=noninteractive apt-get upgrade -yq
DEBIAN_FRONTEND=noninteractive apt-get install -yq ufw fail2ban unattended-upgrades

log "Creating admin user $ADMIN_USER"
if ! id "$ADMIN_USER" &>/dev/null; then
  adduser --disabled-password --gecos "" "$ADMIN_USER"
fi
usermod -aG sudo "$ADMIN_USER"
install -d -m 700 -o "$ADMIN_USER" -g "$ADMIN_USER" "/home/$ADMIN_USER/.ssh"
install -m 600 -o "$ADMIN_USER" -g "$ADMIN_USER" "$PUBKEY_FILE" "/home/$ADMIN_USER/.ssh/authorized_keys"

log "Hardening SSH"
cat > /etc/ssh/sshd_config.d/10-hardening.conf <<CONF
Port $SSH_PORT
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
MaxAuthTries 3
AllowUsers $ADMIN_USER
CONF
sshd -t || die "sshd configuration is invalid"
systemctl reload ssh

log "Configuring firewall"
ufw default deny incoming
ufw default allow outgoing
ufw allow "$SSH_PORT/tcp" comment 'SSH'
ufw --force enable

log "Enabling fail2ban and automatic security updates"
install -m 644 "$(dirname "$0")/../config/jail.local" /etc/fail2ban/jail.local
systemctl enable --now fail2ban
dpkg-reconfigure -f noninteractive unattended-upgrades

log "Installing maintenance scripts and cron jobs"
install -m 755 "$(dirname "$0")/backup.sh" /usr/local/bin/backup.sh
install -m 755 "$(dirname "$0")/healthcheck.sh" /usr/local/bin/healthcheck.sh
install -m 644 "$(dirname "$0")/../config/maintenance.cron" /etc/cron.d/maintenance

log "Done. Test login in a NEW terminal before closing this one: ssh -p $SSH_PORT $ADMIN_USER@<server-ip>"
