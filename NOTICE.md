# 来源与改动声明

本仓库是 [FlowerLing/dell-pen-bridge-liuqin](https://github.com/FlowerLing/dell-pen-bridge-liuqin)
（MIT，以下简称“上游”）的 **Magisk 移植版**，不是上游作者的官方发布。

## 沿用了什么

- 侧键桥接的实现思路、内核 kprobe 探测点与字段偏移、`dell_pen_bridge.c` 与 `dell_top_button.c`
  的原始逻辑（上游按 MIT 授权）；
- 上游的两个 ARM64 预编译程序（`bin/dell-pen-bridge`、`bin/dell-top-button`）；
- `LICENSE`、`LICENSES/` 下的 musl / Zig 第三方声明文本；
- README / CHANGELOG / INPUT_PROTOCOL 中的事实性描述（实测环境、按键协议、机制说明）。

## 本仓库改了什么

完整清单见 [MAGISK-PORT.md](MAGISK-PORT.md)，摘要：

- 打包与安装体系改为 Magisk（`customize.sh` / `service.sh` / `action.sh` / `uninstall.sh` / `META-INF`）；
- BusyBox 路径改为 `/data/adb/magisk/busybox`；`dell-top-button` 中写死的路径做了 **25 字节等长替换**
  （`/data/adb/ksu/bin/busybox` → `/data/adb/dellpen/busybox`，由模块建立软链接）；
  `dell-pen-bridge` 与上游逐字节一致；
- kprobe 取数字段由 `x8` 改为 `u8`（避免部分 ROM 把栈帧填 `0xff` 时读数溢出）；
- 顶部键改为“文本文件 + 命令行”配置（Magisk 没有模块 WebUI），并新增 `bin/top-watch.sh` 自动应用；
- 新增 `bin/compat.sh` 换 ROM 自查工具、`build_module.py` 打包校验脚本。

## 商标与责任

本项目为社区适配，与 Dell、Xiaomi、Magisk、KernelSU、LSPosed、焦点笔 Plus 的作者均无隶属或背书关系。
产品名仅用于说明兼容对象。使用风险自负，详见 [README](README.md) 的安全提示。
