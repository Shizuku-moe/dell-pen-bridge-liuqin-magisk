#!/system/bin/sh
# Magisk 动作按钮：第一次暂停，再次点击恢复。输出显示在 Magisk 应用的内置控制台。
MODDIR=${0%/*}
BB=/data/adb/magisk/busybox
[ -x "$BB" ] || BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || BB=busybox
exec "$BB" sh "$MODDIR/bin/control.sh" toggle
