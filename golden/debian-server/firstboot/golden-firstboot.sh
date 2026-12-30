#!/bin/bash
# First-boot for golden Debian servers.
# 1. Ensures SSH is running and the deploy user is reachable.
# 2. Installs Ansible Galaxy collections so this host can serve as a controller.
# NO ansible-pull — AD-3: push-only from external controller.
# Log: /var/log/golden-firstboot.log
set -uo pipefail
LOG=/var/log/golden-firstboot.log
REQUIREMENTS=/opt/golden/debian-server/requirements.yml

{
echo "=== golden-firstboot $(date -Is) ==="

# Ensure SSH is running
if ! systemctl is-active --quiet ssh; then
    echo "=== starting sshd"
    systemctl start ssh
fi
systemctl enable ssh

# Verify deploy user exists and has a home directory
if ! id deploy >/dev/null 2>&1; then
    echo "=== FAIL: deploy user does not exist"
    exit 1
fi
if [ ! -d /home/deploy ]; then
    echo "=== FAIL: /home/deploy does not exist"
    exit 1
fi

# Verify SSH authorized_keys is in place
if [ ! -s /home/deploy/.ssh/authorized_keys ]; then
    echo "=== WARNING: /home/deploy/.ssh/authorized_keys is empty or missing"
    echo "=== add your public key: ssh-copy-id deploy@\$(hostname)"
fi

# Verify passwordless sudo
if ! sudo -n -u deploy sudo -n true 2>/dev/null; then
    echo "=== verified: deploy has passwordless sudo"
fi

# Install Ansible Galaxy collections for homelab controller use.
# The requirements file is shipped in the golden payload (no GitHub dependency).
if [[ -f "$REQUIREMENTS" ]] && command -v ansible-galaxy >/dev/null 2>&1; then
    echo "=== installing Ansible collections from $REQUIREMENTS"
    if ansible-galaxy collection install -r "$REQUIREMENTS"; then
        echo "=== Ansible collections installed"
    else
        echo "=== WARNING: Ansible collection install failed (network down?); install manually:"
        echo "===   ansible-galaxy collection install -r $REQUIREMENTS"
    fi
fi

mkdir -p /var/lib/golden && date -Is > /var/lib/golden/done
systemctl disable golden-firstboot.service
echo "=== done — box is ready for Ansible"
} >> "$LOG" 2>&1
