#!/usr/bin/env bash
# golden-pack.sh — print a golden install recipe with the golden folder packed inside it.
#
#   tools/golden-pack.sh ubuntu    > .../golden/ubuntu/autoinstall.yaml
#   tools/golden-pack.sh debian-server > .../golden/debian-server/preseed.cfg
#
# The installer cannot read the folder from the stick (Ventoy holds the partition while the
# ISO is booted), so the recipe carries it: the "# @GOLDEN_PAYLOAD@" line in the template is
# replaced with a late-command that unpacks the folder to /opt/golden on the new system.
# make-stick.sh and vm-test.sh call this; the template in git stays readable.
#
# Supported formats:
#   autoinstall.yaml  — Ubuntu cloud-init autoinstall (YAML late-commands with heredoc)
#   preseed.cfg       — Debian preseed (d-i late_command that unpacks + runs late_command.sh)
set -euo pipefail
KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
name=${1:?usage: golden-pack.sh <name>}

# Determine template: autoinstall.yaml (Ubuntu) or preseed.cfg (Debian)
if [[ -f "$KIT/golden/$name/autoinstall.yaml" ]]; then
    tmpl="$KIT/golden/$name/autoinstall.yaml"
    format=autoinstall
elif [[ -f "$KIT/golden/$name/preseed.cfg" ]]; then
    tmpl="$KIT/golden/$name/preseed.cfg"
    format=preseed
else
    echo "ERROR: golden/$name has no autoinstall.yaml or preseed.cfg" >&2; exit 1
fi
grep -q '^ *# @GOLDEN_PAYLOAD@$' "$tmpl" || { echo "ERROR: $tmpl has no # @GOLDEN_PAYLOAD@ line" >&2; exit 1; }

if [[ "$format" == autoinstall ]]; then
    # Pack entire golden/ (supports golden-update cross-profile)
    payload=$(tar -czf - -C "$KIT/golden" --exclude='autoinstall.yaml' --exclude='__pycache__' --sort=name --owner=0 --group=0 --mtime='2000-01-01' . | base64 -w 100)
else
    # Pack only this profile (servers don't use golden-update); single-line for preseed
    payload=$(tar -czf - -C "$KIT/golden" --exclude='preseed.cfg' --exclude='__pycache__' --sort=name --owner=0 --group=0 --mtime='2000-01-01' "$name" | base64 -w 0)
fi

while IFS= read -r line; do
    if [[ "$line" =~ ^(\ *)#\ @GOLDEN_PAYLOAD@$ ]]; then
        if [[ "$format" == autoinstall ]]; then
            pad=${BASH_REMATCH[1]}
            printf '%s- mkdir -p /target/opt/golden\n' "$pad"
            printf '%s- |\n' "$pad"
            printf "%s  base64 -d <<'GOLDEN_EOF' | tar -xz -C /target/opt/golden\n" "$pad"
            while IFS= read -r b; do printf '%s  %s\n' "$pad" "$b"; done <<< "$payload"
            printf '%s  GOLDEN_EOF\n' "$pad"
        else
            # Preseed: single d-i late_command that unpacks the golden payload
            printf 'd-i preseed/late_command string \\\n'
            printf '    mkdir -p /target/opt/golden && \\\n'
            printf "    printf '%%s' '%s' | base64 -d | tar -xz -C /target/opt/golden" "$payload"
            if [[ -f "$KIT/golden/$name/late_command.sh" ]]; then
                printf ' && \\\n'
                printf '    sh /target/opt/golden/%s/late_command.sh\n' "$name"
            else
                printf '\n'
            fi
        fi
    else
        printf '%s\n' "$line"
    fi
done < "$tmpl"
