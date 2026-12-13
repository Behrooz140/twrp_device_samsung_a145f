#!/system/bin/sh
#
# Collect boot/display/touch/USB/TEE diagnostics inside TWRP and store them
# where they survive a reboot. Started as a oneshot service from
# init.recovery.s5e3830.rc, so TWRP itself is unaffected.
#
# Output locations (whichever is writable):
#   /sdcard/twrp-diag/     internal storage, only if /data could be mounted
#   <microSD>/twrp-diag/   external card (mmcblk1)
#   /cache/twrp-diag/      cache partition (survives reboot, needs PC or root)
#   /metadata/twrp-diag/   unencrypted metadata partition
#   /tmp/twrp-diag/        volatile copy for the current session
#
# The interesting file is diag.txt; recovery.log is TWRP's own log.

LOG=/tmp/twrp-diag
mkdir -p "$LOG" 2>/dev/null

# Regulator and watchdog state are only visible through debugfs. Mount it only
# for the diagnostic run; unmounting is not needed in recovery.
mkdir -p /sys/kernel/debug 2>/dev/null
grep -q ' /sys/kernel/debug ' /proc/mounts 2>/dev/null || \
    mount -t debugfs none /sys/kernel/debug 2>/dev/null

# Give the kernel time to finish probing (modules are loaded in first stage,
# but i2c/touch probes can be deferred) and TWRP/decrypt time to write their
# logs. 45s also covers the tzdaemon -> tzts -> keymint handshake.
sleep 45

dmesg > "$LOG/dmesg.txt" 2>/dev/null

{
  echo "== date =="
  date
  echo
  echo "== uptime =="
  cat /proc/uptime
  echo
  echo "== /proc/cmdline =="
  cat /proc/cmdline
  echo
  echo "== /proc/version =="
  cat /proc/version
  echo
  echo "== loaded modules (display / touch / usb / watchdog) =="
  grep -E 'exynos|s3c2410|sec_tsp|sec_debug|hardlockup|focaltech|novatek|ilitek|dpu|decon|mcd-panel|phy-exynos|usb_notify|cmupmucal|acpm|usb_notify_layer' /proc/modules 2>/dev/null
  echo
  echo "== module count =="
  grep -c '^' /proc/modules 2>/dev/null
  echo
  echo "== watchdog module parameters =="
  for f in /sys/module/s3c2410_wdt/parameters/*; do
    [ -r "$f" ] || continue
    echo "-- $f: $(cat "$f" 2>/dev/null)"
  done
  echo "-- watchdog dmesg"
  dmesg 2>/dev/null | grep -iE 'watchdog|s3c2410_wdt|wdt' | tail -40
  echo
  echo "== /vendor/firmware =="
  ls -l /vendor/firmware 2>/dev/null
  echo
  echo "== /proc/bus/input/devices =="
  cat /proc/bus/input/devices
  echo
  echo "== /dev/input =="
  ls -l /dev/input
  echo
  echo "== input device names =="
  for e in /sys/class/input/event*; do
    [ -e "$e" ] || continue
    echo "$e = $(cat "$e/device/name" 2>/dev/null)"
  done
  echo
  echo "== abs capabilities per event node =="
  for e in /sys/class/input/event*; do
    [ -e "$e" ] || continue
    echo "-- $e"
    cat "$e/device/capabilities/abs" 2>/dev/null
  done
  echo
  echo "== i2c buses / devices =="
  ls /sys/bus/i2c/devices 2>/dev/null
  echo
  echo "== display (fb0) =="
  for f in name modes blank bits_per_pixel virtual_size stride; do
    echo "-- $f: $(cat /sys/class/graphics/fb0/$f 2>/dev/null)"
  done
  ls -l /sys/class/graphics 2>/dev/null
  echo
  echo "== backlight =="
  for f in /sys/class/backlight/*; do
    [ -e "$f" ] || continue
    echo "-- ${f##*/}: brightness=$(cat "$f/brightness" 2>/dev/null) max=$(cat "$f/max_brightness" 2>/dev/null) actual=$(cat "$f/actual_brightness" 2>/dev/null)"
  done
  echo
  echo "== thermal zones =="
  for z in /sys/class/thermal/thermal_zone*; do
    [ -e "$z/temp" ] || continue
    echo "$z type=$(cat "$z/type" 2>/dev/null) temp=$(cat "$z/temp" 2>/dev/null)"
  done
  echo
  echo "== vibrator (read-only) =="
  for f in enable duration activate state brightness max_brightness; do
    echo "-- timed_output/$f: $(cat /sys/class/timed_output/vibrator/$f 2>/dev/null)"
  done
  for f in trigger state brightness max_brightness; do
    echo "-- leds/$f: $(cat /sys/class/leds/vibrator/$f 2>/dev/null)"
  done
  ls -l /sys/class/timed_output /sys/class/leds 2>/dev/null | head -40
  echo
  echo "== power supplies =="
  for p in /sys/class/power_supply/*; do
    [ -e "$p" ] || continue
    echo "-- ${p##*/}: online=$(cat "$p/online" 2>/dev/null) status=$(cat "$p/status" 2>/dev/null) capacity=$(cat "$p/capacity" 2>/dev/null) temp=$(cat "$p/temp" 2>/dev/null)"
  done
  echo
  echo "== CPU =="
  for c in /sys/devices/system/cpu/cpu[0-9]*; do
    [ -e "$c" ] || continue
    echo "-- ${c##*/}: online=$(cat "$c/online" 2>/dev/null) cur=$(cat "$c/cpufreq/scaling_cur_freq" 2>/dev/null) gov=$(cat "$c/cpufreq/scaling_governor" 2>/dev/null)"
  done
  echo
  echo "== memory =="
  cat /proc/meminfo 2>/dev/null | head -12
  echo
  echo "== block devices (mmcblk*) =="
  ls -l /dev/block/mmcblk* 2>/dev/null
  echo
  echo "== /dev/block/by-name =="
  ls -l /dev/block/by-name 2>/dev/null
  echo
  echo "== /proc/partitions =="
  cat /proc/partitions 2>/dev/null
  echo
  echo "== misc (first 128 bytes) =="
  dd if=/dev/block/by-name/misc bs=1 count=128 2>/dev/null | od -An -tx1
  echo
  echo "== raw boot image headers (first 64 bytes) =="
  for d in boot recovery init_boot vendor_boot dtbo; do
    echo "-- $d"
    dd if=/dev/block/by-name/$d bs=1 count=64 2>/dev/null | od -An -tx1
  done
  echo
  echo "== super / logical partitions =="
  ls -l /dev/block/mapper 2>/dev/null
  for d in /dev/block/mapper/*; do
    [ -e "$d" ] || continue
    echo "-- ${d##*/}: $(blockdev --getsize64 "$d" 2>/dev/null) bytes"
  done
  command -v dmsetup >/dev/null 2>&1 && dmsetup ls --tree -o name,dev 2>/dev/null
  for d in /sys/block/dm-*; do
    [ -e "$d" ] || continue
    echo "-- ${d##*/} name=$(cat "$d/dm/name" 2>/dev/null) size=$(cat "$d/size" 2>/dev/null) ro=$(cat "$d/ro" 2>/dev/null)"
  done
  command -v lpdump >/dev/null 2>&1 && lpdump 2>/dev/null | head -120
  echo
  echo "== mounts =="
  cat /proc/mounts
  echo
  echo "== recovery fstab =="
  cat /etc/recovery.fstab 2>/dev/null
  echo
  echo "== twrp.flags =="
  cat /system/etc/twrp.flags 2>/dev/null
  echo
  echo "== USB role / OTG =="
  echo "-- usb_restrict: $(cat /sys/module/usb_notify_layer/parameters/usb_restrict 2>/dev/null)"
  for f in /sys/class/udc/*/device/cmode /sys/class/typec/*/data_role \
           /sys/class/typec/*/power_role /sys/class/typec/*/port_type \
           /sys/class/extcon/*/state /sys/class/extcon/*/device/vbus_switch \
           /sys/class/host_notify/*/booster; do
    [ -r "$f" ] || continue
    echo "-- $f: $(cat "$f" 2>/dev/null | tr '\n' ' ')"
  done
  echo "-- usb properties"
  getprop 2>/dev/null | grep -iE 'sys.usb|usb.config|usb.controller|usb.configfs|adb'
  echo "-- configfs gadget"
  ls -l /config/usb_gadget 2>/dev/null
  echo "-- USB / SCSI devices"
  ls /sys/bus/usb/devices 2>/dev/null | tr '\n' ' '; echo
  ls /sys/class/scsi_device 2>/dev/null | tr '\n' ' '; echo
  echo "-- /dev/block/sd*"
  ls -l /dev/block/sd* 2>/dev/null
  echo "-- dmesg USB"
  dmesg 2>/dev/null | grep -iE 'dwc3|usb_notify|usb_restrict|extcon|Type-C plug|cmode|host_id|usb_port_detach|usb-storage|uas|scsi|sd [0-9]|new (high|full|super)-speed USB device' | tail -100
  echo
  echo "== regulator summary (touch / panel rails) =="
  if [ -r /sys/kernel/debug/regulator/regulator_summary ]; then
    grep -iE 'vdd|vcc|vci|vddi|lcd|tsp|bias|3v3|1v8|vbus|vibr|motor|disp' \
      /sys/kernel/debug/regulator/regulator_summary 2>/dev/null | head -120
  else
    echo "debugfs regulator_summary not available"
  fi
  echo
  echo "== TWRP settings (haptics / brightness / language) =="
  for f in /cache/recovery/.twrps /sdcard/TWRP/.twrps /external_sd/TWRP/.twrps /cache/TWRP/.twrps /tmp/.twrps; do
    [ -f "$f" ] || continue
    echo "-- $f (printable strings, .twrps is binary)"
    tr -c '[:print:]' '\n' < "$f" 2>/dev/null | grep -v '^$' | head -80
    echo
  done
  grep -aE "InfoManager (loading from|saving)|Unable to save settings" /tmp/recovery.log 2>/dev/null | tail -10
  grep -aE 'tw_(button|keyboard|action)_vibrate|tw_disable_haptics|tw_no_cpu_temp|CPU temperature|brightness|thermal' /tmp/recovery.log 2>/dev/null | tail -30
  echo
  echo "== touch / display dmesg =="
  dmesg 2>/dev/null | grep -iE 'focaltech|ft8720|novatek|nt36523|nt36672|ilitek|il9881|hbtp|touch|tsp|input:|firmware|panel|decon|dpu|fb0' | tail -300
  echo
  echo "== dmesg tail =="
  dmesg 2>/dev/null | tail -500
} > "$LOG/diag.txt" 2>&1

cp /tmp/recovery.log "$LOG/recovery.log" 2>/dev/null
# Evidence from the previous session: the kernel log at the moment of the
# failed/successful boot.
cp /proc/last_kmsg "$LOG/last_kmsg.txt" 2>/dev/null
for f in /sys/fs/pstore/*; do
  [ -f "$f" ] && cp -f "$f" "$LOG/" 2>/dev/null
done

# The decryption attempt has its own logs; they are tiny and answer most of the
# "why did /data not mount" questions on their own.
for f in /tmp/decrypt.log /tmp/fstab_crypto.log; do
  [ -f "$f" ] && cp -f "$f" "$LOG/" 2>/dev/null
done
for f in /tmp/tee*.log /data/vendor/tee/log/*; do
  [ -f "$f" ] && cp -f "$f" "$LOG/" 2>/dev/null
done

logcat -d > /tmp/logcat.txt 2>/dev/null
[ -s /tmp/logcat.txt ] && cp -f /tmp/logcat.txt "$LOG/" 2>/dev/null

{
  echo
  echo "== TEE / decryption =="
  echo "-- /dev tz/tee/iw/mdf nodes"
  ls -l /dev 2>/dev/null | grep -iE 'tz|tee|iw|mdf|misc'
  echo
  echo "-- /proc/misc"
  cat /proc/misc 2>/dev/null
  echo
  echo "-- tee related properties"
  getprop 2>/dev/null | grep -iE 'tzdaemon|tzts|secureos|keymint|gatekeeper|TEEGRIS|wsm|mdf'
  echo
  echo "-- init service states"
  getprop 2>/dev/null | grep -E '^\[init\.svc\.'
  echo
  echo "-- tee processes"
  ps -A 2>/dev/null | grep -iE 'tz|tee_|keymint|gatekeeper|servicemanager|vold'
  echo
  echo "-- /vendor/bin TEE binaries"
  ls -l /vendor/bin/tzdaemon /vendor/bin/tzts_daemon \
        /vendor/bin/hw/android.hardware.security.keymint-service \
        /vendor/bin/hw/android.hardware.gatekeeper* 2>/dev/null
  echo
  echo "-- /dev/socket/iwt"
  ls -l /dev/socket/iwt /dev/socket/iwt/* 2>/dev/null
  echo
  echo "-- /mnt/vendor/efs and /efs"
  ls -l /mnt/vendor/efs /efs 2>/dev/null
  echo
  echo "-- /data dirs"
  ls -ld /data /data/vendor /data/vendor/tee /data/vendor/tee/* 2>/dev/null
  echo
  echo "-- metadata key"
  ls -l /metadata/vold/metadata_encryption/key 2>/dev/null
  echo
  echo "-- decrypt log tail"
  tail -100 /tmp/decrypt.log 2>/dev/null
} >> "$LOG/diag.txt" 2>&1

# Read-only peek at the small partitions (skip anything the recovery already
# mounted) to see what is readable on this device.
peek_ext4() {
  dev=$1
  mp=$2
  if grep -q "/by-name/$dev" /proc/mounts 2>/dev/null; then
    echo "-- $dev is already mounted: $(grep "/by-name/$dev" /proc/mounts | head -1)" >> "$LOG/diag.txt"
    return
  fi
  m=/mnt/ro_$dev
  mkdir -p "$m" 2>/dev/null
  if mount -t ext4 -o ro,noload "/dev/block/by-name/$dev" "$m" 2>/dev/null; then
    {
      echo
      echo "== $mp (read-only) =="
      ls -l "$m"
      df -h "$m" 2>/dev/null
    } >> "$LOG/diag.txt" 2>&1
    umount "$m" 2>/dev/null
  fi
}
for spec in "sec_efs:/efs" "cpefs:/cpefs" "optics:/optics" "prism:/prism" \
            "carrier:/carrier" "hidden:/preload" "keydata:/keydata"; do
  peek_ext4 "${spec%%:*}" "${spec##*:}"
done
if ! grep -q '/by-name/keyrefuge' /proc/mounts 2>/dev/null; then
  mkdir -p /mnt/ro_keyrefuge 2>/dev/null
  if mount -t f2fs -o ro "/dev/block/by-name/keyrefuge" /mnt/ro_keyrefuge 2>/dev/null; then
    {
      echo
      echo "== /keyrefuge (read-only) =="
      ls -l /mnt/ro_keyrefuge
    } >> "$LOG/diag.txt" 2>&1
    umount /mnt/ro_keyrefuge 2>/dev/null
  fi
fi
if ! grep -q '/by-name/userdata' /proc/mounts 2>/dev/null; then
  mkdir -p /mnt/ro_data 2>/dev/null
  if mount -t f2fs -o ro "/dev/block/by-name/userdata" /mnt/ro_data 2>/dev/null; then
    {
      echo
      echo "== /data (read-only, raw) =="
      ls -la /mnt/ro_data
    } >> "$LOG/diag.txt" 2>&1
    umount /mnt/ro_data 2>/dev/null
  fi
fi

cat > "$LOG/README.txt" <<'EOT'
TWRP diagnostics (SM-A145F, Exynos 850)
=======================================

diag.txt         Everything that matters: dmesg, modules, input/touch,
                 display, thermal, USB, regulators, TEE/decryption, mounts.
recovery.log     TWRP's own log from this boot.
dmesg.txt        Raw kernel log.
logcat.txt       logcat dump (Android userspace messages).
last_kmsg.txt    Kernel log of the previous boot, if the kernel kept it.
decrypt.log      /data decryption attempt (metadata/DE/CE keys).
fstab_crypto.log fstab adjustment before TWRP parsed it.
pstore files     console/ramoops dumps of the previous boot, if any.
SAVED-TO.txt     Where this folder was copied to.

Just send diag.txt (and recovery.log if it is not empty).
EOT

# Where did we manage to save?
: > "$LOG/SAVED-TO.txt"

# 1) internal storage (only works when TWRP could mount /data)
if [ -d /sdcard ] && touch /sdcard/.twrp-diag-test 2>/dev/null; then
  rm -f /sdcard/.twrp-diag-test
  mkdir -p /sdcard/twrp-diag 2>/dev/null
  cp -f "$LOG"/* /sdcard/twrp-diag/ 2>/dev/null
  echo "/sdcard/twrp-diag" >> "$LOG/SAVED-TO.txt"
fi

# 2) microSD card - use it if TWRP already mounted it, otherwise mount it
#    ourselves, trying every filesystem a card may come formatted with.
sd_done=0
for m in /external_sd /mnt/sd; do
  if [ -d "$m" ] && touch "$m/.twrp-diag-test" 2>/dev/null; then
    rm -f "$m/.twrp-diag-test"
    mkdir -p "$m/twrp-diag" 2>/dev/null
    cp -f "$LOG"/* "$m/twrp-diag/" 2>/dev/null
    echo "microSD(already mounted):$m/twrp-diag" >> "$LOG/SAVED-TO.txt"
    sync
    sd_done=1
    break
  fi
done
if [ "$sd_done" = "0" ]; then
  for fs in exfat vfat ext4; do
    for dev in /dev/block/mmcblk1p1 /dev/block/mmcblk1; do
      [ -e "$dev" ] || continue
      mkdir -p /mnt/sd 2>/dev/null
      if mount -t "$fs" -o rw "$dev" /mnt/sd 2>/dev/null; then
        mkdir -p /mnt/sd/twrp-diag 2>/dev/null
        cp -f "$LOG"/* /mnt/sd/twrp-diag/ 2>/dev/null
        echo "microSD($fs on $dev):/twrp-diag" >> "$LOG/SAVED-TO.txt"
        sync
        umount /mnt/sd 2>/dev/null
        sd_done=1
        break
      fi
    done
    [ "$sd_done" = "1" ] && break
  done
fi

# 3) /cache - already mounted by TWRP, or mount it ourselves
saved_cache=0
if [ -d /cache ] && touch /cache/.twrp-diag-test 2>/dev/null; then
  rm -f /cache/.twrp-diag-test
  mkdir -p /cache/twrp-diag 2>/dev/null
  cp -f "$LOG"/* /cache/twrp-diag/ 2>/dev/null
  saved_cache=1
fi
if [ "$saved_cache" = "0" ]; then
  mkdir -p /mnt/cache 2>/dev/null
  if mount -t ext4 -o rw /dev/block/by-name/cache /mnt/cache 2>/dev/null; then
    mkdir -p /mnt/cache/twrp-diag 2>/dev/null
    cp -f "$LOG"/* /mnt/cache/twrp-diag/ 2>/dev/null
    saved_cache=1
    sync
    umount /mnt/cache 2>/dev/null
  fi
fi
[ "$saved_cache" = "1" ] && echo "/cache/twrp-diag" >> "$LOG/SAVED-TO.txt"

# 4) /metadata - unencrypted ext4, survives reboot
saved_meta=0
if [ -d /metadata ] && touch /metadata/.twrp-diag-test 2>/dev/null; then
  rm -f /metadata/.twrp-diag-test
  mkdir -p /metadata/twrp-diag 2>/dev/null
  cp -f "$LOG"/* /metadata/twrp-diag/ 2>/dev/null
  echo "/metadata/twrp-diag (already mounted)" >> "$LOG/SAVED-TO.txt"
  sync
  saved_meta=1
fi
if [ "$saved_meta" = "0" ]; then
  mkdir -p /mnt/metadata 2>/dev/null
  if mount -t ext4 -o rw /dev/block/by-name/metadata /mnt/metadata 2>/dev/null; then
    mkdir -p /mnt/metadata/twrp-diag 2>/dev/null
    cp -f "$LOG"/* /mnt/metadata/twrp-diag/ 2>/dev/null
    echo "/metadata/twrp-diag (mounted by helper)" >> "$LOG/SAVED-TO.txt"
    sync
    umount /mnt/metadata 2>/dev/null
  fi
fi

# Make the result visible in dmesg too, in case nothing was writable.
echo "twrp-diag: saved to: $(tr '\n' ' ' < "$LOG/SAVED-TO.txt")" > /dev/kmsg 2>/dev/null

exit 0
