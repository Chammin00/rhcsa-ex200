#!/bin/bash
set -euo pipefail
IFS=$'\n\t'

# ==============================================================================
# RHCSA EX200 (RHEL 10 / kBsMuA-DA9E) - Node 1 Pre-Exam Environment Builder
# Run once as root on a fresh AlmaLinux 10 / RHEL 10 minimal VM, then take a
# VMware snapshot named "clean-exam-start".
# ==============================================================================

if [[ "$(id -u)" -ne 0 ]]; then
  echo "ERROR: Run as root." >&2
  exit 1
fi

echo "[1/7] Installing baseline exam dependencies..."
dnf install -y \
  httpd \
  policycoreutils-python-utils \
  firewalld \
  chrony \
  cronie \
  words \
  bzip2 \
  tar \
  acl \
  nfs-utils \
  vim-enhanced \
  bash-completion

echo "[2/7] Setting root password to atenorth and configuring /etc/hosts..."
echo "atenorth" | passwd --stdin root >/dev/null
grep -q "workstation.lab.example.com" /etc/hosts || \
  echo "127.0.0.1 workstation.lab.example.com classroom.example.com" >> /etc/hosts

echo "[3/7] Preparing Task 4 (broken httpd on port 82 with SELinux enforcing)..."
systemctl enable --now firewalld
mkdir -p /var/www/html
echo "RHCSA EX200 Port 82 Verification OK" > /var/www/html/file1
restorecon -Rv /var/www/html >/dev/null
sed -i 's/^Listen 80/Listen 82/' /etc/httpd/conf/httpd.conf
systemctl disable --now httpd 2>/dev/null || true

echo "[4/7] Preparing Task 10 (user simone + scattered files) & Task 14 (alex, aslan)..."
id simone &>/dev/null || useradd simone
echo "atenorth" | passwd --stdin simone >/dev/null
mkdir -p /opt/simone_data /usr/local/share/simone_notes
echo "simone report 1" > /var/tmp/simone_alpha.txt
echo "simone report 2" > /opt/simone_data/simone_beta.txt
echo "simone report 3" > /usr/local/share/simone_notes/simone_gamma.txt
chown simone:simone /var/tmp/simone_alpha.txt /opt/simone_data/simone_beta.txt /usr/local/share/simone_notes/simone_gamma.txt

id alex &>/dev/null || useradd alex
echo "atenorth" | passwd --stdin alex >/dev/null
id aslan &>/dev/null || useradd aslan
echo "atenorth" | passwd --stdin aslan >/dev/null

echo "[5/7] Preparing Task 12 (local NFS export for autofs remoteuser2)..."
id remoteuser2 &>/dev/null || useradd -M -d /ourhome/remoteuser2 remoteuser2
echo "atenorth" | passwd --stdin remoteuser2 >/dev/null
mkdir -p /ourhome/remoteuser2
chown remoteuser2:remoteuser2 /ourhome/remoteuser2
echo "Welcome remoteuser2 via autofs" > /ourhome/remoteuser2/README.txt
chown remoteuser2:remoteuser2 /ourhome/remoteuser2/README.txt
grep -q "^/ourhome/remoteuser2" /etc/exports || \
  echo "/ourhome/remoteuser2 127.0.0.1(rw,sync,no_root_squash)" >> /etc/exports
systemctl enable --now nfs-server
exportfs -ra
firewall-cmd --permanent --add-service=nfs --add-service=mountd --add-service=rpc-bind >/dev/null
firewall-cmd --reload >/dev/null

echo "[6/7] Preparing Task 15 (log source /var/tmp/ex200)..."
echo "EX200-LOG-ENTRY: $(date -Is) system check" > /var/tmp/ex200

echo "[7/7] Backing up default repos and clearing /etc/yum.repos.d for Task 3..."
mkdir -p /root/orig-repos
cp -a /etc/yum.repos.d/*.repo /root/orig-repos/ 2>/dev/null || true
rm -f /etc/yum.repos.d/*.repo
dnf clean all >/dev/null 2>&1 || true

cat << 'EOF'

========================================================================
 NODE 1 EXAM LAB READY!
 Take a VMware Snapshot NOW (name: clean-exam-start).

 Lab Repo URLs for Task 3 (AlmaLinux 10):
   BaseOS:    https://repo.almalinux.org/almalinux/10/BaseOS/x86_64/os/
   AppStream: https://repo.almalinux.org/almalinux/10/AppStream/x86_64/os/

 NFS Server for Task 12 (Autofs):
   workstation.lab.example.com:/ourhome/remoteuser2
========================================================================
EOF
