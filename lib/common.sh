# Shared by the lab scripts (sourced, not run).
set -euo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[1]}")" && pwd)
export LAB=${LAB:-$HOME/mecm-lab}
V='virsh -c qemu:///system'

die() { echo "ERROR: $*" >&2; exit 1; }

need() {
  local c missing=()
  for c in "$@"; do command -v "$c" >/dev/null || [ -x "/usr/sbin/$c" ] || missing+=("$c"); done
  [ ${#missing[@]} = 0 ] || die "missing: ${missing[*]} (see Install in README.md)"
}

# The disks need sparse files and plain Linux permissions.
check_lab_drive() {  # GB needed
  mkdir -p "$LAB/disks"
  local fs free
  fs=$(stat -f -c %T "$LAB/disks")
  case $fs in fuseblk|ntfs*|msdos|exfat) die "$LAB is on a $fs drive. Use a Linux one, such as ext4: LAB=/other/folder $0 ...";; esac
  free=$(( $(stat -f -c '%a*%S' "$LAB/disks") / 1000000000 ))
  [ "$free" -ge "$1" ] || [ -n "${SKIP_SPACE_CHECK:-}" ] ||
    die "$LAB has $free GB free, and this step can need $1 GB. Free some space, or set SKIP_SPACE_CHECK=1 to try anyway."
}

# raw -> qcow2 under a temporary name, so an interrupted run never leaves a disk that looks finished
to_qcow2() {  # in.raw out.qcow2
  qemu-img convert -O qcow2 "$1" "$2.part"
  qemu-img check -q "$2.part"
  mv "$2.part" "$2"
  rm -f "$1"
}

# Never replace a VM that already exists: it may be someone's working lab.
refuse_existing() {
  local vm
  $V list --name >/dev/null || die "can't reach libvirt. Log out and back in after joining the libvirt group."
  for vm in "$@"; do
    ! $V dominfo "$vm" >/dev/null 2>&1 || die "a VM named $vm already exists. Nothing was changed."
  done
}

define_vms() {
  local vm
  python3 -I "$HERE/lib/make-vms.py" "$@" >/dev/null
  for vm in "$@"; do $V define "$LAB/xml/$vm.xml" >/dev/null; echo "created $vm"; done
}
