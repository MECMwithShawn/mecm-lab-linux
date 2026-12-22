#!/bin/bash
# Create the two lab networks and the three server VMs (DC1, GW1, CM1). Starts nothing.
# Stops without changing anything if a VM with one of these names already exists.
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

need python3 virsh swtpm
servers=(HYD-DC1 HYD-GW1 HYD-CM1)
for vm in "${servers[@]}"; do [ -s "$LAB/disks/$vm.qcow2" ] || die "no disk for $vm in $LAB/disks; run ./convert-kit.sh first"; done
[ -s "$LAB/lab-fixup.iso" ] || die "no lab CD in $LAB; run ./build-iso.sh first"
refuse_existing "${servers[@]}"

for xml in "$HERE"/lib/net-*.xml; do
  net=$(sed -n 's|.*<name>\(.*\)</name>.*|\1|p' "$xml")
  if $V net-info "$net" >/dev/null 2>&1; then echo "network $net already exists, leaving it as it is"; continue; fi
  $V net-define "$xml" >/dev/null; $V net-autostart "$net" >/dev/null; $V net-start "$net" >/dev/null
  echo "created network $net"
done
define_vms "${servers[@]}"
echo "Next: start HYD-DC1, then HYD-GW1, then HYD-CM1, and run D:\\lab-setup.ps1 on DC1"
