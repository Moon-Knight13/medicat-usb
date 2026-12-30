# golden/debian-server

Unattended Debian 13 (Trixie) server install. Ends up with SSH, a `deploy` user and
nothing else — ready for Ansible from the controller.

## At the stick

1. Boot the stick, choose the Debian 13 netinst ISO, choose the golden template when
   Ventoy asks.
2. **Hostname**: type the server's hostname when prompted. This is the only interactive
   step.
3. Walk away. The install partitions the disk, installs a minimal server, creates the
   `deploy` user and reboots.

After reboot the server has:

- Debian 13 minimal (no desktop, no GUI)
- `openssh-server` running
- `deploy` user with passwordless sudo and your SSH key
- `python3` and `sudo` (Ansible prereqs)
- `ansible` with homelab_infra collections pre-installed (so the host can also
  serve as a controller)

## Operator steps after reboot

1. **DHCP reservation**: add the server's MAC in UniFi (the homelab agent can help via
   UniFi MCP).
2. **Inventory**: add the server to `assets.yml` with its hostname, IP and role.
3. **Ansible**: `ansible-playbook site.yml --limit <hostname>` from the controller.

## Ansible collections

The golden image installs Ansible and the collections needed by homelab_infra at
first boot (from `requirements.yml` shipped in the golden payload). To update or
add collections, edit `golden/debian-server/requirements.yml` and re-flash the
stick. On an already-deployed server:

```bash
ansible-galaxy collection install -r /opt/golden/debian-server/requirements.yml
```

## SSH key (AD-6: late injection)

The deploy user's SSH authorized key is **not** in `preseed.cfg` or in git. It travels
on the stick in `golden/debian-server/local/authorized_keys` (git-ignored).

### Fresh deployment (no key exists yet)

Generate a dedicated homelab deploy key on the controller (your laptop). One key for
all homelab boxes, revocable independently from your personal SSH key.

```bash
ssh-keygen -t ed25519 -C "homelab-deploy" -f ~/.ssh/homelab_deploy
```

Then copy it onto the stick:

```bash
cp ~/.ssh/homelab_deploy.pub golden/debian-server/local/authorized_keys
./make-stick.sh golden /media/$USER/Medicat
```

Add the key path to your Ansible inventory so pushes use it:

```yaml
# inventory hosts.yml — all.vars
ansible_ssh_private_key_file: ~/.ssh/homelab_deploy
```

### Existing deployment (key already generated)

```bash
cp golden/debian-server/local/authorized_keys.example golden/debian-server/local/authorized_keys
# paste your homelab deploy public key, then:
./make-stick.sh golden /media/$USER/Medicat
```

If the file is missing at install time, the deploy user is created without a key. Add one
afterwards with `ssh-copy-id -i ~/.ssh/homelab_deploy deploy@<hostname>` from the controller.

## Design decisions

| Decision | Reason |
|---|---|
| No LUKS | Servers need unattended reboot (WoL, HA power management) |
| Ansible installed, no ansible-pull | Host can be a controller; AD-3 push-only still applies |
| Hostname prompted | Only interactive step; everything else unattended |
| Same preseed for all servers | Role differentiation via Ansible inventory |
| No desktop or GUI | Minimal attack surface; managed via SSH |

## Updating a stick

```bash
./make-stick.sh golden /media/$USER/Medicat    # seconds, no wipe
```

## Testing without hardware

The preseed can be tested in a VM with the Debian netinst ISO and a preseed file
injected via kernel command line (`preseed/file=/path/to/preseed.cfg`).
