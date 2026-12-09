#!/bin/bash
set -euo pipefail
IFS=$'\n\t'

# ==============================================================================
# RHCSA EX200 (RHEL 10 / kBsMuA-DA9E) - Node 2 Pre-Exam Environment Builder
# Run once as root on a fresh AlmaLinux 10 / RHEL 10 minimal VM with a 4GB
# second disk (/dev/sdb), then take a VMware snapshot named "clean-exam-start".
# ==============================================================================

if [[ "$(id -u)" -ne 0 ]]; then
  echo "ERROR: Run as root." >&2
  exit 1
fi

echo "[1/6] Installing baseline exam dependencies..."
dnf install -y \
  tuned \
  flatpak \
  lvm2 \
  e2fsprogs \
  dosfstools \
  parted \
  vim-enhanced \
  bash-completion \
  openssh-server

systemctl enable --now sshd

echo "[2/6] Setting root password (atenorth) and creating user bammbamm..."
echo "atenorth" | passwd --stdin root >/dev/null
id bammbamm &>/dev/null || useradd bammbamm
echo "atenorth" | passwd --stdin bammbamm >/dev/null

echo "[3/6] Preparing Task 18 (tuned set to non-recommended profile)..."
systemctl enable --now tuned
tuned-adm profile powersave

echo "[4/6] Preparing Task 22 (pre-existing myvg/home 100MiB ext4 LV on /dev/sdb1)..."
if [[ ! -b /dev/sdb ]]; then
  echo "ERROR: Second disk /dev/sdb not found. Verify node2-storage.vmdk is attached." >&2
  exit 1
fi

if ! vgs myvg &>/dev/null; then
  parted -s /dev/sdb mklabel msdos
  parted -s /dev/sdb mkpart primary 1MiB 513MiB
  parted -s /dev/sdb set 1 lvm on
  partprobe /dev/sdb
  sleep 2

  pvcreate /dev/sdb1
  vgcreate -s 4M myvg /dev/sdb1
  lvcreate -L 100M -n home myvg
  mkfs.ext4 -F /dev/myvg/home

  mkdir -p /mnt/tmp_home
  mount /dev/myvg/home /mnt/tmp_home
  cp -a /home/. /mnt/tmp_home/
  umount /mnt/tmp_home
  rmdir /mnt/tmp_home

  echo "/dev/myvg/home /home ext4 defaults 0 0" >> /etc/fstab
  mount -a
  restorecon -Rv /home >/dev/null 2>&1 || true
fi

echo "[5/6] Ensuring Flatpak has no pre-configured remotes..."
flatpak remote-delete --system --force flathub 2>/dev/null || true

echo "[6/6] Backing up default repos and clearing /etc/yum.repos.d for Task 17..."
mkdir -p /root/orig-repos
cp -a /etc/yum.repos.d/*.repo /root/orig-repos/ 2>/dev/null || true
rm -f /etc/yum.repos.d/*.repo
dnf clean all >/dev/null 2>&1 || true

cat << 'EOF'

========================================================================
 NODE 2 EXAM LAB READY!
 Take a VMware Snapshot NOW (name: clean-exam-start).

 Storage layout on /dev/sdb (4 GiB total):
   - /dev/sdb1 (512 MiB) -> myvg/home (100 MiB ext4, mounted on /home)
                            Task 22: resize to 152 MiB (38 extents)
   - Free space (~3.5 GiB) -> Task 20 (250 MB Swap) & Task 21 (myvol/mydatabase)

 Lab Repo URLs for Task 17 (or scp from node1):
   BaseOS:    https://repo.almalinux.org/almalinux/10/BaseOS/x86_64/os/
   AppStream: https://repo.almalinux.org/almalinux/10/AppStream/x86_64/os/

 Flatpak Remote for Task 19 (user bammbamm via ssh bammbamm@localhost):
   https://flathub.org/repo/flathub.flatpakrepo
========================================================================
EOF
