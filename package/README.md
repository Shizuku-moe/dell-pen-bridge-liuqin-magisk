# 戴尔 PN7522W 笔按键桥接 · Magisk 版

本模块让已验证的小米平板 6 Pro 在本机读取戴尔 PN7522W 的两个侧键，并把按下/松开交给原版
“焦点笔 Plus”处理；另外可把笔的顶部蓝牙键映射为单击、双击、长按动作。
它基于 [FlowerLing/dell-pen-bridge-liuqin](https://github.com/FlowerLing/dell-pen-bridge-liuqin)
（原版为 KernelSU 打包），按 Magisk v30.7 重新打包，桥接原理与探针参数未改动。

## 安装

1. 保留已安装的 Magisk、Zygisk（Magisk 内置或 Zygisk Next）、LSPosed 与“焦点笔 Plus”。
2. 确认“焦点笔 Plus”已在 LSPosed 启用，作用域勾选“系统框架”。
3. 在 Magisk 应用的“模块”页面选择“从本地安装”，选中本 ZIP，安装后**重启平板**。
4. 在“焦点笔 Plus”里配置：上侧键（离笔尖较远）对应“笔键 2”，下侧键（靠近笔尖）对应“笔键 1”。

只要模块在运行，笔尖保持在屏幕感应范围内即可测试两个侧键。
未配置动作的手势不会执行；快速连按可能被识别为双击。

## 暂停、恢复、卸载

- Magisk 模块卡片上的**动作**按钮：第一次暂停，再次点击恢复；暂停状态保留到下次开机。
- 在 Magisk 中禁用模块会停止桥接；重新启用后需要重启才恢复。
- 在 Magisk 中移除模块并重启。停止时会释放所有按键，并移除本模块的采样点与虚拟设备。
- 模块不修改 boot、vendor 分区、触控驱动文件或“焦点笔 Plus”的 APK 与配置。

## 顶部蓝牙键

默认关闭（三个手势都是“不执行”），首次使用要先启用。

**改法一（不用终端）**：用文件管理打开 `内部存储/Download/dell-pen-top.txt`，改完保存约 10 秒生效：

```ini
enabled = 1
single = back
double = cmd cmd statusbar expand-notifications
long = home
```

动作可写 `none back home recents volume_up volume_down play_pause next previous
screenshot power power_long`，中文名也认（`单击 = 截图`）；`cmd ` 开头表示任意 Root 命令。

**改法二（命令行）**：

```sh
M=/data/adb/modules/dell_pen_bridge_liuqin
sh $M/bin/top-config.sh show
sh $M/bin/top-config.sh apply
sh $M/bin/top-config.sh cmd double 'cmd statusbar expand-notifications'
```

## MIUI 14.0.3 实测

2026-11-30 在 liuqin / V14.0.3.0.TMYCNXM / Magisk 30.7 上实测通过：探测点注册正常，
3 分钟内 `raw_frames=8864`、`valid_frames=8864`、`malformed=0`，两个侧键都能识别
（`mask_frames=[8636,132,96,0]`）。该机驱动为 `2508b6b8…`，探测字段用 `u8` 才正确
（本机驱动把那段栈帧填 0xff，`x8` 会读成 64 位全 1）。

## 换了 ROM（例如 MIUI 14.0.3）

固定探测点只对“实测内核 + 实测驱动”成立。换 ROM 后先做只读自查：

```sh
M=/data/adb/modules/dell_pen_bridge_liuqin
su -c "sha256sum /vendor/lib/modules/nt36532_touch.ko"   # 与 6260743c… 比对
su -c "sh $M/bin/compat.sh"                              # 内核 / 驱动 / 符号 / kprobe 语法
su -c "sh $M/bin/compat.sh 5"                            # 取样：边写字边按两个侧键
```

驱动 SHA256 不同、探测写法注册失败、或采样里 `b66` 恒为 `0x0`，都说明这套偏移在本机不成立，
需要按本机 `.ko` 重新推导；此时不要继续使用。详见 `bin/compat.sh` 的输出说明。

## 原理与限制

触控驱动已经读到戴尔侧键状态，但没有把它们作为标准按键上报。模块在内核正式处理笔数据的路径上
设置私有 kprobe，读取按钮字节，再通过 uinput 创建只含两个按键的 `Xiaomi Smart Pen Keyboard`，
由“焦点笔 Plus”执行动作。原有坐标、压力、倾角路径不被替换。

| 实体侧键 | 状态位 | Linux 按键 | Android 按键 | Plus 配置 |
| --- | --- | --- | --- | --- |
| 上侧键 | `0x02` | `KEY_PAGEUP` (104) | `PAGE_UP` (92) | 笔键 2 |
| 下侧键 | `0x01` | `KEY_PAGEDOWN` (109) | `PAGE_DOWN` (93) | 笔键 1 |

两个按键可在模块内对调（`bin/top-config.sh side-save 109 104`，参数为“上侧键 下侧键”）。
离开感应范围、超过 500 毫秒无有效数据、遇到异常记录或服务停止时会释放按键。

## 诊断

```sh
su -c 'sh /data/adb/modules/dell_pen_bridge_liuqin/bin/control.sh status'
su -c 'cat /dev/dell_pen_bridge_liuqin/run.log'
su -c 'cat /dev/dell_pen_top_liuqin/run.log'
```

本模块是本地适配，不是戴尔、小米、Magisk 或“焦点笔 Plus”作者发布的官方组件。
原版动作应用：https://github.com/BaerYiTo/XiaomiSmartPenPlus
