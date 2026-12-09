#!/bin/bash
set -euo pipefail
IFS=$'\n\t'

# ==============================================================================
# RHCSA EX200 (RHEL 10 / kBsMuA-DA9E) - Node 1 Post-Reboot Auto-Grader
# Run as root AFTER rebooting node1. (Networking/Task 2 skipped per preference.)
# ==============================================================================

SCORE=0
MAX=200

pass() {
  local pts="$1"
  local msg="$2"
  SCORE=$((SCORE + pts))
  printf "[PASS +%2d] %s\n" "${pts}" "${msg}"
}

fail() {
  local pts="$1"
  local msg="$2"
  printf "[FAIL  0/%2d] %s\n" "${pts}" "${msg}"
}

echo "========================================================================"
echo " RHCSA EX200 (v10) AUTO-GRADER - NODE 1"
echo "========================================================================"

# Task 3: DNF Repositories (15 pts)
if dnf repolist enabled 2>/dev/null | grep -qiE "BaseOS|AppStream"; then
  pass 15 "Task 3: DNF BaseOS/AppStream repositories enabled and working"
else
  fail 15 "Task 3: DNF repositories missing or broken (run: dnf repolist)"
fi

# Task 4: SELinux + HTTPD on Port 82 + Firewall (20 pts)
if [[ "$(getenforce)" == "Enforcing" ]] \
  && systemctl is-active --quiet httpd \
  && systemctl is-enabled --quiet httpd \
  && curl -fsS http://localhost:82/file1 >/dev/null 2>&1 \
  && firewall-cmd --list-ports 2>/dev/null | grep -qw "82/tcp"; then
  pass 20 "Task 4: httpd active/enabled on port 82, SELinux Enforcing, firewall open"
else
  fail 20 "Task 4: httpd port 82 / SELinux / firewall check failed"
fi

# Task 5: Users & Groups (15 pts)
if getent group sysadmin >/dev/null \
  && id -nG natasha 2>/dev/null | grep -qw sysadmin \
  && id -nG harry 2>/dev/null | grep -qw sysadmin \
  && getent passwd sarah 2>/dev/null | grep -q "nologin" \
  && ! id -nG sarah 2>/dev/null | grep -qw sysadmin; then
  pass 15 "Task 5: sysadmin group + natasha, harry, sarah(nologin) configured"
else
  fail 15 "Task 5: User/group membership or sarah nologin shell incorrect"
fi

# Task 6: Collaborative Directory /common/admin (15 pts)
if [[ -d /common/admin ]] \
  && [[ "$(stat -c '%G' /common/admin)" == "sysadmin" ]] \
  && [[ "$(stat -c '%a' /common/admin)" == "2770" ]]; then
  pass 15 "Task 6: /common/admin group=sysadmin mode=2770 (SGID)"
else
  fail 15 "Task 6: /common/admin missing, wrong group, or mode != 2770"
fi

# Task 7: Cron Jobs (15 pts)
if crontab -u natasha -l 2>/dev/null | grep -qE '^23[[:space:]]+14[[:space:]]+\*[[:space:]]+\*[[:space:]]+\*[[:space:]]+.*echo[[:space:]]+hello' \
  && crontab -u harry -l 2>/dev/null | grep -qE '^\*/3[[:space:]]+\*[[:space:]]+\*[[:space:]]+\*[[:space:]]+\*[[:space:]]+.*logger.*EX200 in progress'; then
  pass 15 "Task 7: natasha (14:23 echo hello) & harry (*/3 logger) crontabs valid"
else
  fail 15 "Task 7: One or both crontabs missing or syntax mismatch"
fi

# Task 8: bzip2 Archive /home/backup.tar.bz2 (10 pts)
if [[ -f /home/backup.tar.bz2 ]] && file /home/backup.tar.bz2 | grep -qi "bzip2" && tar -tjf /home/backup.tar.bz2 >/dev/null 2>&1; then
  pass 10 "Task 8: /home/backup.tar.bz2 valid bzip2 tar archive"
else
  fail 10 "Task 8: /home/backup.tar.bz2 missing or not a valid bzip2 tar archive"
fi

# Task 9: Chrony NTP Client (10 pts)
if systemctl is-active --quiet chronyd \
  && systemctl is-enabled --quiet chronyd \
  && grep -qE '^(server|pool)[[:space:]]+classroom\.example\.com' /etc/chrony.conf; then
  pass 10 "Task 9: chronyd active/enabled with classroom.example.com"
else
  fail 10 "Task 9: chrony.conf missing classroom.example.com or chronyd inactive"
fi

# Task 10: Find & Copy simone Files (10 pts)
if [[ -d /root/found ]] \
  && [[ -f /root/found/simone_alpha.txt ]] \
  && [[ -f /root/found/simone_beta.txt ]] \
  && [[ -f /root/found/simone_gamma.txt ]]; then
  pass 10 "Task 10: All simone files copied to /root/found"
else
  fail 10 "Task 10: Missing simone files in /root/found"
fi

# Task 11: Grep strato -> /searchfile (10 pts)
if [[ -s /searchfile ]] && ! grep -qv "strato" /searchfile; then
  pass 10 "Task 11: /searchfile contains exact 'strato' matches"
else
  fail 10 "Task 11: /searchfile missing, empty, or contains non-matching lines"
fi

# Task 12: Autofs NFS Automount (15 pts)
if systemctl is-active --quiet autofs \
  && systemctl is-enabled --quiet autofs \
  && ls /ourhome/remoteuser2/README.txt >/dev/null 2>&1 \
  && mount | grep -q "/ourhome/remoteuser2"; then
  pass 15 "Task 12: autofs active and /ourhome/remoteuser2 automounts on access"
else
  fail 15 "Task 12: autofs not mounting /ourhome/remoteuser2"
fi

# Task 13: User barry UID 2112 (10 pts)
if [[ "$(id -u barry 2>/dev/null || echo 0)" == "2112" ]]; then
  pass 10 "Task 13: user barry exists with UID 2112"
else
  fail 10 "Task 13: user barry missing or UID != 2112"
fi

# Task 14: Script, Umask, Sudoers, PASS_MAX_DAYS, ex200 (25 pts)
T14_OK=1
[[ -x /usr/local/bin/newsearch ]] && /usr/local/bin/newsearch && [[ -f /root/myoutput ]] || T14_OK=0
grep -q "umask 0222" /home/alex/.bashrc 2>/dev/null || T14_OK=0
getent group elite >/dev/null && grep -rqE '%elite[[:space:]]+ALL=\(ALL\)[[:space:]]+NOPASSWD:[[:space:]]*ALL' /etc/sudoers /etc/sudoers.d/ 2>/dev/null || T14_OK=0
grep -qE '^PASS_MAX_DAYS[[:space:]]+20$' /etc/login.defs 2>/dev/null || T14_OK=0
[[ -x /usr/local/bin/ex200 ]] || T14_OK=0
if [[ "${T14_OK}" -eq 1 ]]; then
  pass 25 "Task 14: newsearch script, alex umask 0222, %elite NOPASSWD, PASS_MAX_DAYS 20, ex200 app"
else
  fail 25 "Task 14: One or more sub-tasks failed (newsearch / alex umask / elite sudo / PASS_MAX_DAYS / ex200)"
fi

# Task 15a: Systemd Timer Service (15 pts)
if systemctl is-active --quiet logger.timer \
  && systemctl is-enabled --quiet logger.timer \
  && [[ -f /etc/systemd/system/logger.service ]] \
  && [[ -f /etc/systemd/system/logger.timer ]]; then
  pass 15 "Task 15a: logger.service & logger.timer enabled and active"
else
  fail 15 "Task 15a: logger.timer not active/enabled or unit files missing"
fi

# Task 15b: File ACL on /var/tmp/fstab (15 pts)
if [[ -f /var/tmp/fstab ]] \
  && [[ "$(stat -c '%U:%G' /var/tmp/fstab)" == "root:root" ]] \
  && getfacl -p /var/tmp/fstab 2>/dev/null | grep -q "^user:natasha:rw-" \
  && getfacl -p /var/tmp/fstab 2>/dev/null | grep -q "^user:harry:---" \
  && getfacl -p /var/tmp/fstab 2>/dev/null | grep -q "^other::r--"; then
  pass 15 "Task 15b: /var/tmp/fstab ACLs (natasha:rw-, harry:---, other:r--)"
else
  fail 15 "Task 15b: /var/tmp/fstab ownership or ACLs incorrect"
fi

echo "------------------------------------------------------------------------"
printf "NODE 1 SCORE: %d / %d\n" "${SCORE}" "${MAX}"
echo "========================================================================"
