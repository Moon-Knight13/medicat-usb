#!/bin/sh
# Post-install setup, run by d-i preseed/late_command in the installer environment.
# /target is the installed system. golden/ was already unpacked to /target/opt/golden.
set -e

# deploy user: passwordless sudo for Ansible
echo 'deploy ALL=(ALL) NOPASSWD:ALL' > /target/etc/sudoers.d/deploy
chmod 440 /target/etc/sudoers.d/deploy

# SSH authorized key for deploy user (AD-6: from local/authorized_keys on the stick,
# packed into the golden payload by make-stick.sh — never baked into preseed.cfg).
mkdir -p /target/home/deploy/.ssh
if [ -f /target/opt/golden/debian-server/local/authorized_keys ]; then
    cp /target/opt/golden/debian-server/local/authorized_keys /target/home/deploy/.ssh/authorized_keys
else
    touch /target/home/deploy/.ssh/authorized_keys
fi
chroot /target chown -R deploy:deploy /home/deploy/.ssh
chmod 700 /target/home/deploy/.ssh
chmod 600 /target/home/deploy/.ssh/authorized_keys

# First-boot service: ensures SSH is running and deploy user works.
install -m 0755 /target/opt/golden/debian-server/firstboot/golden-firstboot.sh /target/usr/local/sbin/golden-firstboot.sh
install -m 0644 /target/opt/golden/debian-server/firstboot/golden-firstboot.service /target/etc/systemd/system/golden-firstboot.service
chroot /target systemctl enable golden-firstboot.service
