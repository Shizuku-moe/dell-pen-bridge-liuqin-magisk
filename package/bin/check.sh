#!/system/bin/sh
fail() { echo "不启动：$*"; exit 1; }
[ "$(id -u)" = 0 ] || fail "需要 Root"
BB=/data/adb/magisk/busybox
[ -x "$BB" ] || fail "未找到 Magisk BusyBox"
# 缺少这些 applet 时桥接脚本会静默失效，安装阶段就报出来。
# 注意：BusyBox 对无效参数也返回 127，因此只看 "applet not found" 字样。
for applet in flock setsid nohup timeout base64 mktemp sha256sum; do
  "$BB" "$applet" --help 2>&1 | grep -q 'applet not found' && fail "Magisk BusyBox 缺少 $applet"
done
[ -c /dev/uinput ] || fail "系统不提供 uinput"
[ -w /sys/kernel/tracing/kprobe_events ] || fail "内核采样接口不可用"
[ -d /sys/kernel/tracing/instances ] || fail "独立采样接口不可用"
grep -q '^nt36532_touch ' /proc/modules || fail "触控驱动尚未加载"
/system/bin/pm path xiaomismartpen.plus 2>/dev/null | grep -q '^package:' || fail "请先安装焦点笔 Plus"
# 非阻断提示：内核/驱动与上游实测环境不同时仍继续启动，但请先用 compat.sh 自查。
KERNEL=$(uname -r)
case "$KERNEL" in
  5.10.237-Fuutao-Qn_miao-source-gc28e50058) ;;
  *) echo "提示：当前内核 $KERNEL 不是上游实测内核；侧键无效时请先运行 bin/compat.sh 自查。" ;;
esac
echo '运行条件检查通过；其他版本兼容性未知'
