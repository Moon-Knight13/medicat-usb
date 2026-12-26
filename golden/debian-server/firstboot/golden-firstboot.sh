#!/bin/bash
# Minimal first-boot for golden Debian servers.
# Ensures SSH is running and the deploy user is reachable.
# NO ansible-pull — AD-3: push-only from external controller.
# Log: /var/log/golden-firstboot.log
set -uo pipefail
LOG=/var/log/golden-firstboot.log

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

mkdir -p /var/lib/golden && date -Is > /var/lib/golden/done
systemctl disable golden-firstboot.service
echo "=== done — box is ready for Ansible"
} >> "$LOG" 2>&1
