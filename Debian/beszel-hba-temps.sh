#!/bin/sh
# Build the sensor folder the Beszel agent reads (SYS_SENSORS=/run/beszel-sys):
# the real sensors, plus the CPU, NVMe drives and the LSI/Broadcom HBA under names
# that say what they are. Names are worked out here at run time:
#   cpu                             package reading only, not one line per core
#   nic                             network chip's PHY reading, if it has one
#   <owner>_nvme_a, <owner>_nvme_b  mirror pair, one Composite reading per drive
#   <vm>_tank                       HBA whose disks all belong to one VM, else hba
# <owner> is the Proxmox VM whose config lists the drive's serial, else this host.
set -eu
ROOT=/run/beszel-sys/class/hwmon
PVE=/etc/pve
VM_CONFIGS=$PVE/qemu-server
STORCLI=/opt/MegaRAID/storcli/storcli64
mkdir -p "$ROOT"

# vm_of <serial>: print the name of the VM that uses this disk, if any
vm_of() {
  [ -n "$1" ] || return 0
  conf=$(grep -lF -- "$1" "$VM_CONFIGS"/*.conf 2>/dev/null | head -n 1)
  # Stop at the first [section]: snapshots keep their own copy of name:
  [ -z "$conf" ] || sed -n '/^\[/q; s/^name: *//p' "$conf"
}

# has_name <sensor name> <hwmon path>
has_name() {
  grep -qx "$1" "$2/name" 2>/dev/null
}

# find_label <hwmon path> <pattern>: print the first label file that matches
find_label() {
  grep -l "$2" "$1"/temp*_label 2>/dev/null | head -n 1
}

# link_sensor <sensor name> <input file>: expose one live reading under a new name
link_sensor() {
  d="$ROOT/hwmon-$1"
  mkdir -p "$d"
  [ -s "$d/name" ] || echo "$1" > "$d/name"
  ln -sfn "$(readlink -f "$2")" "$d/temp1_input"
}

# Print "<sensor name> <hwmon path>" for each NVMe drive. Sorting by serial keeps
# each drive on the same letter between boots, unlike the nvmeN numbers.
nvme_list() {
  for h in /sys/class/hwmon/hwmon*; do
    has_name nvme "$h" || continue
    serial=$(tr -d ' ' < "$h/device/serial")
    owner=$(vm_of "$serial")
    printf '%s %s %s\n' "${owner:-$(hostname -s)}_nvme" "$serial" "$h"
  done | sort | awk '{
    n = ($1 == prev) ? n + 1 : 0
    prev = $1
    print $1 "_" substr("abcdefghijklmnopqrstuvwxyz", n + 1, 1), $3
  }'
}

# hba_name: name the HBA after the VM using its disks, if they all belong to one
# ("nolog" stops storcli writing storcli.log files)
hba_name() {
  "$STORCLI" /c0/eall/sall show all nolog 2>/dev/null |
    awk -F= '$1 ~ /^SN *$/ { gsub(/ /, "", $2); print $2 }' |
    while read -r serial; do vm_of "$serial"; done |
    sort -u | awk '{ n++; vm = $0 } END { if (n == 1) print vm "_tank" }'
}

# Mirror the other real sensors so Beszel keeps seeing them
for h in /sys/class/hwmon/hwmon*; do
  if has_name nvme "$h" || has_name coretemp "$h" || [ -n "$(find_label "$h" '^PHY Temperature$')" ]; then
    rm -f "$ROOT/${h##*/}"
  else
    ln -sfn "$(readlink -f "$h")" "$ROOT/${h##*/}"
  fi
done

for h in /sys/class/hwmon/hwmon*; do
  # The CPU package reading, which follows the hottest core
  if has_name coretemp "$h"; then
    label=$(find_label "$h" '^Package id')
    [ -z "$label" ] || link_sensor cpu "${label%_label}_input"
  fi
  # The network chip's PHY reading (its MAC reading shows the same value)
  label=$(find_label "$h" '^PHY Temperature$')
  [ -z "$label" ] || link_sensor nic "${label%_label}_input"
done

# Each NVMe drive's Composite reading (temp1). Early in boot the Proxmox config
# isn't mounted yet, so every drive would be named after this host: wait for a
# later run instead (.version only exists once it is mounted).
if [ -d "$PVE" ] && [ ! -e "$PVE/.version" ]; then
  echo "$PVE not mounted yet, skipping NVMe drives" >&2
else
  drives=$(nvme_list)
  echo "$drives" | while read -r name h; do
    [ -z "$name" ] || link_sensor "$name" "$h/temp1_input"
  done
  # Remove drives that are gone or now have another name (a VM was renamed,
  # say), so Beszel doesn't show them twice
  for d in "$ROOT"/hwmon-*_nvme_?; do
    [ -d "$d" ] || continue
    echo "$drives" | awk -v n="${d##*/hwmon-}" '$1 == n { found = 1 } END { exit !found }' ||
      rm -rf "$d"
  done
fi

# The old Adaptec controllers' folders
rm -rf "$ROOT"/hwmon-hba[0-9]

# The HBA's temperature (millidegrees C)
t=$("$STORCLI" /c0 show temperature nolog 2>/dev/null | awk '/ROC temperature/{print $NF+0; exit}') || t=""
d="$ROOT/hwmon-hba"
# No reading: drop the old value so Beszel doesn't keep showing it as current
if [ -z "$t" ] || [ "$t" -le 0 ]; then
  rm -f "$d/temp1_input"
  exit 0
fi
mkdir -p "$d"
# Listing the disks is slow, so name the HBA once, after the Proxmox config is mounted
if [ ! -e "$d/.named" ]; then
  name=$(hba_name)
  echo "${name:-hba}" > "$d/name"
  if [ ! -d "$PVE" ] || [ -e "$PVE/.version" ]; then touch "$d/.named"; fi
fi
echo $((t * 1000)) > "$d/temp1_input.tmp" && mv "$d/temp1_input.tmp" "$d/temp1_input"
