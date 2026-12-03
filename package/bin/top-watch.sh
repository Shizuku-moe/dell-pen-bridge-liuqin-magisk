#!/system/bin/sh
# 监控 /sdcard/Download/dell-pen-top.txt：文件一改，约 10 秒内自动应用。
# 由 service.sh 以单实例方式拉起；模块暂停/禁用时随下次开机停止。
MODDIR=$(CDPATH= cd "$(dirname "$0")/.." && pwd) || exit 1
BB=/data/adb/magisk/busybox
[ -x "$BB" ] || BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || BB=busybox
while :; do
  "$BB" sh "$MODDIR/bin/top-config.sh" apply --if-changed >/dev/null 2>&1
  sleep 10
done
