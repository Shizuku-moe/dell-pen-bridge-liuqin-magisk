# Dell PN7522W 笔按键桥接 · Magisk 版 v0.3.4

把 [FlowerLing/dell-pen-bridge-liuqin](https://github.com/FlowerLing/dell-pen-bridge-liuqin)（KernelSU 版）
移植成可直接在 **Magisk v30.7** 刷入的模块：戴尔 PN7522W 的两个侧键通过「焦点笔 Plus」触发动作，
笔的顶部蓝牙键可以映射成单击 / 双击 / 长按三个任意动作。

## 适用环境

| 项目 | 已验证 |
| --- | --- |
| 设备 | 小米平板 6 Pro（`liuqin`） |
| 系统 | MIUI `V14.0.3.0.TMYCNXM`（Android 13） |
| 内核 | `5.10.136-android12-9-00021-g821df8f5bd36-ab9585204` |
| Root | Magisk 30.7（≥ v28.0 即可，v28 起原生支持 `action.sh`） |
| 依赖 | 焦点笔 Plus 1.2.1 + LSPosed（作用域「系统框架」） |

上游 KernelSU 版的实测环境（HyperOS 移植版 + `5.10.237-Fuutao` 内核）原理相同，但本移植未在那台机器上复测。
固定探针偏移是按 `nt36532_touch.ko` 写的，换 ROM 请先跑 `bin/compat.sh` 自查。

## 安装

1. Magisk 应用 → 模块 → **从本地安装** → 选择本 ZIP → 重启；
2. LSPosed 里启用「焦点笔 Plus」，作用域勾选**系统框架**；
3. 打开「焦点笔 Plus」，把两个笔键的**接管**开关打开，再按需要配置手势动作。

## 功能

- **侧键**：读取驱动里的按键状态 → 生成标准 `KEY_PAGEUP` / `KEY_PAGEDOWN` → 焦点笔 Plus 的笔键 2 / 笔键 1
  （可在模块内对调），保留真实按压时长；
- **顶部蓝牙键**：单击 `Meta+F20`、双击 `Meta+F19`、长按 ≈1 秒 `Meta+F18`，可绑定内置动作或任意 Root 命令；
- **顶部键配置**：用文件管理改 `内部存储/Download/dell-pen-top.txt`，保存后约 10 秒自动生效，不需要终端；
- **动作按钮**：Magisk 模块卡片上的按钮可暂停 / 恢复全部功能，状态保留到下次开机；
- **换 ROM 自查**：`bin/compat.sh` 会报告内核、驱动 SHA256、kallsyms、kprobe 语法与采样结果。

## 安装包

```
Dell-PN7522W-liuqin-Magisk30.7-v0.3.4.zip
SHA256 f82c4cb05648b64917635100a4e3a2a54dc91308a5650a72beb56cae6742401b
```

## 已知限制

- 探针符号、`+0x7fc` 偏移与 `$stack+210/215/216/219/220/221` 字段都是按这套驱动写死的；
  换内核 / 换驱动可能无效、误触发甚至卡死，**不要**在未知环境直接使用；
- 顶部键开启时会独占该蓝牙键盘，原来的 `Meta+F20/F19/F18` 不再传给系统；
- 长按超过约 3 秒会触发笔固件自身的断连重连，建议约 1 秒就松手；
- 仅 ARM64；只在上述机型/系统实测过，其他设备不保证可用。

## 许可与致谢

MIT。基于 [FlowerLing/dell-pen-bridge-liuqin](https://github.com/FlowerLing/dell-pen-bridge-liuqin)
的桥接实现与预编译程序，动作执行依赖 [BaerYiTo/XiaomiSmartPenPlus](https://github.com/BaerYiTo/XiaomiSmartPenPlus)。
本项目是社区适配，与 Dell、小米、Magisk 及上述项目作者无隶属或背书关系。

---

**English summary** — A Magisk port of the Dell PN7522W pen bridge for Xiaomi Pad 6 Pro (liuqin).
Side buttons are bridged into standard PAGE_UP/PAGE_DOWN keys consumed by XiaomiSmartPenPlus; the pen's
Bluetooth top button can be mapped to any action, configured by editing `Download/dell-pen-top.txt`.
Verified on MIUI 14.0.3 / Magisk 30.7. The kernel probe offsets are specific to the matched touch driver.
