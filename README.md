<p align="center">
  <img src="docs/images/banner.png" alt="Dell PN7522W 笔按键桥接 · Magisk 版" width="100%">
</p>

<p align="center">
  <a href="https://github.com/Shizuku-moe/dell-pen-bridge-liuqin-magisk/releases/latest"><img alt="release" src="https://img.shields.io/github/v/release/Shizuku-moe/dell-pen-bridge-liuqin-magisk?style=flat-square&color=38bdf8"></a>
  <a href="https://github.com/Shizuku-moe/dell-pen-bridge-liuqin-magisk/releases"><img alt="downloads" src="https://img.shields.io/github/downloads/Shizuku-moe/dell-pen-bridge-liuqin-magisk/total?style=flat-square&color=38bdf8"></a>
  <img alt="magisk" src="https://img.shields.io/badge/Magisk-%E2%89%A5%2028.0-00af9c?style=flat-square">
  <img alt="android" src="https://img.shields.io/badge/Android%2013-arm64--v8a-3ddc84?style=flat-square&logo=android&logoColor=white">
  <a href="LICENSE"><img alt="license" src="https://img.shields.io/github/license/Shizuku-moe/dell-pen-bridge-liuqin-magisk?style=flat-square&color=blueviolet"></a>
</p>

<h1 align="center">戴尔笔按键桥接 · Magisk 版</h1>

<p align="center">
让 <b>戴尔 PN7522W</b> 在 <b>小米平板 6 Pro</b> 上不止能写字：<br>
两个侧键通过「焦点笔 Plus」触发自定义动作，顶部蓝牙键可以绑成任意按键或命令。
</p>

<p align="center">
  <a href="https://github.com/Shizuku-moe/dell-pen-bridge-liuqin-magisk/releases/latest"><b>⬇️ 下载最新模块</b></a>
  ・
  <a href="README.en.md">English</a>
</p>

> ⚠️ 只针对「小米平板 6 Pro + 这套触控驱动」适配，**不是通用方案**。换 ROM / 内核前请先跑
> [`bin/compat.sh`](#-换-rom--内核自查) 自查，刷机风险自负。

---

## ✨ 能做什么

| 功能 | 说明 |
| --- | --- |
| 🖊 **两个侧键** | 读出驱动里已有的按键状态，转成标准 `KEY_PAGEUP` / `KEY_PAGEDOWN`，由「焦点笔 Plus」当成**笔键 2 / 笔键 1**，单击、双击、长按都能配。真实按压时长保留。 |
| 🔘 **顶部蓝牙键** | 笔顶部那颗键是个蓝牙键盘（`Meta+F20/F19/F18`）。模块把它独占下来，映射成 **返回 / 桌面 / 截图 / 通知栏 / 音量 / 电源 / 任意 Root 命令**。跟笔尖在不在屏幕上无关。 |
| 📝 **免终端改配置** | 顶部键的设置写在 `内部存储/Download/dell-pen-top.txt`，用文件管理改完保存，**约 10 秒自动生效**。 |
| ⏯ **一键暂停/恢复** | Magisk 模块卡片上的「动作」按钮，暂停后释放所有按键，状态保留到下次开机。 |
| 🩺 **换 ROM 自查** | `bin/compat.sh` 会报告内核、驱动 SHA256、kallsyms、kprobe 语法可用性和实际采样值。 |

## 🖼 工作方式

<p align="center"><img src="docs/images/how-it-works.png" alt="工作方式" width="100%"></p>

简单说：侧键状态其实一直在触控驱动里，只是没被上报成按键。模块在驱动处理笔数据的路径上挂一个私有
kprobe 把那个字节读出来，再用 uinput 造一个只有两个键的虚拟键盘（名字 `Xiaomi Smart Pen Keyboard`），
「焦点笔 Plus」本来就认这个设备名和这两个键码，于是侧键就等于笔键了。

笔尖坐标、压力、倾角一律不碰，也不改驱动、boot 或 Plus 的 APK。

## 📦 安装

**准备**：Magisk ≥ 28.0（30.7 实测）・LSPosed（Zygisk 版）・[焦点笔 Plus](https://github.com/BaerYiTo/XiaomiSmartPenPlus)

1. 到 [Releases](https://github.com/Shizuku-moe/dell-pen-bridge-liuqin-magisk/releases/latest) 下载
   `Dell-PN7522W-liuqin-Magisk30.7-v*.zip`（**不要**下 “Source code (zip)”，那是源码）；
2. Magisk 应用 → 模块 → **从本地安装** → 选这个 ZIP → **重启**；
3. LSPosed 里启用「焦点笔 Plus」，作用域勾选 **系统框架**；
4. 打开「焦点笔 Plus」，把两个笔键的**接管**开关打开，再配单击 / 双击 / 长按的动作。

> 不打开「接管」时，模块仍然会发出按键事件，但 Plus 只观察不执行动作。

## 🖊 侧键

笔尖保持在屏幕感应范围内按下侧键即可。默认映射：

| 实体侧键 | 输出 | 焦点笔 Plus |
| --- | --- | --- |
| 上侧键（离笔尖远） | `KEY_PAGEUP` (104) → Android 92 | 笔键 2 |
| 下侧键（靠近笔尖） | `KEY_PAGEDOWN` (109) → Android 93 | 笔键 1 |

要互换两个侧键的输出：

```sh
su -c 'sh /data/adb/modules/dell_pen_bridge_liuqin/bin/top-config.sh side-save 109 104'
```

## 🔘 顶部蓝牙键

用平板自带的文件管理打开 **`内部存储/Download/dell-pen-top.txt`**，改右边的值，保存即生效（约 10 秒）。
文件不存在时开机会自动生成模板：

```ini
# 手势：single 单击 / double 双击 / long 长按（约 1 秒后松手）
# 动作：none back home recents volume_up volume_down play_pause
#       next previous screenshot power power_long，中文名也认（单击 = 截图）
# 自定义命令：cmd 开头，后面跟任意 Root 命令

enabled = 1
single = back
double = cmd cmd statusbar expand-notifications
long = home
```

常见写法：

| 想要的效果 | 配置里写 |
| --- | --- |
| 截图到相册 | `double = cmd screencap -p /sdcard/Pictures/top.png` |
| 开关无线调试 | `long = cmd settings put global adb_wifi_enabled 1` |
| 打开微信 | `single = cmd monkey -p com.tencent.mm 1` |
| 亮屏 / 息屏 | `double = power` |
| 展开通知栏 | `double = cmd cmd statusbar expand-notifications` |
| 跑自己的脚本 | `long = cmd sh /data/local/tmp/my-action.sh` |

限制：自定义命令以 Root 执行、最长 4096 字节、单次最长约 8 秒，执行期间的新按键会被忽略；
**不要**用它启动常驻后台程序。顶部键开启后模块会独占该蓝牙键盘，原来的 `Meta+F20` 等不再传给系统。

<details>
<summary><b>命令行方式（可选，需要终端）</b></summary>

```sh
M=/data/adb/modules/dell_pen_bridge_liuqin
C="sh $M/bin/top-config.sh"

su -c "$C show"                                    # 人类可读的当前配置
su -c "$C apply"                                   # 立刻应用 dell-pen-top.txt
su -c "$C on" / "$C off"                           # 启用 / 关闭顶部键（保留映射）
su -c "$C presets"                                 # 常用命令列表
su -c "$C map single back"                         # 单击 = 返回
su -c "$C cmd double 'cmd statusbar expand-notifications'"
su -c "$C status"                                  # 监听状态
```

</details>

## 🧪 实测环境

| 项目 | 值 |
| --- | --- |
| 设备 | 小米平板 6 Pro（`liuqin`） |
| 系统 | MIUI `V14.0.3.0.TMYCNXM`（Android 13） |
| 内核 | `5.10.136-android12-9-00021-g821df8f5bd36-ab9585204` |
| 触控驱动 | `nt36532_touch.ko`，SHA256 `2508b6b8…3720`（591,680 字节） |
| Root | Magisk 30.7（30700） |
| 动作执行 | 焦点笔 Plus 1.2.1 + LSPosed，作用域「系统框架」 |

实测数据：连续 3 分钟 `raw_frames=9552 / valid_frames=9552 / malformed=0`，
`mask_frames=[8704,604,244,0]`（上、下侧键都能识别）；`getevent` 抓到干净的
`KEY_PAGEUP/KEY_PAGEDOWN`；Plus 日志 `gesture|b1|SHORT → action|volume_up`，音量 0→40。

## ⚠️ 兼容性与风险

- 探针符号 `nvt_ts_work_func$…+0x7fc` 与栈偏移 `+210/+215/+216/+219/+220/+221` 是**按这套驱动写死**的；
- 换内核 / 换驱动版本可能**无效、误触发甚至卡死**，上游自 v0.1.3 起取消了机型校验，取消校验 ≠ 自动适配；
- 仅 ARM64；只针对这台平板这支笔，其他设备不保证可用；
- 顶部键长按超过约 3 秒会触发笔自身断连重连，建议约 1 秒就松手；
- 刷机请自备救砖方案。

## 🩺 换 ROM / 内核自查

```sh
M=/data/adb/modules/dell_pen_bridge_liuqin
su -c 'sha256sum /vendor/lib/modules/nt36532_touch.ko'   # 与实测的 2508b6b8… / 上游 6260743c… 比对
su -c "sh $M/bin/compat.sh"                              # 内核 / 驱动 / kallsyms / kprobe 语法
su -c "sh $M/bin/compat.sh 5"                            # 取样 5 秒：边写字边按侧键，看 b66 取值
```

判读：驱动哈希相同且能注册探测点、采样里 `b66` 只在按键时为 `0x1`/`0xff`，才算这套偏移成立；
`b66` 恒为 `0x0` 或出现杂乱值时**不要继续用**。详见 [README 的判读表](MAGISK-PORT.md) 与 `compat.sh` 输出。

## 🐞 排查

| 现象 | 先看这里 |
| --- | --- |
| 装完没反应 | 是否重启；Magisk 里模块是否启用；`top-config.sh status`；`cat /dev/dell_pen_bridge_liuqin/run.log` |
| 侧键无动作 | 笔尖是否在感应范围；模块是否被「动作」按钮暂停；Plus 是否启用、作用域是否「系统框架」、**接管**是否打开 |
| 顶部键无动作 | `dell-pen-top.txt` 里 `enabled = 1`？笔是否通过蓝牙连上？`cat /dev/dell_pen_top_liuqin/run.log` |
| 安装失败 | 安装日志里“运行条件检查”的具体原因：`/dev/uinput`、`kprobe_events` 可写、`nt36532_touch` 已加载、Plus 已安装 |
| 换了系统后异常 | 立刻在 Magisk 里禁用模块并重启，别硬试 |

报问题时请带上：机型、系统版本、内核版本、Magisk 版本、模块版本，以及上面两个 `run.log`
（只有状态与计数，不含笔迹；请去掉序列号等个人信息）。

## 🔧 构建

只需要 Python 3.10+（复用已验证的原生程序，不需要 Zig）：

```bash
python build_module.py --check    # 静态校验：文件清单 / 换行 / 权限 / ELF / SHA256 / 脚本要点
python build_module.py            # 生成 dist/*.zip + .sha256 + build-manifest.json
```

要启用 Magisk 应用内更新检查，打包时注入 `updateJson`：

```bash
python build_module.py --update-json https://raw.githubusercontent.com/Shizuku-moe/dell-pen-bridge-liuqin-magisk/main/update.json
```

<details>
<summary><b>目录结构</b></summary>

```
├── package/                  # 模块源文件，即 ZIP 内容
│   ├── module.prop  customize.sh  service.sh  action.sh  uninstall.sh  skip_mount
│   ├── META-INF/             # 恢复模式刷入用（Magisk 官方 module_installer.sh）
│   ├── bin/                  # 控制脚本、compat.sh、top-watch.sh、两个原生程序
│   ├── src/                  # C 源码
│   └── webroot/              # 供 KernelSU / APatch 的 WebUI 使用
├── docs/images/              # README 用的图片
├── build_module.py
├── MAGISK-PORT.md            # 逐文件移植说明、真机 bug 定位过程
├── NOTICE.md                 # 与上游的关系、改了什么
├── PUBLISH.md                # 发版流程
└── CHANGELOG.md
```

</details>

## 🙏 致谢

- [FlowerLing/dell-pen-bridge-liuqin](https://github.com/FlowerLing/dell-pen-bridge-liuqin)：侧键桥接的思路、
  kprobe 偏移、两个预编译原生程序都来自这里（MIT），本仓库只做 Magisk 适配；
- [BaerYiTo/XiaomiSmartPenPlus](https://github.com/BaerYiTo/XiaomiSmartPenPlus)：动作配置与执行全靠它；
- Magisk、LSPosed、Zygisk、Linux、Zig、musl 的维护者。

## 📄 许可

[MIT](LICENSE)。第三方声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 `LICENSES/`，
来源与改动说明见 [NOTICE.md](NOTICE.md)。

本项目是社区适配，与 Dell、小米、Magisk 及上述项目作者无隶属或背书关系。

---

<p align="center"><sub>如果这个小模块帮到了你，点个 ⭐ 就是最大的鼓励。</sub></p>
