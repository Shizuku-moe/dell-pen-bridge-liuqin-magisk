#!/system/bin/sh
# late_start service：由 Magisk 在开机后以 Root 身份执行。
MODDIR=${0%/*}
BB=/data/adb/magisk/busybox
[ -x "$BB" ] || BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || BB=busybox

# 顶部键程序只认固定路径 /data/adb/dellpen/busybox（与上游二进制字符串等长），每次开机确保软链接存在。
mkdir -p /data/adb/dellpen 2>/dev/null
chmod 700 /data/adb/dellpen 2>/dev/null
SHIM=/data/adb/magisk/busybox
[ -x "$SHIM" ] || SHIM=$BB
case "$SHIM" in /*) ln -sfn "$SHIM" /data/adb/dellpen/busybox 2>/dev/null ;; esac

# 先应用一次 /sdcard/Download/dell-pen-top.txt（文件不存在时会生成模板），
# 再拉起后台监控，之后编辑该文件约 10 秒内生效。
"$BB" sh "$MODDIR/bin/top-config.sh" apply >/dev/null 2>&1
if ! "$BB" pgrep -f "bin/top-watch.sh" >/dev/null 2>&1; then
  nohup "$BB" setsid "$MODDIR/bin/top-watch.sh" >/dev/null 2>&1 &
fi

"$BB" sh "$MODDIR/bin/top-control.sh" start
exec "$BB" sh "$MODDIR/bin/control.sh" boot
