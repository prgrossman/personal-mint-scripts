#!/usr/bin/env bash
set -u
set -o pipefail

TS="$(date +%Y%m%d_%H%M%S)"
OUT="mint_diag_${TS}"
mkdir -p "$OUT"

log() {
  printf '\n\n===== %s =====\n' "$1" | tee -a "$OUT/_index.txt"
}

run() {
  local name="$1"
  shift
  log "$name"
  {
    echo "+ $*"
    "$@"
  } >"$OUT/${name}.txt" 2>&1 || true
}

run_shell() {
  local name="$1"
  shift
  log "$name"
  {
    echo "+ $*"
    bash -lc "$*"
  } >"$OUT/${name}.txt" 2>&1 || true
}

have() {
  command -v "$1" >/dev/null 2>&1
}

section_copy_file() {
  local name="$1"
  local path="$2"
  log "$name"
  {
    echo "+ cat $path"
    if [ -e "$path" ]; then
      cat "$path"
    else
      echo "MISSING: $path"
    fi
  } >"$OUT/${name}.txt" 2>&1 || true
}

# Keep sudo alive when possible
if have sudo; then
  sudo -v || true
  (
    while true; do
      sudo -n true 2>/dev/null || exit
      sleep 20
    done
  ) &
  SUDO_KEEPALIVE_PID=$!
else
  SUDO_KEEPALIVE_PID=""
fi

trap '{
  [ -n "${SUDO_KEEPALIVE_PID:-}" ] && kill "$SUDO_KEEPALIVE_PID" >/dev/null 2>&1 || true
}' EXIT

###############################################################################
# BASIC SYSTEM / OS / BOOT
###############################################################################
run uname uname -a
run date_timedate timedatectl
run hostname hostnamectl
run os_release cat /etc/os-release
run cmdline cat /proc/cmdline
run mounts mount
run df_h df -hT
run lsblk lsblk -e7 -o NAME,KNAME,TYPE,SIZE,FSTYPE,FSVER,FSAVAIL,FSUSE%,MOUNTPOINTS,MODEL,SERIAL,ROTA,DISC-ALN,DISC-GRAN,DISC-MAX,DISC-ZERO,RO,RM,HOTPLUG
run blkid blkid
run swapon swapon --show --bytes
run free free -h
run vmstat_boot vmstat -s
run top_snapshot top -b -n 1
run ps_mem bash -lc 'ps -eo pid,ppid,ni,pri,psr,pcpu,pmem,stat,etimes,comm,args --sort=-pcpu | head -n 200'
run ps_mem2 bash -lc 'ps -eo pid,ppid,ni,pri,psr,pcpu,pmem,rss,vsz,stat,etimes,comm,args --sort=-rss | head -n 200'
run pstree pstree -alp
run loginctl_sessions loginctl list-sessions
run loginctl_show_session bash -lc 'sid=$(loginctl | awk "NR==2{print \$1}"); [ -n "$sid" ] && loginctl show-session "$sid" || true'
run who who -a
run last_boot last -x | head -n 100
run uptime uptime
run w w

###############################################################################
# HARDWARE
###############################################################################
run lscpu lscpu
run cpuinfo cat /proc/cpuinfo
run meminfo cat /proc/meminfo
run dmidecode_system sudo dmidecode -t system
run dmidecode_baseboard sudo dmidecode -t baseboard
run dmidecode_bios sudo dmidecode -t bios
run dmidecode_memory sudo dmidecode -t memory
run lspci lspci -nnk
run lsusb lsusb -tv
run lshw_short sudo lshw -short
run lshw_full sudo lshw
run inxi_full inxi -Fxxxz
run inxi_graphics inxi -Gxxxz
run inxi_audio inxi -Axxxz
run inxi_battery inxi -Bxxxz
run inxi_machine inxi -Mxxxz
run inxi_network inxi -Nxxxz

###############################################################################
# GRAPHICS / DISPLAY / SESSION / COMPOSITOR
###############################################################################
run env env
run printenv_display bash -lc 'printf "XDG_SESSION_TYPE=%s\nDISPLAY=%s\nWAYLAND_DISPLAY=%s\nXDG_CURRENT_DESKTOP=%s\nDESKTOP_SESSION=%s\nGDMSESSION=%s\n" "${XDG_SESSION_TYPE:-}" "${DISPLAY:-}" "${WAYLAND_DISPLAY:-}" "${XDG_CURRENT_DESKTOP:-}" "${DESKTOP_SESSION:-}" "${GDMSESSION:-}"'
run xrandr_verbose bash -lc 'xrandr --verbose'
run xrandr_listmonitors bash -lc 'xrandr --listmonitors'
run xdpyinfo bash -lc 'xdpyinfo'
run glxinfo_b bash -lc 'glxinfo -B'
run vulkaninfo_summary bash -lc 'vulkaninfo --summary'
run xset_q bash -lc 'xset q'
run cinnamon_processes bash -lc 'ps -ef | egrep "cinnamon|muffin|Xorg|Xwayland|lightdm|slick-greeter" | grep -v grep'
run cinnamon_settings bash -lc 'gsettings list-recursively org.cinnamon 2>/dev/null'
run muffin_settings bash -lc 'gsettings list-recursively org.cinnamon.desktop.wm.preferences 2>/dev/null; gsettings list-recursively org.cinnamon.muffin 2>/dev/null'
run xorg_log bash -lc 'for f in /var/log/Xorg.0.log ~/.local/share/xorg/Xorg.0.log; do [ -f "$f" ] && { echo "### $f ###"; cat "$f"; }; done'
run lightdm_conf bash -lc 'find /etc/lightdm -maxdepth 3 -type f -print -exec sed -n "1,240p" {} \;'
run monitors_xml bash -lc 'for f in ~/.config/monitors.xml ~/.config/cinnamon-monitors.xml; do [ -f "$f" ] && { echo "### $f ###"; cat "$f"; }; done'
run journal_graphics_errors bash -lc 'journalctl -b | egrep -i "nvrm|nvidia|nouveau|drm|i915|amdgpu|modeset|muffin|cinnamon|xorg|xwayland|gpu|prime|edid|hdmi|displayport|dp-"'

###############################################################################
# NVIDIA / PRIME / DRM
###############################################################################
run nvidia_smi bash -lc 'nvidia-smi -q'
run nvidia_smi_dmon bash -lc 'timeout 10s nvidia-smi dmon -s pucvmet'
run modinfo_nvidia modinfo nvidia
run modinfo_i915 modinfo i915
run lsmod lsmod
run dkms_status dkms status
run prime_select bash -lc 'prime-select query'
run gpu_manager_log bash -lc 'for f in /var/log/gpu-manager.log /var/lib/ubuntu-drivers-common/last_gfx_boot; do [ -f "$f" ] && { echo "### $f ###"; cat "$f"; }; done'
run nvidia_packages bash -lc 'dpkg -l | egrep "nvidia|cuda|libnvidia|linux-modules-nvidia|xserver-xorg-video-nvidia|prime|bumblebee|nouveau"'
run ubuntu_drivers bash -lc 'ubuntu-drivers list 2>/dev/null; echo; ubuntu-drivers devices 2>/dev/null'
run alternatives_glx bash -lc 'update-alternatives --get-selections | egrep "glx|nvidia|x86_64-linux-gnu_gl_conf"'
run dri_nodes bash -lc 'ls -l /dev/dri || true; for f in /sys/class/drm/*/status; do echo "### $f"; cat "$f"; done'
run drm_connectors bash -lc 'for d in /sys/class/drm/card*-*; do [ -d "$d" ] || continue; echo "### $d"; for f in status enabled modes dpms edid; do [ -e "$d/$f" ] && { echo "-- $f --"; [ "$f" = edid ] && edid-decode "$d/$f" 2>/dev/null || cat "$d/$f"; }; done; done'
run render_offload_env bash -lc 'grep -R . /usr/share/X11/xorg.conf.d /etc/X11/xorg.conf /etc/X11/xorg.conf.d 2>/dev/null'
run xorg_modules bash -lc 'find /usr/lib/xorg/modules -maxdepth 3 -type f | sort'

###############################################################################
# CPU / FREQ / PSTATE / GOVERNORS / SCHEDULER
###############################################################################
run cpupower_freq_info sudo cpupower frequency-info
run cpupower_idle_info sudo cpupower idle-info
run cpufreq_sysfs bash -lc '
for cpu in /sys/devices/system/cpu/cpu[0-9]*; do
  [ -d "$cpu/cpufreq" ] || continue
  echo "### $cpu ###"
  for f in scaling_driver scaling_governor scaling_available_governors scaling_cur_freq scaling_min_freq scaling_max_freq cpuinfo_min_freq cpuinfo_max_freq energy_performance_preference energy_performance_available_preferences boost; do
    [ -f "$cpu/cpufreq/$f" ] && echo "$f=$(cat "$cpu/cpufreq/$f")"
  done
done'
run intel_pstate bash -lc 'for f in /sys/devices/system/cpu/intel_pstate/*; do [ -f "$f" ] && echo "$(basename "$f")=$(cat "$f")"; done'
run sched_features bash -lc 'cat /sys/kernel/debug/sched/features 2>/dev/null || true'
run sched_debug sudo bash -lc 'cat /proc/schedstat; echo; [ -r /sys/kernel/debug/sched/debug ] && cat /sys/kernel/debug/sched/debug'
run irqbalance_status bash -lc 'systemctl status irqbalance --no-pager -l || true; pgrep -a irqbalance || true'
run interrupts cat /proc/interrupts
run softirqs cat /proc/softirqs
run stat cat /proc/stat
run pressure bash -lc 'for f in /proc/pressure/*; do echo "### $f"; cat "$f"; done'
run cgroup_controllers bash -lc 'mount | grep cgroup; echo; cat /sys/fs/cgroup/cgroup.controllers 2>/dev/null || true'

###############################################################################
# THERMALS / POWER / BATTERY / ACPI / RAPL
###############################################################################
run sensors sensors
run thermal_zones bash -lc 'for z in /sys/class/thermal/thermal_zone*; do echo "### $z"; for f in type temp mode policy available_policies trip_point_0_temp trip_point_1_temp trip_point_2_temp; do [ -f "$z/$f" ] && echo "$f=$(cat "$z/$f")"; done; done'
run cooling_devices bash -lc 'for c in /sys/class/thermal/cooling_device*; do echo "### $c"; for f in type cur_state max_state; do [ -f "$c/$f" ] && echo "$f=$(cat "$c/$f")"; done; done'
run powercap_rapl bash -lc 'find /sys/class/powercap -maxdepth 4 -type f 2>/dev/null | while read -r f; do echo "### $f"; cat "$f"; done'
run acpi_all bash -lc 'acpi -V'
run upower_devices bash -lc 'upower -e'
run upower_dump bash -lc 'upower -d'
run tlp_status sudo tlp-stat -s -b -c -p -t -g 2>/dev/null
run power_profiles bash -lc 'powerprofilesctl list 2>/dev/null; echo; powerprofilesctl get 2>/dev/null'
run tuned_status bash -lc 'systemctl status tuned --no-pager -l 2>/dev/null || true; tuned-adm active 2>/dev/null || true'
run thermald_status bash -lc 'systemctl status thermald --no-pager -l 2>/dev/null || true'
run acpid_status bash -lc 'systemctl status acpid --no-pager -l 2>/dev/null || true'
run journal_acpi bash -lc 'journalctl -b | egrep -i "acpi|thermal|throttle|throttl|mce|ras|apei|firmware|bios|ec:|wmi|intel_rapl|rapl|powercap|pm_runtime"'

###############################################################################
# STORAGE / NVME / IO
###############################################################################
run nvme_list sudo nvme list
run nvme_smart sudo nvme smart-log /dev/nvme0 2>/dev/null
run nvme_id sudo nvme id-ctrl /dev/nvme0 2>/dev/null
run smartctl_all sudo smartctl -x /dev/nvme0n1 2>/dev/null
run fstab cat /etc/fstab
run journal_storage_errors bash -lc 'journalctl -b | egrep -i "nvme|pcie|aer|ata|ahci|blk_update_request|I/O error|ext4|btrfs|xfs|f2fs|ufs|sd[a-z]|mmcblk|timeout|reset controller"'
run iostat_live bash -lc 'timeout 15s iostat -xz 1'
run pidstat_io bash -lc 'timeout 15s pidstat -d 1'
run vmstat_live bash -lc 'timeout 15s vmstat -SM 1'
run slabtop bash -lc 'timeout 5s slabtop -o'

###############################################################################
# MEMORY / OOM / SWAP / HUGEPAGES
###############################################################################
run zoneinfo cat /proc/zoneinfo
run buddyinfo cat /proc/buddyinfo
run pagetypeinfo sudo cat /proc/pagetypeinfo
run mem_cgroup bash -lc 'grep -R . /sys/fs/cgroup 2>/dev/null | egrep "memory\.(current|max|high|min|low|swap\.current|swap\.max|events)" | head -n 500'
run journal_oom bash -lc 'journalctl -b | egrep -i "oom|out of memory|kswapd|direct reclaim|compaction|page allocation failure|memory pressure"'
run sysctl_vm sysctl -a 2>/dev/null | egrep "^(vm|kernel.numa_balancing|kernel.sched|fs.aio|max_map_count)"

###############################################################################
# NETWORK / DNS / WIFI / BT
###############################################################################
run ip_addr ip addr
run ip_route ip route
run ip_link ip -details link
run nmcli_general nmcli general
run nmcli_devices nmcli device show
run nmcli_connections nmcli connection show
run resolvectl resolvectl status
run ss_listen ss -tulpn
run ss_all ss -tpna
run rfkill rfkill list
run bluetooth_status bash -lc 'systemctl status bluetooth --no-pager -l || true; bluetoothctl show 2>/dev/null || true'
run journal_network bash -lc 'journalctl -b | egrep -i "networkmanager|wpa_supplicant|iwlwifi|r8169|e1000|realtek|ath|mt76|bluetooth|bluez|dns|dhcp"'

###############################################################################
# SERVICES / STARTUP / BOOT TIME
###############################################################################
run systemd_analyze systemd-analyze
run systemd_blame systemd-analyze blame
run systemd_critical systemd-analyze critical-chain
run systemctl_failed systemctl --failed
run services_all bash -lc 'systemctl list-unit-files --type=service --state=enabled,generated,linked,masked'
run timers_all systemctl list-timers --all
run journal_errors bootctl status
run dmesg_warn sudo dmesg -T
run journal_err_warning bash -lc 'journalctl -b -p warning..alert'
run apt_history bash -lc 'for f in /var/log/apt/history.log /var/log/dpkg.log; do [ -f "$f" ] && { echo "### $f ###"; tail -n 400 "$f"; }; done'

###############################################################################
# PACKAGES / KERNELS / REPOS
###############################################################################
run kernel_packages bash -lc 'dpkg -l | egrep "linux-image|linux-headers|linux-modules|linux-firmware"'
run mint_repos bash -lc 'grep -R ^deb /etc/apt/sources.list /etc/apt/sources.list.d 2>/dev/null'
run held_packages bash -lc 'apt-mark showhold'
run policy_packages bash -lc '
for p in cinnamon muffin lightdm xserver-xorg-core xserver-xorg-video-all xserver-xorg-video-nouveau nvidia-driver-535 nvidia-driver-550 nvidia-driver-555 nvidia-driver-560 nvidia-prime mint-meta-cinnamon; do
  apt-cache policy "$p" 2>/dev/null
  echo
done'
run journal_package_driver bash -lc 'journalctl -b | egrep -i "dkms|firmware|microcode|initramfs|nouveau|nvidia|secure boot|mok|module verification failed|taint"'

###############################################################################
# SECURITY / MICROCODE / MITIGATIONS
###############################################################################
run cpu_vuln bash -lc 'for f in /sys/devices/system/cpu/vulnerabilities/*; do echo "### $f"; cat "$f"; done'
run microcode bash -lc 'journalctl -b | egrep -i "microcode|spectre|meltdown|mitigation|retbleed|mds|tsx|ibrs|ibpb|stibp|eibrs"'

###############################################################################
# LIVE SHORT CAPTURES
###############################################################################
run mpstat_live bash -lc 'timeout 15s mpstat -P ALL 1'
run sar_cpu_live bash -lc 'timeout 15s sar -u 1'
run pidstat_cpu_live bash -lc 'timeout 15s pidstat -u -r -d -h 1'
run perf_top_like bash -lc 'timeout 10s perf top -b -n --sort comm,dso,symbol 2>/dev/null'
run perf_sched bash -lc 'timeout 10s perf sched record sleep 5 2>/dev/null; perf sched latency 2>/dev/null || true'
run powertop_html sudo bash -lc 'powertop --time=10 --html="$PWD/'"$OUT"'/powertop.html" >/dev/null 2>&1 || true'
run turbostat_live sudo bash -lc 'timeout 15s turbostat --Summary --quiet --show PkgWatt,CorWatt,GFXWatt,RAMWatt,Avg_MHz,Bzy_MHz,TSC_MHz,IPC,IRQ,POLL,C1%,C6%,CoreTmp,PkgTmp,CPU%c1,CPU%c6,GFX%rc6 1'

###############################################################################
# USER STARTUP / SHELL / AUTOSTART / CRON
###############################################################################
run autostart_user bash -lc 'find ~/.config/autostart -maxdepth 2 -type f -print -exec sed -n "1,240p" {} \; 2>/dev/null'
run autostart_system bash -lc 'find /etc/xdg/autostart -maxdepth 2 -type f -print -exec sed -n "1,240p" {} \; 2>/dev/null'
run cron_user bash -lc 'crontab -l 2>/dev/null || true'
run cron_system bash -lc 'find /etc/cron* -maxdepth 2 -type f -print -exec sed -n "1,240p" {} \; 2>/dev/null'
run bashrc cat ~/.bashrc
run profile cat ~/.profile
run bash_profile bash -lc '[ -f ~/.bash_profile ] && cat ~/.bash_profile || true'
run zshrc bash -lc '[ -f ~/.zshrc ] && cat ~/.zshrc || true'

###############################################################################
# SPECIFIC FILES WORTH HAVING
###############################################################################
section_copy_file proc_modules /proc/modules
section_copy_file proc_version /proc/version
section_copy_file proc_loadavg /proc/loadavg
section_copy_file proc_uptime /proc/uptime
section_copy_file proc_diskstats /proc/diskstats
section_copy_file proc_filesystems /proc/filesystems
section_copy_file proc_timer_list /proc/timer_list
section_copy_file sys_power_mem_sleep /sys/power/mem_sleep
section_copy_file sys_power_state /sys/power/state

###############################################################################
# BIG GREPS FOR KNOWN BAD CLUES
###############################################################################
run grep_known_bad bash -lc '
journalctl -b > "'"$OUT"'/journal_full_boot.txt" 2>/dev/null || true
dmesg -T > "'"$OUT"'/dmesg_full.txt" 2>/dev/null || true

echo "### HOGGED CPU ###"
egrep -i "hogged CPU|blocked for more than|soft lockup|hard LOCKUP|task hung|rcu_sched|rcu_preempt|watchdog|stalled|GPU has fallen off the bus|Xid|NVRM|AER:|pcieport|failed to idle|throttle|thermal" "'"$OUT"'/journal_full_boot.txt" "'"$OUT"'/dmesg_full.txt" 2>/dev/null || true

echo
echo "### PRIME / NVIDIA / DRM ###"
egrep -i "nvidia|nouveau|prime|drm|i915|modeset|edid|hdmi|displayport|dp-" "'"$OUT"'/journal_full_boot.txt" "'"$OUT"'/dmesg_full.txt" 2>/dev/null || true

echo
echo "### ACPI / PM ###"
egrep -i "acpi|pm_runtime|runtime pm|suspend|resume|wmi|firmware|bios|ec:" "'"$OUT"'/journal_full_boot.txt" "'"$OUT"'/dmesg_full.txt" 2>/dev/null || true

echo
echo "### STORAGE ###"
egrep -i "nvme|I/O error|reset controller|timeout|abort|aer|pcie" "'"$OUT"'/journal_full_boot.txt" "'"$OUT"'/dmesg_full.txt" 2>/dev/null || true

echo
echo "### OOM / RECLAIM ###"
egrep -i "oom|kswapd|direct reclaim|compaction|page allocation failure|memory pressure" "'"$OUT"'/journal_full_boot.txt" "'"$OUT"'/dmesg_full.txt" 2>/dev/null || true
'

###############################################################################
# PACKAGE PRESENCE REPORT
###############################################################################
run package_presence bash -lc '
for p in inxi glxinfo vulkaninfo edid-decode cpupower nvme smartctl iostat pidstat mpstat sar perf powertop turbostat sensors acpi upower tlp-stat powerprofilesctl tuned-adm nmcli resolvectl xrandr xdpyinfo loginctl; do
  printf "%-20s : " "$p"
  command -v "$p" || echo MISSING
done
'

###############################################################################
# TAR IT UP
###############################################################################
log archive
tar -czf "${OUT}.tar.gz" "$OUT" >/dev/null 2>&1 || true

echo
echo "DONE"
echo "Folder: $OUT"
echo "Archive: ${OUT}.tar.gz"
echo
echo "Send me:"
echo "1) mint_exhaustive_diag_console.txt"
echo "2) ${OUT}.tar.gz"