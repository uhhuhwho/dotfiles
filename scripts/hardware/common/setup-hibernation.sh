#!/usr/bin/env bash
# Configure 34 GiB Btrfs swapfile + GRUB kernel parameters for hibernation on 32 GB RAM.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Please run with sudo: sudo $0" >&2
    exit 1
fi

SWAPFILE="/swap/swapfile"
SWAP_SIZE="${1:-34g}"
ROOT_UUID="00dff81c-059d-487b-a439-9683cb182a3c"
GRUB_FILE="/etc/default/grub"

echo "==> Checking current swap and free space..."
swapon --show || true
df -h /

echo "==> Disabling and replacing ${SWAPFILE} with ${SWAP_SIZE} Btrfs swapfile..."
if swapon --show=NAME --noheadings | grep -qx "${SWAPFILE}"; then
    swapoff "${SWAPFILE}"
fi
rm -f "${SWAPFILE}"
btrfs filesystem mkswapfile --size "${SWAP_SIZE}" "${SWAPFILE}"
swapon "${SWAPFILE}"

OFFSET="$(btrfs inspect-internal map-swapfile -r "${SWAPFILE}")"
if [[ -z "${OFFSET}" || ! "${OFFSET}" =~ ^[0-9]+$ ]]; then
    echo "Error: failed to read resume_offset from ${SWAPFILE}" >&2
    exit 1
fi
echo "==> Computed resume_offset=${OFFSET}"

BACKUP="${GRUB_FILE}.bak.$(date +%s)"
cp -a "${GRUB_FILE}" "${BACKUP}"
echo "==> Backed up ${GRUB_FILE} to ${BACKUP}"

python3 - "${GRUB_FILE}" "${ROOT_UUID}" "${OFFSET}" <<'PY'
import re
import sys

grub_file, uuid, offset = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(grub_file, "r", encoding="utf-8").read()

def update_cmdline(match):
    val = match.group(1)
    # Strip any previous resume / resume_offset params
    tokens = [t for t in val.split() if not t.startswith(("resume=", "resume_offset="))]
    tokens.extend([f"resume=UUID={uuid}", f"resume_offset={offset}"])
    return f'GRUB_CMDLINE_LINUX_DEFAULT="{" ".join(tokens)}"'

new_text, count = re.subn(
    r'^GRUB_CMDLINE_LINUX_DEFAULT="([^"]*)"$',
    update_cmdline,
    text,
    flags=re.MULTILINE,
)
if count != 1:
    sys.exit(f"Error: expected 1 GRUB_CMDLINE_LINUX_DEFAULT line, found {count}")

with open(grub_file, "w", encoding="utf-8") as f:
    f.write(new_text)
PY

echo "==> Updated ${GRUB_FILE}:"
grep '^GRUB_CMDLINE_LINUX_DEFAULT=' "${GRUB_FILE}"

echo "==> Regenerating /boot/grub/grub.cfg..."
grub-mkconfig -o /boot/grub/grub.cfg

echo "==> Setting vm.swappiness=10 for 32 GB RAM..."
printf 'vm.swappiness=10\n' > /etc/sysctl.d/99-swappiness.conf
sysctl -w vm.swappiness=10

echo ""
echo "==> Done! Active swap:"
swapon --show
echo ""
echo "Next steps:"
echo "  1. Reboot once so the kernel loads resume=UUID=${ROOT_UUID} resume_offset=${OFFSET}"
echo "  2. Verify with: cat /proc/cmdline"
echo "  3. Test hibernation with: systemctl hibernate"
