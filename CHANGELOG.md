# v0.3.4 — 2026-11-30

顶部键可以不用终端就能改（只动脚本与说明，原生程序未变）。

- 新增**文本配置文件** `/sdcard/Download/dell-pen-top.txt`：用文件管理改完保存，约 10 秒内自动生效；
  文件不存在时开机自动生成模板；
- 新增 `bin/top-watch.sh`：后台每 10 秒检查该文件（mtime+大小），有变化就应用；
- `service.sh` 开机先应用一次再拉起监控；`uninstall.sh` 清理监控进程；
- `top-config.sh apply` 支持中英文动作名（`单击 = 截图`）、`cmd <命令>`、注释与空行；
  无法识别的行只提示、不中断；`apply --if-changed` 供监控调用；
- 拆分出 `show_config()`，`show` / `apply` 共用同一份人类可读输出。

# v0.3.3 — 2026-11-30

顶部键不再只能选固定动作，配置命令也更容易用（只改 `bin/top-config.sh`，原生程序与桥接逻辑未动）。

- 新增 `show`：人类可读地列出当前配置，自定义命令会解码显示；
- 新增 `on` / `off`：一键启用/关闭顶部功能，保留已有手势映射；
- 新增 `map <single|double|long> <action>`：只改一个手势，其余保持不变；
- 新增 `cmd <single|double|long> '<shell 命令>'`：直接写原始命令，内部自动转 base64
  （引号、`$`、反引号、多行都不用自己编码），替换掉以前必须手算 base64 的写法；
- 新增 `presets`：列出常用自定义命令（通知栏、设置页、无线调试、截图、电源键等）；
- `get` / `save` / `run` / `side-get` / `side-save` / `status` 保持原样，旧用法继续可用。

# v0.3.2 — 2026-11-30

在 MIUI 14.0.3.0.TMYCNXM（liuqin / Magisk 30.7 / 内核 5.10.136-android12-9）真机上实测通过侧键桥接，并修掉两个真问题。

- **探测字段改用 `u8`**：本机驱动把 `sp+192..223` 整段填 `0xff`。用 `x8` 读 `+210` 会得到
  `0xffffffffffffffff`，既过不了 `b66 == 255` 过滤器，也超出解析器 `≤255` 的限制 → 事件被全部丢弃
  （表现为 `raw_frames=0`）。改成 `u8` 后：3 分钟 `raw_frames=8864 / valid_frames=8864 /
  malformed=0`，`mask_frames=[8636,132,96,0]`，两个侧键都能识别。
- **修复 mksh 下 `flock` 失败**：Android 的 `/system/bin/sh`（mksh）在 exec 时关闭 fd>2，
  `flock -n 9` 报 `Bad file descriptor`，导致手动 `sh control.sh stop` 卡在“停止超时”。
  `control.sh` / `top-control.sh` / `top-config.sh` 现在会自动 re-exec 到 BusyBox ash。
- `compat.sh` 改为先试 `u8` 写法（模块默认），再试上游 `x8` 写法，最后试不带字段的裸符号；
  驱动比对结论补充 MIUI 14.0.3 的实测参考。
- 文档补充 MIUI 14.0.3 实测记录与判读表。
- 真机全链路验证：`getevent` 抓到 `KEY_PAGEUP/KEY_PAGEDOWN`，焦点笔 Plus 在 system_server 收到
  `code=92/93`；打开“接管”后 `FPL|gesture|b1|SHORT → FPL|action|volume_up`，媒体音量 0 → 40。
- 顶部蓝牙键验证：`top.conf` 启用后 `status.json` 变为 `enabled:true / events:1 / last:single`，
  `last-action.txt` 为 `single back exit=0`（单击执行返回）。

---

# v0.3.1 — 2026-11-30

针对“同一台平板、不同 ROM”的情况补上自查能力，桥接逻辑与原生程序未改动。

- 新增 `bin/compat.sh`：只读兼容性自查。打印内核 release/版本串、系统 build、`nt36532_touch` 模块行、
  驱动 `.ko` 的 SHA256、`nvt_ts_work_func` 的 kallsyms 记录；分别尝试注册“带 `$哈希`”与
  “不带哈希”的探测写法并原样回显内核报错；给出采样秒数时挂一个临时探测点取样，列出 `b66` 出现过的取值。
  全程不创建 uinput、不抢正在运行的实例。
- `bin/check.sh` 增加非阻断提示：当前内核不是上游实测内核时，提醒先跑 `compat.sh`。
- 文档补充对 MIUI 14.0.3 官方 boot 镜像的分析：header v4、未压缩 arm64 内核
  `5.10.136-android12-9-…`、lz4 ramdisk，且镜像内没有触控驱动（驱动是可加载模块）。

---

# v0.3.0 (Magisk 版) — 2026-11-30

按 Magisk v30.7 重新打包上游 v0.2.0 的桥接实现，桥接原理与探针参数未改动。

- 安装脚本改为 Magisk 约定：`customize.sh` 校验 `ARCH=arm64` 与 `MAGISK_VER_CODE ≥ 28000`，
  使用 `set_perm*` 设置权限，不再依赖 `$KSU` 变量。
- BusyBox 统一改用 `/data/adb/magisk/busybox`，并保留 KernelSU 路径作为回退，
  使同一套脚本在两种 Root 管理器下都能运行。
- 新增 `action.sh`：由 Magisk 模块卡片的“动作”按钮暂停/恢复（需要 v28.0+）。
- `dell-top-button` 只做 25 字节等长字符串替换（`/data/adb/ksu/bin/busybox` →
  `/data/adb/dellpen/busybox`），由安装脚本与开机脚本建立指向 Magisk BusyBox 的软链接；
  `dell-pen-bridge` 与上游逐字节一致。
- 顶部键配置：Magisk 应用没有模块 WebUI，改为 `bin/top-config.sh` 命令行；
  `webroot/` 仍随包提供，供 KernelSU / APatch 打开。
- 新增 `META-INF/`（Magisk v30.7 官方 `module_installer.sh`），支持恢复模式刷入。
- 新增构建校验脚本：文件清单、LF/BOM、权限、ELF 架构、SHA256、脚本关键内容、ZIP 复检。
- 修正 `control.sh` 启动提示与文档中侧键/笔键对应关系不一致的问题。
- 未在 Magisk 30.7 真机复测；仅在同一 liuqin 环境（HyperOS 移植版 + 指定内核与触控驱动）下使用。

---

# 上游记录（FlowerLing/dell-pen-bridge-liuqin）

## v0.2.0 — 2026-11-12

- WebUI 支持对调侧键 PAGE_UP / PAGE_DOWN，默认上侧键 PAGE_UP、下侧键 PAGE_DOWN。
- 新增顶部蓝牙键监听和 KernelSU WebUI，支持单击、双击、长按独立设置。
- 提供导航、音量、媒体控制、截图和电源键动作，以及 Root 自定义命令。
- 顶部功能默认关闭，配置随升级保留；两个侧键继续通过焦点笔 Plus 设置。

## v0.1.3 — 2026-11-11

- 移除型号、系统版本、内核版本和驱动哈希检查，保留 Root、ARM64、KernelSU、
  运行接口、驱动已加载及焦点笔 Plus 要求；未进行新的实机测试。

## v0.1.2 — 2026-11-11

- 补充 MIT 许可、静态运行库许可与项目说明；提供可指定 Zig 编译器的构建工具与打包模式。
- 原生可执行文件、C 源码与全部 Android Shell 脚本与已实机验证的 0.1.1 逐字节一致。

## v0.1.1 — 2026-11-11

- 修复 Windows CRLF 导致安装器误报程序校验失败的问题。
- 完成正式 KernelSU 安装、重启自动运行与两个实体侧键测试。

## v0.1.0 — 本地测试版本

- 验证侧键读取、虚拟按键桥接、暂停/恢复和异常退出清理。
