#!/bin/bash
# Build the Windows 11 clients, which the kit's setup.exe would create on Hyper-V.
#   ./build-clients.sh KIT [COUNT]     KIT = folder with setup.exe and the unpacked kit; COUNT = 1-4, default 2
# CLIENT1 and CLIENT2 join the domain and install the MECM client. CLIENT3 and CLIENT4 stay in a
# workgroup, as in Microsoft's lab. Starts nothing; have DC1, GW1 and CM1 running before you start a client.
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

kit=${1:-} count=${2:-2}
[ -n "$kit" ] && [[ $count =~ ^[1-4]$ ]] || die "usage: $0 KIT [1-4]"
files=$kit; [ -d "$kit/extracted" ] && files=$kit/extracted
[ -f "$kit/setup.exe" ] || die "no setup.exe in $kit"
[ -f "$files/WindowsParent.vhdx" ] || die "no WindowsParent.vhdx in $files"
[ -s "$LAB/lab-fixup.iso" ] || die "no lab CD in $LAB; run ./build-iso.sh first"
need python3 qemu-img virsh swtpm ntfscp ntfscat ntfsls cmp

# Only add clients that don't exist yet, so you can run this again with a higher count
clients=()
for i in $(seq "$count"); do
  vm=HYD-CLIENT$i
  if [ -e "$LAB/disks/$vm.qcow2" ] && $V dominfo "$vm" >/dev/null 2>&1; then echo "$vm already exists, skipping it"; else clients+=("$vm"); fi
done
[ ${#clients[@]} -gt 0 ] || exit 0
refuse_existing "${clients[@]}"
for vm in "${clients[@]}"; do [ ! -e "$LAB/disks/$vm.qcow2" ] || die "$LAB/disks/$vm.qcow2 exists without a VM. Move it away first."; done

base=$LAB/disks/WindowsParent-base.qcow2
if [ ! -s "$base" ]; then
  check_lab_drive 45
  work=$(mktemp -d "$LAB/client-build.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  sysprep=/Windows/System32/Sysprep

  echo "== reading the client setup files from setup.exe"
  python3 -I "$HERE/lib/client_files.py" "$kit/setup.exe" "$work"
  echo "== preparing the Windows 11 disk ($(date +%T))"
  python3 -I "$HERE/lib/vhdxflat.py" "$work/disk.raw" "$files/WindowsParent.vhdx"
  python3 -I "$HERE/lib/partition.py" out "$work/disk.raw" "$work/windows.ntfs"
  for f in unattend.xml Configure-Client.ps1; do
    ntfscp -f -q "$work/windows.ntfs" "$work/$f" "$sysprep/$f"
    ntfscat -f "$work/windows.ntfs" "$sysprep/$f" 2>/dev/null | cmp - "$work/$f" || die "$f didn't copy correctly"
  done
  python3 -I "$HERE/lib/partition.py" in "$work/disk.raw" "$work/windows.ntfs"
  rm "$work/windows.ntfs"
  to_qcow2 "$work/disk.raw" "$base"
  chmod a-w "$base"   # every client depends on it staying the same
  echo "   done ($(date +%T))"
fi

for vm in "${clients[@]}"; do
  qemu-img create -q -f qcow2 -F qcow2 -b WindowsParent-base.qcow2 "$LAB/disks/$vm.qcow2"
done
define_vms "${clients[@]}"
echo "Next: with all three servers running, start ${clients[*]} and leave them alone."
echo "Each one restarts a few times and shuts itself down when it's finished (about 30 to 50 minutes)."
