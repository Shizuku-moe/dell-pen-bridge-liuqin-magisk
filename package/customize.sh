#!/system/bin/sh
# 本脚本由 Magisk 安装器 source 执行，请勿在此调用 exit。
# 目标环境：Magisk v30.7；动作按钮需要 Magisk v28.0 及以上。

case "$ARCH" in
  arm64) : ;;
  *) abort '需要 ARM64 设备。' ;;
esac
[ -n "$MAGISK_VER_CODE" ] || abort '未检测到 Magisk，请通过 Magisk 安装本模块。'
[ "$MAGISK_VER_CODE" -ge 28000 ] 2>/dev/null || abort '需要 Magisk v28.0 或更高版本；本包按 v30.7 适配。'

# Magisk 自带 BusyBox；Boot 模式指向 /data/adb/magisk，Recovery 模式可能不同。
BB=${MAGISKBIN:-/data/adb/magisk}/busybox
[ -x "$BB" ] || BB=/data/adb/magisk/busybox
[ -x "$BB" ] || abort '未找到 Magisk BusyBox，无法继续。'

ui_print '- 检查运行条件…'
"$BB" sh "$MODPATH/bin/check.sh" || abort '运行条件不满足，未启用桥接。'

verify() {
  [ -f "$1" ] || abort "包内文件缺失：${1##*/}"
  actual=$("$BB" sha256sum "$1" 2>/dev/null) || abort "无法计算校验值：${1##*/}"
  actual=${actual%% *}
  expected=$("$BB" tr -d '\r\n' < "$2" 2>/dev/null) || abort "无法读取校验文件：${2##*/}"
  case "$expected" in ''|*[!0-9a-f]*) abort "校验文件格式错误：${2##*/}" ;; esac
  [ "${#expected}" -eq 64 ] || abort "校验文件长度错误：${2##*/}"
  [ "$actual" = "$expected" ] || abort "包内程序校验失败：${1##*/}"
}
verify "$MODPATH/bin/dell-pen-bridge" "$MODPATH/bin/dell-pen-bridge.sha256"
verify "$MODPATH/bin/dell-top-button" "$MODPATH/bin/dell-top-button.sha256"

# set_perm 会顺带设置 SELinux 上下文；个别恢复环境里 chcon 可能失败，故只作尽力而为，
# 属主与可执行权限另外硬性设置并校验。
set_perm_recursive "$MODPATH/bin" 0 0 0755 0644 2>/dev/null
set_perm "$MODPATH/bin/dell-pen-bridge" 0 0 0755 2>/dev/null
set_perm "$MODPATH/bin/dell-top-button" 0 0 0755 2>/dev/null
chown -R 0:0 "$MODPATH/bin" || abort '模块属主设置失败。'
chmod 0755 "$MODPATH"/bin/dell-pen-bridge "$MODPATH"/bin/dell-top-button || abort '程序权限设置失败。'
for script in "$MODPATH"/*.sh "$MODPATH"/bin/*.sh; do
  [ -f "$script" ] || continue
  chown 0:0 "$script" || abort '脚本属主设置失败。'
  chmod 0755 "$script" || abort '脚本权限设置失败。'
done
[ -x "$MODPATH/bin/dell-pen-bridge" ] && [ -x "$MODPATH/bin/dell-top-button" ] || abort '程序不可执行。'

# 顶部键程序按固定路径调用 BusyBox；该路径与上游二进制中的字符串等长，故用软链接指向 Magisk BusyBox。
mkdir -p /data/adb/dellpen || abort '无法创建 BusyBox 链接目录。'
chmod 700 /data/adb/dellpen || abort 'BusyBox 链接目录权限设置失败。'
ln -sfn "$BB" /data/adb/dellpen/busybox || abort 'BusyBox 链接创建失败。'

OLD=/data/adb/modules/dell_pen_bridge_liuqin
if [ -f "$OLD/bin/control.sh" ] && [ "$OLD" != "$MODPATH" ]; then
  ui_print '- 停止正在运行的旧版桥接…'
  "$BB" sh "$OLD/bin/control.sh" stop || abort '旧版停止失败，请先重启后再更新。'
  [ ! -f "$OLD/paused" ] || touch "$MODPATH/paused"
fi
[ ! -d /data/adb/dell_pen_bridge_liuqin ] || ui_print '- 已保留原有顶部键配置，升级不会丢失。'

ui_print '- 安装完成，请重启平板。'
ui_print '- 侧键动作在“焦点笔 Plus”中设置；顶部键可用模块的“动作”按钮或 bin/top-config.sh 设置。'
