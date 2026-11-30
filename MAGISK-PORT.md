# 移植说明：KernelSU 版 → Magisk 30.7 版

基线：`FlowerLing/dell-pen-bridge-liuqin` v0.2.0（commit 分支 `main`，2026-11-12）。
本文件记录每一处改动、依据，以及哪些内容**没有被验证**。

## 1. 依据：Magisk v30.7 的模块约定

| 事项 | 依据 |
| --- | --- |
| Magisk 自带 BusyBox 位于 `/data/adb/magisk/busybox`，安装/开机脚本都在 busybox ash 的 standalone 模式执行 | Magisk 官方 Developer Guides “BusyBox” 一节 |
| `customize.sh` 被安装器 **source** 执行，可用的变量有 `MAGISK_VER`、`MAGISK_VER_CODE`、`BOOTMODE`、`MODPATH`、`ARCH`、`IS64BIT`、`API`，函数有 `ui_print`、`abort`、`set_perm`、`set_perm_recursive`；**不得** `exit` | 同上 “Customization” 一节；`util_functions.sh` 的 `install_module()` |
| `action.sh` 从 **Magisk v28.0** 起支持，由 Magisk 应用卡片上的“动作”按钮触发 | Magisk v28.0 更新日志：`[App] Add action.sh support to allow modules to define an action triggered from UI` |
| Magisk **没有**模块 WebUI（`webroot/` 是 KernelSU/APatch 的约定），`webroot/` 在 Magisk 上不会被读取 | 官方模块结构文档只列出 `post-fs-data.sh` / `service.sh` / `uninstall.sh` / `action.sh` / `system.prop` / `sepolicy.rule` |
| 存在 `skip_mount` 时不挂载 `system/`；`disable`/`remove` 状态标记照旧 | 同上 “Status Flags” |
| 恢复模式刷入需要 `META-INF/com/google/android/update-binary`（官方 `module_installer.sh`）与内容为 `#MAGISK` 的 `updater-script` | 同上 “Magisk Module Installer” |
| v30.7 版本号 `MAGISK_VER_CODE = 30700`；应用安装时模块先落到 `/data/adb/modules_update/<id>`，重启后才生效 | `util_functions.sh`：`$BOOTMODE && MODDIRNAME=modules_update` |

Magisk v30.x 把模块实现迁到了 Rust，但**模块格式、脚本接口、目录布局没有变化**，
因此其余沿用上游的脚本逻辑不需要改写。

## 2. 文件级改动

| 文件 | 改动 |
| --- | --- |
| `module.prop` | 名称加 “(Magisk 30.7)”；`version=0.3.4`、`versionCode=11`；`id` 保持 `dell_pen_bridge_liuqin`（与上游同 ID，配置目录/模块目录不分裂）；描述改为说明 Magisk 适配与未验证状态 |
| `customize.sh` | 重写：`ARCH=arm64` 与 `MAGISK_VER_CODE ≥ 28000` 校验取代 `$KSU=true`；BusyBox 取 `$MAGISKBIN/busybox`（回退 `/data/adb/magisk/busybox`）；两个原生程序的 SHA256 校验抽成 `verify()`；`set_perm*` 设置权限；创建 `/data/adb/dellpen/busybox` 软链接；停止旧版桥接的逻辑保留（比较 `$OLD` 与 `$MODPATH`，因为 Magisk 安装期 `MODPATH` 指向 `modules_update`） |
| `service.sh` | BusyBox 路径改为 Magisk 优先；开机先补建软链接，再 `top-control.sh start`，最后 `control.sh boot` |
| `action.sh` | 仅 BusyBox 路径；行为不变（`control.sh toggle`），现在由 Magisk 的“动作”按钮调用 |
| `uninstall.sh` | 仅 BusyBox 路径；新增清理 `/data/adb/dellpen/busybox` 与空目录；配置目录照旧保留 |
| `bin/check.sh` | 增加 `[ -x /data/adb/magisk/busybox ]`；其余检查（Root、`/dev/uinput`、`kprobe_events`、`instances`、`nt36532_touch`、焦点笔 Plus）原样保留 |
| `bin/control.sh` | BusyBox 解析改为 magisk → ksu → PATH；`toggle` 的提示文案由 KernelSU 改为 Magisk；启动成功的提示改成与实际默认映射一致（原来写“上侧键为笔键 1”，与 README 的“上侧键=笔键 2”矛盾） |
| `bin/top-control.sh` | BusyBox 解析；`start` 前补建 `/data/adb/dellpen/busybox` 软链接 |
| `bin/top-config.sh` | BusyBox 解析；新增 `show/apply/on/off/map/cmd/presets`，支持从 `/sdcard/Download/dell-pen-top.txt` 应用配置（中英文动作名、`cmd <命令>`） |
| `bin/top-watch.sh` | 新增：每 10 秒检查配置文件变化并应用（单实例，由 `service.sh` 拉起） |
| `webroot/app.js` | `ksu.exec` 的命令前缀改为“先解析 BusyBox 再执行”的片段，兼容 Magisk/KernelSU；缺少 `window.ksu` 时的提示改为“支持 WebUI 的 Root 管理器”。仅影响在 KernelSU/APatch 下打开该页的情形 |
| `webroot/index.html` | 版本号与一句说明（Magisk 无 WebUI，请用动作按钮 + 命令行） |
| `src/dell_top_button.c` | `execl()` 路径改为 `/data/adb/dellpen/busybox` 并加注释；与随包二进制保持一致 |
| `src/dell_pen_bridge.c` | 仅文件头注释（服务由 Root 管理器托管） |
| `bin/dell-top-button` | **二进制 25 字节等长替换**：`/data/adb/ksu/bin/busybox` → `/data/adb/dellpen/busybox` |
| `bin/dell-pen-bridge` | **未改动**，SHA256 与上游一致 |
| `bin/*.sha256` | 按新内容重算（`dell-pen-bridge` 与上游相同） |
| `META-INF/com/google/android/*` | 新增：Magisk v30.7 官方 `module_installer.sh` 作为 `update-binary`，`updater-script` 为 `#MAGISK` |
| `README.md`（包内） | 按 Magisk 场景重写；Magisk 安装器装完会删掉它，权威文档在仓库根目录 |

## 3. 二进制为什么只打补丁、不重编译

`dell-top-button` 是上游在设备上验证过的 Zig 0.13.0 / musl 静态 AArch64 产物。重新编译会引入
编译器、路径、时间戳等差异，而我们**无法在设备上复测**；相比之下，把一处只用于 `execl()`
的字符串原地替换成等长路径，不改变任何指令、段布局或偏移，是可控的最小改动。

- 原文：`/data/adb/ksu/bin/busybox`（25 字节，`0x3a0`）
- 新文：`/data/adb/dellpen/busybox`（25 字节，`0x3a0`）
- 全文件仅 1 处出现，替换后文件内不再有 `ksu` 字样
- 文件大小不变：`1153496` 字节；ELF 头校验仍为小端 AArch64

替换后 `bin/dell-top-button.sha256` = `d7b16adf024edb0aae36a09bacf197148e0e80a3d8281dc8f1e3c48d892a527d`。
`build_module.py` 每次构建都会检查“恰好出现一次新路径”“不存在旧路径和 `ksu` 字样”“SHA256 与记录一致”。

## 4. 已验证 / 未验证

已做（构建机 + 真机）：

真机（MIUI 14.0.3.0.TMYCNXM / liuqin / Magisk 30.7 / 内核 5.10.136-android12-9）：

- [x] 运行期脚本在 Magisk 域（u:r:magisk:s0）下能以 root 写 kprobe_events
- [x] 模块的固定探测点在该 ROM 的 nt36532_touch.ko（2508b6b8…，591,680 字节）上注册成功并可触发
- [x] 侧键桥接端到端：3 分钟 raw_frames=8864 / valid_frames=8864 / malformed=0，
      mask_frames=[8636,132,96,0]，上/下侧键都能识别（transitions=10）
- [x] 虚拟设备 “Xiaomi Smart Pen Keyboard” 创建成功，KEY 位图仅含 104/109
- [x] 发现并修复：取数字段必须是 u8（本机驱动把这段栈帧填 0xff，x8 读成 64 位全 1）
- [x] 发现并修复：mksh 下 fd>2 被 CLOEXEC，flock 失败 → 脚本自动 re-exec 到 BusyBox ash

构建机上的验证：

- [x] 模块结构符合 Magisk 布局；`META-INF` 使用 v30.7 官方 `module_installer.sh`（`install_module`/`util_functions.sh` 入口）
- [x] 全部文本文件为 UTF-8 无 BOM、纯 LF；`updater-script` 恰为 `#MAGISK`
- [x] 8 个 shell 脚本均以 `#!/system/bin/sh` 开头，并通过 BusyBox 1.39 `ash -n` 语法检查
- [x] `customize.sh` 不含 `exit`（它是被 source 执行的）；`module.prop` 符合 Magisk 的 id/versionCode 规则
- [x] 两个原生程序为小端 64 位 AArch64 ELF，SHA256 与随包 `.sha256` 一致
- [x] `dell-top-button` 仅替换 25 字节、无 `ksu` 残留；`dell-pen-bridge` 与上游逐字节一致
- [x] ZIP 内容清单、`0755`/`0644` 权限、CRC 与逐文件哈希复检
- [x] `webroot/app.js` 通过 `node --check` 语法检查
- [x] 用 Magisk v30.7 官方 APK 中的 `lib/arm64-v8a/libbusybox.so` 核对 applet 表：
      `flock`、`setsid`、`nohup`、`timeout`、`base64`、`mktemp`、`sha256sum`、`readlink`、`sed`、`awk`、`tr`
      全部存在，`bin/check.sh` 里的 applet 自检与运行时脚本依赖成立
- [x] 在构建机上用 BusyBox `sh` 实跑 `bin/top-config.sh`：`save`/`get` 往返、非法 `enabled` 值、
      非法 base64、`side-save`/`side-get`、`run` 的动作记录均符合预期（`control.sh status` 输出“未运行”）

未做（需要真机）：

- [ ] Magisk 30.7 上的实际安装、开机自启
- [ ] 两个实体侧键、顶部键在 Magisk 环境下的行为
- [ ] Magisk 的 SELinux 域（`u:r:magisk:s0`）下写 `kprobe_events` 是否与 KernelSU 的 `u:r:su:s0` 一致
      —— 这是本移植**最值得先验证**的一点，`check.sh` 在安装阶段就会做可写性检查
- [ ] 长期待机耗电（上游同样未测）

## 6. 非实测 ROM 的自查（MIUI 14.0.3 官方镜像的分析）

上游实测组合：内核 `5.10.237-Fuutao-Qn_miao-source-gc28e50058` + `nt36532_touch.ko`
（SHA256 `6260743c…`）+ 探测点 `nt36532_touch:nvt_ts_work_func$<哈希>+0x7fc`，
字段取 `$stack+210`（b66）、`+221`（b77）。这三者任一变化，固定偏移都不再保证成立。

对一个 MIUI 14.0.3 的 Magisk 补丁 boot 镜像（`magisk_patched-30700_*.img`）做了只读分析：

| 项目 | 结果 |
| --- | --- |
| 镜像格式 | `ANDROID!`，header **v4**，header_size 1584，页对齐 4096 |
| 内核 | 46,698,068 字节，**未压缩 arm64 Image**（`MZ` 头），`Linux version 5.10.136-android12-9-00021-g821df8f5bd36-ab9585204` |
| ramdisk | 1,257,604 字节，**lz4 legacy**（`02 21 4c 18`） |
| 触控驱动 | 内核镜像内**不存在** `nt36532` / `nvt_ts_work_func` 字符串 → 驱动是 `/vendor(/vendor_dlkm)/lib/modules` 里的可加载模块 |
| 该内核的 kprobe 语法 | 内置帮助文本只写 `<module>:<symbol>[+<offset>]`，未见 `$哈希` 扩展，也没有对应的格式串 |

结论：**仅凭 boot 镜像无法验证或修正偏移**，必须先看设备上的 `nt36532_touch.ko`。为此新增
`bin/compat.sh`（只读）：

1. 内核/系统信息、模块加载行、`.ko` 路径与 SHA256（比对 `6260743c…`）；
2. `nvt_ts_work_func` 的 kallsyms 记录；
3. 用私有组 `dell_compat` 分别尝试注册“带 `$哈希`”和“不带哈希”的探测写法，回显内核原话，成功后立即删除；
4. 可选采样：临时检测点只看栈值，不产生 uinput 事件，列出 `b66` 的取值分布。

`check.sh` 同时增加了非阻断的内核提示。偏移是否成立的判据见根目录
[README](README.md) 中“别的 ROM / 内核”一节的表格。

## 7. 如果要在自己的环境下复现

1. 解压上游源码，按第 2 节修改脚本；
2. 二选一处理 BusyBox 路径：打 25 字节补丁（本仓库做法）或重编译原生程序；
3. `python build_module.py --check` 直到通过，再 `python build_module.py` 生成 ZIP；
4. 先在 Magisk 里保留一份能救砖的 boot 备份，再安装。

MAGISK 适配的官方文档：
<https://topjohnwu.github.io/Magisk/guides.html>；
v30.7 更新日志：<https://topjohnwu.github.io/Magisk/changes.html>。
