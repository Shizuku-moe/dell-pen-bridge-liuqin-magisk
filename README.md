# Dell PN7522W 笔按键桥接 · Magisk 30.7 适配版

把 [FlowerLing/dell-pen-bridge-liuqin](https://github.com/FlowerLing/dell-pen-bridge-liuqin)
（原版按 KernelSU 打包、版本 0.2.0）移植为**可直接在 Magisk v30.7 上安装**的模块 ZIP。
桥接思路、内核探针参数、原生程序逻辑全部沿用上游，只改动了与 Root 管理器相关的部分。

> **下载**：到本仓库的 [Releases](../../releases) 页面取最新 ZIP（`Dell-PN7522W-liuqin-Magisk30.7-v*.zip`）。
> GitHub 自动生成的 “Source code (zip)” 是源码，**不能**刷入。

| 项目 | 说明 |
| --- | --- |
| 模块 ID | `dell_pen_bridge_liuqin`（与上游相同，避免配置目录分裂） |
| 版本 | `0.3.4`（versionCode `11`） |
| Root 环境 | Magisk **v30.7**（要求 ≥ v28.0，动作按钮从 v28.0 起支持） |
| 设备 | 小米平板 6 Pro `liuqin`，Dell PN7522W 触控笔 |
| 上游基线 | v0.2.0（侧键桥接 + 顶部蓝牙键 + 侧键映射） |
| 许可 | MIT（继承上游，含 musl / Zig 第三方声明） |

## ⚠️ 先读这一段

- 上游的实机验证是在 **KernelSU 32680 + 特定 HyperOS/内核/触控驱动**上完成的。
  本 Magisk 版已在 **MIUI 14.0.3.0.TMYCNXM（liuqin，Magisk 30.7，内核 5.10.136-android12-9）**
  上实测通过侧键桥接与顶部蓝牙键（详见下一节的实测记录）：安装、开机自启、暂停/恢复、
  焦点笔 Plus 动作执行、顶部键单击动作都已跑通。
- 探针符号、偏移、数据布局仍按上游那套驱动写死。换内核或换驱动版本可能无效、
  误触发、卡死甚至重启。上游自 v0.1.3 起取消了型号/内核校验，取消校验不等于自动适配。
- 只在明确知道自己在做什么、且能自行救砖的前提下安装。

## MIUI 14.0.3 实测记录（2026-11-30）

在 `liuqin` / `V14.0.3.0.TMYCNXM` / Magisk 30.7 (30700) / 内核
`5.10.136-android12-9-00021-g821df8f5bd36-ab9585204` / 驱动
`/vendor_dlkm/lib/modules/nt36532_touch.ko`（SHA256 `2508b6b8…`，591,680 字节）上实测：

| 检查项 | 结果 |
| --- | --- |
| kprobe 注册（`u:r:magisk:s0`） | 成功，内核把 `+0x7fc` 规范化成 `+2044` |
| `nvt_ts_work_func$5ae3b2be…` | kallsyms 里存在（那是 KCFI 给静态函数加的后缀，不是哈希校验） |
| 偏移语义 | 反汇编确认 `+0x7fc` 就是 `ldrb w9, [sp, #0xd2]` 后与 `0xff/0xf0/1` 比较 |
| 取数字段 | **必须用 `u8`**：本机驱动把 `sp+192..223` 整段填 `0xff`，`x8` 读出 `0xffffffffffffffff`，既过不了 `b66 == 255` 过滤器也超出解析范围 |
| 桥接运行 3 分钟 | `raw_frames=8864`、`valid_frames=8864`、`malformed=0`、`stale=0`；`transitions=10`；`mask_frames=[8636,132,96,0]` → 上侧键（mask 2，96 帧）与下侧键（mask 1，132 帧）都被识别 |

结论：**这套固定偏移在 MIUI 14.0.3 的官方驱动上可用**，前提是探测字段用 `u8`（v0.3.4 起默认如此）。

进一步验证（同一台机器，重启后由 Magisk 自动启动）：

- `getevent -lt /dev/input/event16` 抓到真实事件序列：
  `KEY_PAGEUP DOWN(282.150) → UP(282.400)`、`KEY_PAGEDOWN DOWN(285.100) → UP(285.400)` … 按压时长被保留；
- 焦点笔 Plus 1.2.1 在 system_server 中收到这些事件：
  `FPL|ims:in|dev=Xiaomi Smart Pen Keyboard|id=18|code=92|action=DOWN`、
  `code=93`（92 = PAGE_UP → 上侧键，93 = PAGE_DOWN → 下侧键），设备名与按键码都和上游接口一致；
- Plus 的 hook：pwm / stub / ims / probe / controller 安装成功；`MiuiStylusTouchFilmManager`
  与 `MiuiStylusShortcutManager#interceptKeyByRemoteControl` 在 MIUI 14 上不存在（属较新 MIUI 的类），
  只影响对应特性，不影响按键分发；
- 打开“接管”（`b1.takeover=true / b2.takeover=true`）后动作执行成功：日志
  `FPL|gesture|b1|SHORT` → `FPL|action|volume_up`，媒体音量 0 → 40，整条链路闭环：
  侧键 → kprobe → 桥接 → uinput → Android → 焦点笔 Plus → 动作。
- 顶部蓝牙键同样跑通：`top.conf` 启用后，`status.json` 从
  `{"enabled":false,"events":0}` 变为 `{"enabled":true,"events":1,"last":"single"}`，
  `last-action.txt` 记录 `single back exit=0`（单击执行了返回）。

## 别的 ROM / 内核（例如 MIUI 14.0.3）

上游的探测点是按 **HyperOS 移植版 `OS4.0.5.27.XMYCNXM` + 内核
`5.10.237-Fuutao-Qn_miao-source-gc28e50058` + `nt36532_touch.ko`（SHA256 `6260743c…`）**
推导出的一组固定值：探测 `nt36532_touch:nvt_ts_work_func$<哈希>+0x7fc`，再从 `$stack+210`、`+221`
取 `b66` 与 `b77`。内核或驱动一变，这些固定值就不再保证成立。

以手上的 **MIUI 14.0.3 官方 boot 镜像**（`magisk_patched-30700_*.img`）为例：

- 镜像格式：Android boot header **v4**，1584 字节头，44.5 MB **未压缩 arm64 Image** + lz4 ramdisk；
- 内核：`5.10.136-android12-9-00021-g821df8f5bd36-ab9585204`（官方 GKI 分支，不是 Fuutao）；
- 内核里搜不到 `nt36532` / `nvt_ts_work_func`：**触控驱动不在 boot 分区**，而是
  `/vendor/lib/modules`（或 `vendor_dlkm/lib/modules`）里的可加载模块；
- 所以**仅凭 boot 镜像无法判断偏移是否可用**，必须先比对驱动本身。

### 三步自查（只读，不产生按键、不抢正在运行的桥接）

```sh
M=/data/adb/modules/dell_pen_bridge_liuqin
su -c "sha256sum /vendor/lib/modules/nt36532_touch.ko"   # 先和 6260743c… 比对
su -c "sh $M/bin/compat.sh"                              # 静态检查：内核/系统/驱动/符号/kprobe 语法
su -c "sh $M/bin/compat.sh 5"                            # 取样 5 秒：边在屏幕上写字边按两个侧键
```

`compat.sh` 会打印：内核 release 与版本串、系统 build、驱动模块行与 `.ko` 的 SHA256、
`nvt_ts_work_func` 的 kallsyms 记录、两种探测写法（带 `$哈希` 与不带）能否被本机内核接受
（失败时原样给出内核返回的文字），以及取样里 `b66` 出现过哪些取值。

判读：

| 自查结果 | 含义 |
| --- | --- |
| 驱动 SHA256 相同 + 至少一种探测写法注册成功 + 按键时 `b66` 为 `0x1`/`0xff` | 偏移可用，模块应当工作 |
| 驱动 SHA256 不同 | 固定偏移不成立，需要按本机 `.ko` 重新推导 |
| 两种写法都注册失败 | 本机内核对 `$哈希` 语法或该符号不支持，把内核返回发来即可定位 |
| 采样里 `b66` 恒为 `0x0` 或出现杂乱值 | 偏移指向了错误的栈位置，**不要继续使用**（可能误触发按键） |

`check.sh` 在每次启动时也会提示当前内核是否与实测内核一致（不阻断启动）。
如果需要我按你的 MIUI 14.0.3 重新推导偏移，请提供：`compat.sh` 的完整输出、
`/vendor/lib/modules/nt36532_touch.ko`（可以只在本地算 SHA256 后告知是否相同）、
`/proc/version` 与 `/proc/kallsyms` 里 `nvt_ts_work_func` 那一行。

## 与上游 KernelSU 版的差异

| 项目 | 上游（KernelSU） | 本版（Magisk 30.7） |
| --- | --- | --- |
| BusyBox | 硬编码 `/data/adb/ksu/bin/busybox` | 统一解析 `/data/adb/magisk/busybox`，保留 ksu 路径作为回退 |
| 顶部键程序的 BusyBox 路径 | 二进制内写死 `/data/adb/ksu/bin/busybox` | 二进制内 25 字节等长替换为 `/data/adb/dellpen/busybox`，由模块创建软链接 |
| 安装脚本 | `customize.sh` 校验 `$KSU=true` | 校验 `MAGISK_VER_CODE ≥ 28000`、`ARCH=arm64`，使用 `set_perm*` |
| 暂停/恢复 | KernelSU 的“动作”按钮 | Magisk 模块卡片的“动作”按钮（`action.sh`，v28.0+） |
| 顶部键设置界面 | KernelSU WebUI | **Magisk 无 WebUI**：用命令行 `bin/top-config.sh`（`webroot/` 仍随包提供，供 KernelSU/APatch 使用） |
| 模块格式 | `module.prop` + 脚本 | 同一套格式，另加 `META-INF/`（Magisk v30.7 官方 `module_installer.sh`），恢复模式也能刷 |
| `skip_mount` | 存在 | 保留（模块不含 `system/`，无需挂载） |
| 卸载 | 清理运行时 | 额外清理 `/data/adb/dellpen` 软链接目录；配置目录照旧保留 |
| 脚本解释器 | KernelSU 的 busybox sh | 自动 re-exec 到 Magisk BusyBox ash（mksh 会关闭 fd>2，导致 `flock` 失败） |

`/data/adb/modules/dell_pen_bridge_liuqin`、`/data/adb/dell_pen_bridge_liuqin`（配置）、
`/dev/dell_pen_bridge_liuqin`、`/dev/dell_pen_top_liuqin`（运行时）这些路径与上游一致，
所以**从 KernelSU 版切过来时，顶部键配置和暂停状态都能保留**。

## 安装

1. 设备已 Root：Magisk v30.7，且已启用 Zygisk（Magisk 内置 Zygisk 或 Zygisk Next 择一）。
2. 已安装并在 LSPosed 中启用“焦点笔 Plus”，作用域勾选**系统框架**（这是侧键动作的实际执行者）。
3. 打开 Magisk 应用 → 模块 → **从本地安装** → 选择
   `dist/Dell-PN7522W-liuqin-Magisk30.7-v0.3.4.zip`。
4. 安装日志应出现“运行条件检查通过”和“安装完成，请重启平板”。**重启**后生效。
5. 在“焦点笔 Plus”里配置侧键：上侧键 → “笔键 2”，下侧键 → “笔键 1”。
6. 笔尖保持在屏幕感应范围内，分别测试两个侧键。

首次给终端应用授权 Root（Magisk 30.7 仍会在应用请求 Root 时弹窗确认）。

## 使用

### 侧键

侧键动作全部在“焦点笔 Plus”里设置，本模块只负责把侧键变成标准按键事件。
模块运行期间不要同时连接小米官方笔或运行旧的电脑端调试程序，否则会出现同名输入设备冲突。

### 顶部蓝牙键

顶部键走蓝牙，不要求笔尖靠近屏幕。单击 = Meta+F20，双击 = Meta+F19，长按约 1 秒 = Meta+F18。

#### 最简单的改法：改一个文本文件（不需要终端、不需要电脑）

用平板自带的“文件管理”，打开

```
内部存储 / Download / dell-pen-top.txt
```

改右边的值、保存，**约 10 秒内自动生效**（重启也会生效）：

```ini
# 手势：single 单击 / double 双击 / long 长按（约 1 秒后松手）
# 动作：none 不执行 / back 返回 / home 桌面 / recents 最近任务
#       volume_up 音量+ / volume_down 音量- / play_pause 播放暂停
#       next 下一曲 / previous 上一曲 / screenshot 截图
#       power 电源短按 / power_long 电源长按
# 自定义命令：cmd 开头，后面跟任意 Root 命令

enabled = 1
single = back
double = cmd cmd statusbar expand-notifications
long = home
```

- 中文写法也认：`单击 = 截图`、`双击 = 返回`、`长按 = 最近任务`；
- 一行写错只会被忽略，不影响其他行（`top-config.sh apply` 会提示第几条有问题）；
- 这个文件在开机时若不存在会自动生成；`enabled = 0` 就是关闭顶部功能。

「动作」按钮（Magisk 模块卡片上）负责暂停/恢复整个模块；顶部键的开关请改 `enabled`。

#### 用命令行改（也可以让我用 adb 帮你改）

```sh
M=/data/adb/modules/dell_pen_bridge_liuqin
C="sh $M/bin/top-config.sh"

su -c "$C show"        # 人类可读的当前配置（自定义命令会解码显示）
su -c "$C apply"       # 立刻应用 /sdcard/Download/dell-pen-top.txt
su -c "$C on"          # 启用（保留已有映射）；off 关闭
su -c "$C presets"     # 列出常用命令

su -c "$C map single back"                                    # 单击 = 返回
su -c "$C cmd double 'cmd statusbar expand-notifications'"    # 双击 = 展开通知栏
su -c "$C save 1 back none none '' '' ''"                     # 一步式旧写法（base64）
su -c "$C status"; su -c "$C side-get"; su -c "$C side-save 109 104"
```

**`map` 可用动作**：`none`、`back`、`home`、`recents`、`volume_up`、`volume_down`、`play_pause`、
`next`、`previous`、`screenshot`、`power`、`power_long`、`custom`。

| 想要的效果 | 写法（配置文件里） |
| --- | --- |
| 截图到相册 | `double = cmd screencap -p /sdcard/Pictures/top.png` |
| 开关无线调试 | `long = cmd settings put global adb_wifi_enabled 1` |
| 打开微信 | `single = cmd monkey -p com.tencent.mm 1` |
| 亮屏 / 息屏 | `double = power` |
| 展开通知栏 | `double = cmd cmd statusbar expand-notifications` |
| 打开开发者选项 | `long = cmd am start -a android.settings.APPLICATION_DEVELOPMENT_SETTINGS` |
| 跑自己的脚本 | `long = cmd sh /data/local/tmp/my-action.sh` |

自定义命令以 Root 执行、最长 4096 字节，保存不会执行、按键时才执行，单次最长约 8 秒，
执行期间的新按键会被忽略；不要用它启动常驻后台程序。

### 暂停 / 恢复 / 状态

```sh
su -c 'sh /data/adb/modules/dell_pen_bridge_liuqin/action.sh'          # 等价于点“动作”按钮
su -c 'sh /data/adb/modules/dell_pen_bridge_liuqin/bin/control.sh status'
su -c 'sh /data/adb/modules/dell_pen_bridge_liuqin/bin/compat.sh'      # 兼容性自查（见上节）
su -c 'cat /dev/dell_pen_bridge_liuqin/run.log'
su -c 'cat /dev/dell_pen_top_liuqin/run.log'
```

## 为什么需要一个 BusyBox 软链接

上游的 `dell-top-button` 在触发自定义命令时直接 `execl()` 一个**写死的**绝对路径
`/data/adb/ksu/bin/busybox`（`src/dell_top_button.c`）。在 Magisk 上该路径不存在，
顶部键动作会静默失败。两种修法：

1. 重新编译，改成 `/data/adb/magisk/busybox`；
2. 保持设备已验证的二进制不动，把这个字符串**等长替换**成模块自己控制的路径，再用软链接指向
   Magisk BusyBox。

本版选择第 2 种，风险最小：

- `/data/adb/ksu/bin/busybox` 与 `/data/adb/dellpen/busybox` 都是 **25 字节**，原地替换不改变
  ELF 布局、不移动任何偏移，只影响这一处字符串；
- `customize.sh`、`service.sh`、`bin/top-control.sh` 都会幂等地
  `ln -sfn /data/adb/magisk/busybox /data/adb/dellpen/busybox`；
- `uninstall.sh` 会移除该软链接与目录；
- `package/bin/dell-top-button.sha256` 已更新为新哈希，安装脚本会强校验。

| 程序 | 上游 SHA256 | 本版 SHA256 |
| --- | --- | --- |
| `dell-pen-bridge` | `3c72e65d…10df` | 未改动，`3c72e65d…10df` |
| `dell-top-button` | `161a56fb…5f9e` | `d7b16adf…5a7d`（仅 25 字节不同） |

想自己核对：

```sh
su -c "strings /data/adb/modules/dell_pen_bridge_liuqin/bin/dell-top-button | grep -a /data/adb"
# 预期输出：/data/adb/dellpen/busybox
```

如果你宁愿自己重编译（可用 Zig 0.13.0，命令行见 `package/src/*.c` 顶部注释，或
`zig cc -target aarch64-linux-musl -static -O2 -std=c11 -Wall -Wextra -Werror`），
把 `src/dell_top_button.c` 里的路径改回 `/data/adb/magisk/busybox`、重新生成
`bin/*.sha256` 再打包即可，其余文件不需要改。

## 构建与校验

只需要 Python 3.10+（不需要 Zig，除非你要重编译原生程序）：

```sh
python build_module.py --check   # 只校验：文件清单、换行/BOM、权限、ELF 架构、SHA256、脚本要点
python build_module.py           # 校验并生成 dist/ 下的 ZIP、.sha256 和 build-manifest.json
```

构建脚本会拒绝以下情况：文件清单多出或缺少文件、文本出现 CRLF/BOM、二进制不是 AArch64 静态 ELF、
二进制与 `*.sha256` 不一致、`dell-top-button` 仍指向 KernelSU 路径、`customize.sh` 调用了 `exit`、
`META-INF/updater-script` 不是 `#MAGISK`。ZIP 内 `*.sh` 与两个原生程序固定为 `0755`，其余 `0644`。

产物：

```
dist/Dell-PN7522W-liuqin-Magisk30.7-v0.3.4.zip
dist/Dell-PN7522W-liuqin-Magisk30.7-v0.3.4.zip.sha256
dist/build-manifest.json
```

## 目录结构

```
dell-pen-bridge-magisk/
├── build_module.py            # 校验 + 打包
├── README.md                  # 本文件
├── MAGISK-PORT.md             # 逐项移植说明与验证状态
├── CHANGELOG.md
└── package/                   # 即 ZIP 内容
    ├── module.prop
    ├── customize.sh  service.sh  action.sh  uninstall.sh  skip_mount
    ├── META-INF/com/google/android/{update-binary,updater-script}
    ├── bin/{check,compat,control,top-control,top-config}.sh
    ├── bin/dell-pen-bridge  bin/dell-top-button  (+ .sha256)
    ├── src/{dell_pen_bridge.c,dell_top_button.c}
    ├── webroot/{index.html,style.css,app.js}
    └── README.md  LICENSE  THIRD_PARTY_NOTICES.md  LICENSES/
```

## 排查

| 现象 | 先看这里 |
| --- | --- |
| 装完没反应 | 是否已重启；Magisk 里模块是否启用；`control.sh status` 是否为“运行中” |
| 侧键无动作 | 笔尖是否在感应范围内；模块是否被“动作”按钮暂停；焦点笔 Plus 是否启用且作用域是系统框架；对应手势是否配置了动作 |
| 顶部键无动作 | `top-config.sh status` 里 `enabled` 是否为 `true`；笔是否通过蓝牙连上；`cat /dev/dell_pen_top_liuqin/run.log` |
| 安装即失败 | 安装日志里“运行条件检查”的具体原因：Root、`/dev/uinput`、`/sys/kernel/tracing/kprobe_events`、`nt36532_touch` 模块、焦点笔 Plus |
| 换了系统/内核后异常 | 立刻在 Magisk 里禁用模块并重启；不要继续试，探针偏移是按旧驱动写死的 |

上报问题时请给出：机型、系统版本、内核版本、Magisk 版本、模块版本，以及上面两个 `run.log`
（`run.log` 只有状态与计数，不含笔迹坐标；请去掉设备序列号等个人信息）。

## 卸载

在 Magisk 应用里移除模块并**重启**。`/data/adb/dell_pen_bridge_liuqin`（顶部键配置）会被保留，
需要彻底清理时自行删除该目录；`/data/adb/dellpen`（BusyBox 软链接）由 `uninstall.sh` 清理。

## 许可与致谢

MIT 许可，继承上游。感谢 [FlowerLing/dell-pen-bridge-liuqin](https://github.com/FlowerLing/dell-pen-bridge-liuqin)
提供已验证的桥接实现与原生程序，[BaerYiTo/XiaomiSmartPenPlus](https://github.com/BaerYiTo/XiaomiSmartPenPlus)
提供动作配置与执行能力，以及 Magisk、KernelSU、LSPosed、Zygisk、Linux、Zig 与 musl。

本项目是社区适配，并非戴尔、小米、Magisk 或上述项目作者的官方组件。
