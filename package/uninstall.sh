#!/system/bin/sh
# Magisk 卸载：停止两个监听程序；配置目录保留，便于重装后继续使用。
MODDIR=${0%/*}
BB=/data/adb/magisk/busybox
[ -x "$BB" ] || BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || BB=busybox
"$BB" sh "$MODDIR/bin/control.sh" stop
# Runtime lives in tmpfs and vanishes on reboot. Keep lock inodes intact here.

"$BB" sh "$MODDIR/bin/top-control.sh" stop

# 顶部键用的 BusyBox 软链接目录由本模块创建，卸载时一并清理。
rm -f /data/adb/dellpen/busybox
rmdir /data/adb/dellpen 2>/dev/null
