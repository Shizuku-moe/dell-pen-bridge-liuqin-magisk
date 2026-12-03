#!/system/bin/sh
# 顶部键配置：顶层数据文件，永不作为 shell 代码 source。
# 用法（root）：
#   top-config.sh show                      查看当前配置（人类可读）
#   top-config.sh apply [--if-changed]      从 /sdcard/Download/dell-pen-top.txt 应用配置
#   top-config.sh on | off                  启用 / 关闭顶部功能（保留手势映射）
#   top-config.sh map <single|double|long> <action>
#   top-config.sh cmd <single|double|long> '<shell 命令>'   任一手势改为自定义命令
#   top-config.sh save <enabled> <single> <double> <long> <b64s> <b64d> <b64l>
#   top-config.sh get | status | presets | side-get | side-save <up> <low>
# 动作：none back home recents volume_up volume_down play_pause next previous
#       screenshot power power_long custom
MODDIR=$(CDPATH= cd "$(dirname "$0")/.." && pwd) || exit 1
BB=/data/adb/magisk/busybox
[ -x "$BB" ] || BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || BB=busybox
# mksh 会在 exec 时关闭 fd>2，flock 会失败；统一转到 BusyBox ash 执行。
if [ -z "$DELL_PEN_BUSYBOX_SHELL" ]; then
  DELL_PEN_BUSYBOX_SHELL=1
  export DELL_PEN_BUSYBOX_SHELL
  exec "$BB" sh "$0" "$@"
fi
DATA=${DELL_TOP_DATA:-/data/adb/dell_pen_bridge_liuqin}
RUNDIR=${DELL_TOP_RUNTIME:-/dev/dell_pen_top_liuqin}
CONFIG=$DATA/top.conf
TOP_FILE=${DELL_TOP_FILE:-/sdcard/Download/dell-pen-top.txt}
MARKER=$DATA/.top-file.applied
umask 077
[ ! -L "$DATA" ] && [ ! -L "$RUNDIR" ] || exit 1
mkdir -p "$DATA" "$RUNDIR" || exit 1
chmod 700 "$DATA" "$RUNDIR"

valid_action() { case "$1" in none|back|home|recents|volume_up|volume_down|play_pause|next|previous|screenshot|power|power_long|custom) return 0;; *) return 1;; esac; }
valid_gesture() { case "$1" in single|double|long) return 0;; *) return 1;; esac; }
trim() { printf '%s' "$1" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }
command_bytes() { printf '%s' "$1" | "$BB" wc -c | "$BB" tr -d ' '; }
encode_command() { printf '%s' "$1" | "$BB" base64 | "$BB" tr -d '\n'; }

action_label() {
  case "$1" in
    none) echo '不执行';; back) echo '返回';; home) echo '回桌面';; recents) echo '最近任务';;
    volume_up) echo '音量 +';; volume_down) echo '音量 -';; play_pause) echo '播放/暂停';;
    next) echo '下一曲';; previous) echo '上一曲';; screenshot) echo '截图';;
    power) echo '电源短按';; power_long) echo '电源长按';; custom) echo '自定义命令';;
    *) echo "$1";;
  esac
}

# 把用户写的动作名（中文或英文）规范化为内部名字
normalize_action() {
  case "$(trim "$1")" in
    none|不执行|无|关闭) echo none;;
    back|返回) echo back;;
    home|主页|桌面|回桌面) echo home;;
    recents|最近任务|多任务) echo recents;;
    volume_up|音量+|音量加|音量增大) echo volume_up;;
    volume_down|音量-|音量减|音量减小) echo volume_down;;
    play_pause|播放|暂停|播放暂停|播放/暂停) echo play_pause;;
    next|下一曲|下一首) echo next;;
    previous|上一曲|上一首) echo previous;;
    screenshot|截图) echo screenshot;;
    power|电源|电源短按) echo power;;
    power_long|电源长按) echo power_long;;
    *) echo '';;
  esac
}

read_config() {
  enabled=0; single=none; double=none; long=none; sc=; dc=; lc=
  if [ -f "$CONFIG" ]; then
    { read -r enabled; read -r single; read -r double; read -r long; read -r sc; read -r dc; read -r lc; } < "$CONFIG"
  fi
  case "$enabled" in 0|1) ;; *) enabled=0;; esac
  valid_action "$single" || single=none
  valid_action "$double" || double=none
  valid_action "$long" || long=none
}

write_config() {
  exec 9> "$DATA/config.lock"; "$BB" flock -x 9 || exit 1
  TEMP=$("$BB" mktemp "$DATA/top.conf.XXXXXX") || exit 1
  printf '%s\n' "$enabled" "$single" "$double" "$long" "$sc" "$dc" "$lc" > "$TEMP" || exit 1
  mv -f "$TEMP" "$CONFIG" || exit 1
}

show_config() {
  if [ "$enabled" = 1 ]; then echo '顶部功能：已启用'; else echo '顶部功能：已关闭（top-config.sh on 可开启）'; fi
  for pair in "single:$single:$sc" "double:$double:$dc" "long:$long:$lc"; do
    g=${pair%%:*}; rest=${pair#*:}; a=${rest%%:*}; c=${rest#*:}
    case "$g" in single) gname='单击';; double) gname='双击';; long) gname='长按';; esac
    echo "$gname：$(action_label "$a")"
    if [ "$a" = custom ] && [ -n "$c" ]; then
      printf '%s' "$c" | "$BB" base64 -d | "$BB" sed 's/^/    /'
      echo
    fi
  done
}

# 只改一个手势，其余保持不变
set_gesture() {
  gesture=$1
  action=$2
  command_text=$3
  valid_gesture "$gesture" || exit 2
  valid_action "$action" || exit 2
  read_config
  if [ "$action" = custom ]; then
    [ -n "$command_text" ] || exit 2
    [ "$(command_bytes "$command_text")" -le 4096 ] || { echo '命令超过 4096 字节'; exit 2; }
    encoded=$(encode_command "$command_text")
  else
    encoded=
  fi
  case "$gesture" in
    single) single=$action; sc=$encoded ;;
    double) double=$action; dc=$encoded ;;
    long) long=$action; lc=$encoded ;;
  esac
  write_config
  echo "已保存：$gesture = $action（$(action_label "$action")）"
}

# /sdcard/Download/dell-pen-top.txt 的模板（首次自动生成）
write_template() {
  mkdir -p "${TOP_FILE%/*}" 2>/dev/null
  cat > "$TOP_FILE" <<'EOF'
# 戴尔笔顶部键配置 —— 改完保存即可，约 10 秒内自动生效（重启也会生效）
#
# 手势：single 单击 / double 双击 / long 长按（约 1 秒后松手）
# 动作：none 不执行   back 返回     home 桌面    recents 最近任务
#       volume_up 音量+  volume_down 音量-      play_pause 播放暂停
#       next 下一曲      previous 上一曲        screenshot 截图
#       power 电源短按   power_long 电源长按    （中文写法也认，例如：单击 = 返回）
# 自定义命令：以 cmd 开头，后面跟任意 Root 命令，例如
#       double = cmd cmd statusbar expand-notifications
#
# 下面这几行就是当前生效的设置，按需改右边的值即可。

enabled = 1
single = back
double = cmd cmd statusbar expand-notifications
long = home
EOF
  chmod 644 "$TOP_FILE" 2>/dev/null
}

top_file_stamp() {
  [ -f "$TOP_FILE" ] || return 1
  stat -c '%Y:%s' "$TOP_FILE" 2>/dev/null || return 1
}

apply_top_file() {
  if_changed=$1
  if [ ! -f "$TOP_FILE" ]; then
    write_template && echo "已生成配置模板：$TOP_FILE（按模板默认值应用）"
  fi
  stamp=$(top_file_stamp) || return 0
  if [ "$if_changed" = "--if-changed" ] && [ -f "$MARKER" ]; then
    [ "$(cat "$MARKER" 2>/dev/null)" != "$stamp" ] || return 0
  fi
  read_config
  changed=0; errors=0
  while IFS= read -r line || [ -n "$line" ]; do
    line=$(printf '%s' "$line" | "$BB" tr -d '\r')
    case "$line" in ''|'#'*) continue;; esac
    key=$(trim "${line%%=*}")
    val=$(trim "${line#*=}")
    [ "$key" != "$line" ] || continue
    case "$key" in
      enabled|启用|开关) g=enabled;;
      single|单击|轻按) g=single;;
      double|双击) g=double;;
      long|长按) g=long;;
      *) errors=$((errors + 1)); continue;;
    esac
    if [ "$g" = enabled ]; then
      case "$val" in
        1|on|ON|true|是|开|开启|启用) enabled=1; changed=1;;
        0|off|OFF|false|否|关|关闭|禁用) enabled=0; changed=1;;
        *) errors=$((errors + 1));;
      esac
      continue
    fi
    case "$val" in
      cmd\ *|cmd\	*)
        command_text=$(trim "${val#cmd}")
        if [ -n "$command_text" ] && [ "$(command_bytes "$command_text")" -le 4096 ]; then
          action=custom
          encoded=$(encode_command "$command_text")
        else
          errors=$((errors + 1)); continue
        fi
        ;;
      *)
        action=$(normalize_action "$val")
        if [ -z "$action" ]; then errors=$((errors + 1)); continue; fi
        encoded=
        ;;
    esac
    case "$g" in
      single) single=$action; sc=$encoded;;
      double) double=$action; dc=$encoded;;
      long) long=$action; lc=$encoded;;
    esac
    changed=1
  done < "$TOP_FILE"
  if [ "$changed" = 1 ]; then
    write_config
    echo '已应用配置：'
    show_config
  else
    echo '配置文件里没有可识别的设置，保持原样'
  fi
  [ "$errors" = 0 ] || echo "提示：有 $errors 行无法识别，已忽略"
  printf '%s' "$stamp" > "$MARKER" 2>/dev/null
  return 0
}

case "${1:-show}" in
  show)
    read_config
    show_config
    ;;
  apply)
    apply_top_file "$2"
    ;;
  on)
    read_config; enabled=1; write_config; echo '已启用顶部键，下次按键生效';;
  off)
    read_config; enabled=0; write_config; echo '已关闭顶部键（手势映射保留）';;
  map)
    [ "$#" -eq 3 ] || { echo '用法：top-config.sh map <single|double|long> <action>'; exit 2; }
    set_gesture "$2" "$3" ''
    ;;
  cmd)
    [ "$#" -eq 3 ] || { echo '用法：top-config.sh cmd <single|double|long> <shell 命令>'; exit 2; }
    set_gesture "$2" custom "$3"
    ;;
  presets)
    cat <<'EOF'
常用自定义命令（在 /sdcard/Download/dell-pen-top.txt 里写 "double = cmd <命令>"，
或命令行 top-config.sh cmd double '<命令>'）：
  cmd statusbar expand-notifications     展开通知栏
  cmd statusbar collapse                 收起通知栏
  cmd statusbar expand-settings          展开快捷设置
  am start -a android.settings.SETTINGS  打开系统设置
  am start -a android.settings.WIFI_SETTINGS        打开 Wi-Fi 设置
  settings put global adb_wifi_enabled 1            开启无线调试
  screencap -p /sdcard/Pictures/top.png             截图到相册
  cmd power toggle                       亮屏 / 息屏（等同电源短按）
  input keyevent 187                     最近任务
  input keyevent 3                       回桌面
  input keyevent 4                       返回
  input keyevent 85                      播放/暂停
  sh /data/local/tmp/my-action.sh        跑你自己的脚本
EOF
    ;;
  side-get)
    upper=104; lower=109
    if [ -f "$DATA/side.conf" ]; then read -r upper lower < "$DATA/side.conf"; fi
    case "$upper:$lower" in 104:109|109:104) ;; *) upper=104; lower=109;; esac
    printf '%s %s\n' "$upper" "$lower"
    ;;
  side-save)
    [ "$#" -eq 3 ] || exit 2
    case "$2:$3" in 104:109|109:104) ;; *) exit 2;; esac
    exec 9> "$DATA/config.lock"; "$BB" flock -x 9 || exit 1
    TEMP=$("$BB" mktemp "$DATA/side.conf.XXXXXX") || exit 1
    printf '%s %s\n' "$2" "$3" > "$TEMP" || exit 1
    mv -f "$TEMP" "$DATA/side.conf" || exit 1
    echo '已保存，松开侧键后下次按下生效'
    ;;
  get)
    read_config
    printf '%s\n' "$enabled" "$single" "$double" "$long" "$sc" "$dc" "$lc"
    ;;
  save)
    [ "$#" -eq 8 ] || exit 2
    case "$2" in 0|1) ;; *) exit 2;; esac
    valid_action "$3" && valid_action "$4" && valid_action "$5" || exit 2
    for command in "$6" "$7" "$8"; do
      [ "${#command}" -le 5464 ] || exit 2
      case "$command" in *[!A-Za-z0-9+/=]*) exit 2;; esac
      printf '%s' "$command" | "$BB" base64 -d >/dev/null 2>&1 || exit 2
    done
    enabled=$2; single=$3; double=$4; long=$5; sc=$6; dc=$7; lc=$8
    write_config
    echo '已保存，下次按键生效'
    ;;
  status)
    pid=$(cat "$RUNDIR/pid" 2>/dev/null)
    case "$pid" in ''|*[!0-9]*) pid=0;; esac
    if [ "$pid" -gt 1 ] && [ "$(readlink "/proc/$pid/exe" 2>/dev/null)" = "$MODDIR/bin/dell-top-button" ] && [ -f "$RUNDIR/status.json" ]; then cat "$RUNDIR/status.json"; else echo '{"running":false,"enabled":false,"connected":false,"events":0,"last":"none"}'; fi
    ;;
  run)
    for flag in disable remove paused; do [ ! -e "$MODDIR/$flag" ] || exit 0; done
    read_config; [ "$enabled" = 1 ] || exit 0
    case "$2" in single) action=$single; code=$sc;; double) action=$double; code=$dc;; long) action=$long; code=$lc;; *) exit 2;; esac
    exec 8> "$DATA/action.lock"; "$BB" flock -n 8 || exit 0
    case "$action" in
      none) exit 0;;
      power_long)
        "$BB" timeout -s KILL 8 /system/bin/input keyevent --longpress 26 >/dev/null 2>&1
        ;;
      custom)
        command=$(printf '%s' "$code" | "$BB" base64 -d) || exit 2
        [ -n "$command" ] || exit 0
        "$BB" timeout -s KILL 8 /system/bin/sh -c "$command" >/dev/null 2>&1
        ;;
      *)
        case "$action" in back) key=4;; home) key=3;; recents) key=187;; volume_up) key=24;; volume_down) key=25;; play_pause) key=85;; next) key=87;; previous) key=88;; screenshot) key=120;; power) key=26;; *) exit 2;; esac
        "$BB" timeout -s KILL 8 /system/bin/input keyevent "$key" >/dev/null 2>&1
        ;;
    esac
    result=$?
    printf '%s %s exit=%s\n' "$2" "$action" "$result" > "$RUNDIR/last-action.txt"
    exit "$result"
    ;;
  *) echo '用法：top-config.sh show|apply|on|off|map|cmd|presets|get|save|status|side-get|side-save'; exit 2;;
esac
