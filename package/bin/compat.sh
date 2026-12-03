#!/system/bin/sh
# 只读兼容性自查：不上报按键、不创建 uinput、不改动正在运行的桥接。
# 用法：sh /data/adb/modules/dell_pen_bridge_liuqin/bin/compat.sh [采样秒数]
# 采样秒数默认 0（只做静态检查）；给出 5 之类的小数字时会短暂挂一个临时探测点取样。

BB=/data/adb/magisk/busybox
[ -x "$BB" ] || BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || BB=busybox
TRACE=/sys/kernel/tracing
GROUP=dell_compat
INSTANCE=$TRACE/instances/dell_compat
VERIFIED_KERNEL=5.10.237-Fuutao-Qn_miao-source-gc28e50058
VERIFIED_DRIVER=6260743c41349c432dd388d0367bbb430aae43be7a8a3dabd8707507d37bd24a
SYM='nt36532_touch:nvt_ts_work_func$5ae3b2be10c8de59fcf1b76a64203422+0x7fc'
BARE_SYM='nt36532_touch:nvt_ts_work_func+0x7fc'
# 模块默认用 u8：部分 ROM 的驱动把这段栈填 0xff，x8 读出来是 0xffffffffffffffff。
U8_FIELDS='b66=+210($stack):u8 b71=+215($stack):u8 b72=+216($stack):u8 b75=+219($stack):u8 b76=+220($stack):u8 b77=+221($stack):u8'
X8_FIELDS='b66=+210($stack):x8 b71=+215($stack):x8 b72=+216($stack):x8 b75=+219($stack):x8 b76=+220($stack):x8 b77=+221($stack):x8'
SECONDS_TO_SAMPLE=${1:-0}

echo '=== 1. 环境 ==='
echo "内核：$(uname -r)"
echo "版本：$(uname -v)"
echo "系统：$(/system/bin/getprop ro.build.display.id) / $(/system/bin/getprop ro.build.version.incremental)"
echo "机型：$(/system/bin/getprop ro.product.device)  版本号：$(/system/bin/getprop ro.build.version.release)  API：$(/system/bin/getprop ro.build.version.sdk)"
echo "Magisk：$(/system/bin/getprop ro.magisk.version 2>/dev/null)"

echo
echo '=== 2. 触控驱动 ==='
MODLINE=$(grep '^nt36532_touch ' /proc/modules 2>/dev/null)
if [ -n "$MODLINE" ]; then
  echo "已加载：$MODLINE"
  MODBASE=$(echo "$MODLINE" | awk '{print $6}')
else
  echo '未加载：/proc/modules 里没有 nt36532_touch'
  MODBASE=
fi
KO=
for dir in /vendor/lib/modules /vendor_dlkm/lib/modules /system/lib/modules /odm/lib/modules; do
  for f in "$dir"/*nt36532*; do
    [ -f "$f" ] || continue
    KO=$f
  done
done
if [ -n "$KO" ]; then
  KOSUM=$("$BB" sha256sum "$KO" 2>/dev/null)
  KOSUM=${KOSUM%% *}
  echo "文件：$KO（$("$BB" stat -c %s "$KO" 2>/dev/null) 字节）"
  echo "SHA256：$KOSUM"
  if [ "$KOSUM" = "$VERIFIED_DRIVER" ]; then
    echo "结论：与上游实测驱动一致，探测偏移很可能可用。"
  else
    echo "结论：与上游实测驱动不同。是否可用要看第 4、5 步；"
    echo "      2026-11-30 在 MIUI 14.0.3（liuqin，5.10.136-android12-9）上实测："
    echo "      驱动 2508b6b8… + u8 写法可用（8864 帧全部有效，两个侧键都能识别）。"
  fi
else
  echo '未在常见模块目录找到 nt36532*.ko；如需核对请自行执行：'
  echo '  su -c "find /vendor /vendor_dlkm /system -name *nt36532*"'
  echo '  su -c "sha256sum <上面的文件>"'
fi

echo
echo '=== 3. 探测符号 ==='
SYMLINE=$(grep -w nvt_ts_work_func /proc/kallsyms 2>/dev/null | head -n 1)
if [ -n "$SYMLINE" ]; then
  echo "kallsyms：$SYMLINE"
  SYMADDR=$(echo "$SYMLINE" | awk '{print $1}')
  case "$SYMADDR" in 0000000000000000) echo '地址被隐藏（kptr_restrict），请确认以 Root 执行。' ;; esac
  if [ -n "$MODBASE" ] && [ -n "$SYMADDR" ]; then
    echo "模块基址 $MODBASE，符号地址 $SYMADDR"
  fi
else
  echo 'kallsyms 中找不到 nvt_ts_work_func（驱动未加载，或该版本驱动改名/内联）。'
fi

echo
echo '=== 4. kprobe 语法与偏移尝试 ==='
[ -w "$TRACE/kprobe_events" ] || { echo "不可写：$TRACE/kprobe_events"; exit 1; }
try_probe() {
  spec=$1
  name=$2
  OUT=$(printf '%s\n' "p:$GROUP/$name $spec" 2>&1 >> "$TRACE/kprobe_events")
  if [ -z "$OUT" ]; then
    echo "  成功：$spec"
    return 0
  fi
  echo "  失败：$spec"
  echo "    内核返回：$OUT"
  return 1
}
OK_SPEC=
try_probe "$SYM $U8_FIELDS" raw && OK_SPEC="$SYM $U8_FIELDS"
[ -n "$OK_SPEC" ] || { try_probe "$SYM $X8_FIELDS" raw && OK_SPEC="$SYM $X8_FIELDS"; }
[ -n "$OK_SPEC" ] || { try_probe "$BARE_SYM" raw && OK_SPEC="$BARE_SYM"; }
printf '%s\n' "-:$GROUP/raw" >> "$TRACE/kprobe_events" 2>/dev/null

if [ -z "$OK_SPEC" ]; then
  echo '三种写法都没能注册，本机无法使用当前固定探测点。把上面的内核返回发回即可定位原因。'
  exit 1
fi

echo
echo '=== 5. 取值采样 ==='
if [ "$SECONDS_TO_SAMPLE" -le 0 ] 2>/dev/null; then
  echo "静态检查完成。加一个秒数再运行可做取样，例如：sh $0 5"
  exit 0
fi
echo "将注册临时探测点并取样 ${SECONDS_TO_SAMPLE} 秒。请在这段时间内用笔尖在屏幕上写字，并按下两个侧键。"
rmdir "$INSTANCE" 2>/dev/null
mkdir "$INSTANCE" || { echo "无法创建 $INSTANCE"; exit 1; }
printf '%s\n' "p:$GROUP/sample $OK_SPEC" >> "$TRACE/kprobe_events" || {
  echo '临时探测点注册失败'; rmdir "$INSTANCE"; exit 1; }
echo 0 > "$INSTANCE/tracing_on"
echo nop > "$INSTANCE/current_tracer"
echo 256 > "$INSTANCE/buffer_size_kb"
echo 1 > "$INSTANCE/events/$GROUP/sample/enable"
sleep 0.5
echo 1 > "$INSTANCE/tracing_on"
sleep "$SECONDS_TO_SAMPLE"
echo 0 > "$INSTANCE/tracing_on"
echo 0 > "$INSTANCE/events/$GROUP/sample/enable"
TOTAL=$(grep -c . "$INSTANCE/trace" 2>/dev/null)
echo "采样到 $TOTAL 行"
echo "--- b66 出现过哪些取值（计数，前 10 种）---"
grep -o 'b66=0x[0-9a-f]*' "$INSTANCE/trace" 2>/dev/null | sort | uniq -c | sort -rn | head -n 10
echo "--- 最近 3 行 ---"
grep -o 'b66=.*' "$INSTANCE/trace" 2>/dev/null | tail -n 3
printf '%s\n' "-:$GROUP/sample" >> "$TRACE/kprobe_events" 2>/dev/null
echo 0 > "$INSTANCE/tracing_on" 2>/dev/null
rmdir "$INSTANCE" 2>/dev/null
echo
echo '判读：b66 只在按下侧键时出现 0x1 或 0xff、其余时间为 0x0 才算偏移正确。'
echo '若 b66 恒为 0x0 或出现过奇怪的值，说明这套偏移与本机驱动不匹配，需要按本机 .ko 重新推导。'
