#!/bin/bash
# Convert the kit's Hyper-V servers (DC1, GW1, CM1) to KVM disks.
#   ./convert-kit.sh KIT        KIT = the folder where you unpacked the kit
# Writes $LAB/disks/HYD-*.qcow2 (LAB defaults to ~/mecm-lab). The kit itself is only read.
# Safe to run again: finished disks are skipped.
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

[ $# = 1 ] || die "usage: $0 KIT   (the folder where you unpacked the kit)"
kit=$1
[ -d "$kit/extracted" ] && kit=$kit/extracted
[ -d "$kit" ] || die "no folder $kit"
need python3 qemu-img

chains=$(python3 -I "$HERE/lib/kitdisks.py" "$kit")

# Worst case: every finished disk, plus one uncompacted copy of the biggest
total=0 biggest=0 todo=0
while IFS=$'\t' read -r -a c; do
  [ -s "$LAB/disks/${c[0]}.qcow2" ] && continue
  size=$(stat -c %s "${c[@]:1}" | awk '{s += $1} END {printf "%d", s / 1e9 + 1}')
  total=$((total + size)) todo=$((todo + 1))
  [ "$size" -le "$biggest" ] || biggest=$size
done <<< "$chains"
[ "$todo" = 0 ] || check_lab_drive $((total + biggest))

while IFS=$'\t' read -r -a c; do
  name=${c[0]} out=$LAB/disks/${c[0]}.qcow2
  if [ -s "$out" ]; then echo "$name: already converted"; continue; fi
  echo "== $name ($(date +%T)): merging $((${#c[@]} - 1)) disks"
  python3 -I "$HERE/lib/vhdxflat.py" "$LAB/disks/$name.raw" "${c[@]:1}"
  echo "   writing $name.qcow2"
  to_qcow2 "$LAB/disks/$name.raw" "$out"
  echo "   done: $(du -h "$out" | cut -f1)"
done <<< "$chains"
echo "All servers converted ($(date +%T)). Next: ./build-iso.sh, then ./define-lab.sh"
