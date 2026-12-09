#!/bin/bash
set -euo pipefail
IFS=$'\n\t'

# ==============================================================================
# RHCSA EX200 (RHEL 10 / kBsMuA-DA9E) - Node 2 Post-Reboot Auto-Grader
# Run as root AFTER rebooting node2.
# ==============================================================================

SCORE=0
MAX=100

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
echo " RHCSA EX200 (v10) AUTO-GRADER - NODE 2"
echo "========================================================================"

# Task 16: SELinux Enforcing after rd.break (10 pts)
if [[ "$(getenforce)" == "Enforcing" ]]; then
  pass 10 "Task 16: System booted cleanly with SELinux Enforcing"
else
  fail 10 "Task 16: SELinux is not Enforcing (did you forget touch /.autorelabel?)"
fi

# Task 17: DNF Repositories on Node 2 (10 pts)
if dnf repolist enabled 2>/dev/null | grep -qiE "BaseOS|AppStream"; then
  pass 10 "Task 17: DNF BaseOS/AppStream repositories enabled on node2"
else
  fail 10 "Task 17: DNF repositories missing or broken on node2"
fi

# Task 18: Recommended Tuned Profile (15 pts)
REC="$(tuned-adm recommend 2>/dev/null || true)"
ACT="$(tuned-adm active 2>/dev/null | awk -F': ' '{print $2}' || true)"
if [[ -n "${REC}" && "${ACT}" == "${REC}" ]]; then
  pass 15 "Task 18: Active tuned profile (${ACT}) matches recommended (${REC})"
else
  fail 15 "Task 18: Active tuned profile (${ACT}) != recommended (${REC})"
fi

# Task 19: User-Specific Flatpak Remote & App for bammbamm (15 pts)
if su - bammbamm -c "flatpak remotes --user --columns=name" 2>/dev/null | grep -qw "extra" \
  && [[ "$(su - bammbamm -c 'flatpak list --user --app --columns=application' 2>/dev/null | wc -l)" -ge 1 ]] \
  && ! flatpak remotes --system --columns=name 2>/dev/null | grep -qw "extra"; then
  pass 15 "Task 19: Flatpak remote 'extra' and user app installed ONLY for bammbamm"
else
  fail 15 "Task 19: Flatpak user remote 'extra' or user app missing (or leaked to system scope)"
fi

# Task 20: Persistent 250 MB Swap Space (15 pts)
SWAP_OK=0
while read -r dev _ size _; do
  if [[ "${dev}" == /dev/sdb* ]] && [[ "${size}" -ge 220000000 && "${size}" -le 290000000 ]]; then
    SWAP_OK=1
  fi
done < <(swapon --show=NAME,TYPE,SIZE,USED --bytes --noheadings 2>/dev/null || true)

if [[ "${SWAP_OK}" -eq 1 ]] && grep -qE 'swap[[:space:]]+swap' /etc/fstab; then
  pass 15 "Task 20: ~250 MB swap partition active on /dev/sdb* and persistent in /etc/fstab"
else
  fail 15 "Task 20: 250 MB swap partition missing, inactive, or not in /etc/fstab"
fi

# Task 21: VG myvol (8M PE) + LV mydatabase (50 PE) + VFAT on /database (20 pts)
VG_PE="$(vgs --noheadings --units m --nosuffix -o vg_extent_size myvol 2>/dev/null | tr -d ' ' | cut -d. -f1 || echo 0)"
LV_PE="$(lvs --noheadings -o seg_pe_ranges myvol/mydatabase 2>/dev/null || true)"
LV_SIZE="$(lvs --noheadings --units m --nosuffix -o lv_size myvol/mydatabase 2>/dev/null | tr -d ' ' | cut -d. -f1 || echo 0)"
if [[ "${VG_PE}" == "8" ]] \
  && [[ "${LV_SIZE}" -ge 395 && "${LV_SIZE}" -le 405 ]] \
  && findmnt -n -o FSTYPE /database 2>/dev/null | grep -qi "vfat" \
  && grep -q "/database" /etc/fstab; then
  pass 20 "Task 21: myvol (8M PE) + mydatabase (400M/50 PE) vfat mounted persistently on /database"
else
  fail 20 "Task 21: myvol/mydatabase (VG PE=${VG_PE}M, LV=${LV_SIZE}M) or /database vfat mount failed"
fi

# Task 22: Resize myvg/home to 152 MB (145-155 MB) (15 pts)
HOME_LV_MB="$(lvs --noheadings --units m --nosuffix -o lv_size myvg/home 2>/dev/null | tr -d ' ' | cut -d. -f1 || echo 0)"
HOME_FS_MB="$(df -BM --output=size /home 2>/dev/null | tail -n1 | tr -dc '0-9' || echo 0)"
if [[ "${HOME_LV_MB}" -ge 145 && "${HOME_LV_MB}" -le 155 ]] \
  && [[ "${HOME_FS_MB}" -ge 135 && "${HOME_FS_MB}" -le 160 ]]; then
  pass 15 "Task 22: myvg/home resized to ${HOME_LV_MB} MiB (FS=${HOME_FS_MB} MiB) mounted on /home"
else
  fail 15 "Task 22: myvg/home size out of range (LV=${HOME_LV_MB} MiB, FS=${HOME_FS_MB} MiB; target 145-155 MiB)"
fi

echo "------------------------------------------------------------------------"
printf "NODE 2 SCORE: %d / %d\n" "${SCORE}" "${MAX}"
echo "Combine Node 1 (max 200) + Node 2 (max 100) = 300 total. Passing >= 210."
echo "========================================================================"
