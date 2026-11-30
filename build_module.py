"""Build the Magisk module ZIP for the Dell PN7522W pen bridge.

Adapted from the upstream KernelSU build script
(https://github.com/FlowerLing/dell-pen-bridge-liuqin). This script only writes
files on the build host; it never connects to or changes a device.

Usage:
    python build_module.py            # verify every file, then build dist/
    python build_module.py --check    # verify only
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
import zipfile
from pathlib import Path

BASE = Path(__file__).resolve().parent
PACKAGE = BASE / "package"
DIST = BASE / "dist"

# Module tree that goes into the ZIP (Magisk layout).
EXPECTED_FILES = {
    "META-INF/com/google/android/update-binary",
    "META-INF/com/google/android/updater-script",
    "module.prop",
    "customize.sh",
    "service.sh",
    "action.sh",
    "uninstall.sh",
    "skip_mount",
    "README.md",
    "LICENSE",
    "THIRD_PARTY_NOTICES.md",
    "LICENSES/Zig-MIT.txt",
    "LICENSES/musl-COPYRIGHT.txt",
    "LICENSES/musl-SOURCE-NOTICES.txt",
    "bin/check.sh",
    "bin/compat.sh",
    "bin/control.sh",
    "bin/top-config.sh",
    "bin/top-watch.sh",
    "bin/top-control.sh",
    "bin/dell-pen-bridge",
    "bin/dell-pen-bridge.sha256",
    "bin/dell-top-button",
    "bin/dell-top-button.sha256",
    "src/dell_pen_bridge.c",
    "src/dell_top_button.c",
    "webroot/index.html",
    "webroot/style.css",
    "webroot/app.js",
}

EXECUTABLE = {
    "customize.sh",
    "service.sh",
    "action.sh",
    "uninstall.sh",
    "bin/check.sh",
    "bin/compat.sh",
    "bin/control.sh",
    "bin/top-config.sh",
    "bin/top-watch.sh",
    "bin/top-control.sh",
    "bin/dell-pen-bridge",
    "bin/dell-top-button",
    "META-INF/com/google/android/update-binary",
}
TEXT_SUFFIXES = {".sh", ".prop", ".md", ".c", ".sha256", ".txt", ".html", ".css", ".js"}
TEXT_NAMES = {"LICENSE", "skip_mount"}

# The Magisk port keeps the device-verified binaries and only rewrites the one
# hard-coded KernelSU BusyBox path (equal length, so no offsets move).
BUSYBOX_SHIM = b"/data/adb/dellpen/busybox"
KSU_BUSYBOX = b"/data/adb/ksu/bin/busybox"
SIDE_CONF = b"/data/adb/dell_pen_bridge_liuqin/side.conf"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def fail(message: str) -> None:
    raise SystemExit(f"错误：{message}")


def check_binary(path: Path) -> bytes:
    data = path.read_bytes()
    if len(data) < 64 or data[:4] != b"\x7fELF":
        fail(f"{path.name} 不是 ELF 可执行文件")
    if data[4:6] != b"\x02\x01":
        fail(f"{path.name} 不是小端 64 位 ELF")
    machine = struct.unpack_from("<H", data, 18)[0]
    if machine != 183:
        fail(f"{path.name} 不是 AArch64 程序")
    return data


def verify_binaries() -> dict[str, str]:
    digests: dict[str, str] = {}
    for name in ("dell-pen-bridge", "dell-top-button"):
        path = PACKAGE / "bin" / name
        data = check_binary(path)
        digest = sha256(data)
        recorded = (PACKAGE / "bin" / f"{name}.sha256").read_bytes()
        if not re.fullmatch(rb"[0-9a-f]{64}\n", recorded):
            fail(f"{name}.sha256 必须是 64 个小写十六进制字符加一个 LF")
        if recorded != (digest + "\n").encode("ascii"):
            fail(f"{name} 与记录的 SHA256 不一致")
        digests[name] = digest

    top = (PACKAGE / "bin" / "dell-top-button").read_bytes()
    if top.count(BUSYBOX_SHIM) != 1:
        fail("dell-top-button 未指向 /data/adb/dellpen/busybox")
    if KSU_BUSYBOX in top:
        fail("dell-top-button 仍包含 KernelSU BusyBox 路径")
    if b"ksu" in top:
        fail("dell-top-button 仍包含 ksu 字符串")

    bridge = (PACKAGE / "bin" / "dell-pen-bridge").read_bytes()
    if bridge.count(SIDE_CONF) != 1:
        fail("dell-pen-bridge 的侧键配置路径异常")
    if KSU_BUSYBOX in bridge:
        fail("dell-pen-bridge 仍包含 KernelSU BusyBox 路径")
    return digests


def verify_text_tree() -> None:
    for relative in sorted(EXPECTED_FILES):
        path = PACKAGE / relative
        if not path.is_file():
            fail(f"缺少文件：{relative}")
        if path.suffix in TEXT_SUFFIXES or path.name in TEXT_NAMES:
            data = path.read_bytes()
            if data.startswith(b"\xef\xbb\xbf"):
                fail(f"不得带 BOM：{relative}")
            if b"\r" in data:
                fail(f"必须使用 LF 换行：{relative}")
            try:
                data.decode("utf-8")
            except UnicodeDecodeError:
                fail(f"必须是 UTF-8：{relative}")


def verify_properties() -> dict[str, str]:
    text = (PACKAGE / "module.prop").read_text(encoding="utf-8")
    props: dict[str, str] = {}
    for line in text.splitlines():
        if not line.strip():
            continue
        if "=" not in line:
            fail(f"module.prop 行格式错误：{line}")
        key, value = line.split("=", 1)
        props[key.strip()] = value.strip()
    for key in ("id", "name", "version", "versionCode", "author", "description"):
        if not props.get(key):
            fail(f"module.prop 缺少 {key}")
    if not re.fullmatch(r"[a-zA-Z][a-zA-Z0-9._-]+", props["id"]):
        fail("module.prop 的 id 不符合 Magisk 规则")
    if not re.fullmatch(r"\d+", props["versionCode"]):
        fail("versionCode 必须是整数")
    if not re.fullmatch(r"\d+\.\d+\.\d+", props["version"]):
        fail("version 应形如 0.3.0")
    return props


def verify_scripts() -> None:
    """Static checks that do not need a shell."""
    expectations = {
        "customize.sh": ["MAGISK_VER_CODE", "set_perm", "/data/adb/dellpen/busybox"],
        "service.sh": ["control.sh\" boot", "top-control.sh\" start"],
        "action.sh": ["control.sh\" toggle"],
        "uninstall.sh": ["control.sh\" stop", "top-control.sh\" stop"],
        "bin/control.sh": ["/data/adb/magisk/busybox", "kprobe_events"],
        "bin/top-control.sh": ["dell-top-button", "/data/adb/dellpen/busybox"],
        "bin/top-config.sh": ["flock", "side-save"],
        "bin/check.sh": ["kprobe_events", "/data/adb/magisk/busybox"],
        "bin/top-watch.sh": ["top-config.sh", "--if-changed"],
        "bin/compat.sh": ["nvt_ts_work_func", "kprobe_events", "6260743c41349c432dd388d0367bbb430aae43be7a8a3dabd8707507d37bd24a"],
    }
    for relative, needles in expectations.items():
        text = (PACKAGE / relative).read_text(encoding="utf-8")
        for needle in needles:
            if needle not in text:
                fail(f"{relative} 缺少必要内容：{needle}")
        if "KernelSU 启用" in text:
            fail(f"{relative} 仍残留 KernelSU 专用文案")
        for line in text.splitlines():
            if line.strip() == "BB=/data/adb/ksu/bin/busybox":
                fail(f"{relative} 仍把 KernelSU BusyBox 当作首选路径")

    for relative in ("customize.sh", "service.sh", "action.sh", "uninstall.sh",
                     "bin/check.sh", "bin/compat.sh", "bin/control.sh", "bin/top-config.sh",
                     "bin/top-watch.sh", "bin/top-control.sh"):
        first = (PACKAGE / relative).read_text(encoding="utf-8").splitlines()[0]
        if first != "#!/system/bin/sh":
            fail(f"{relative} 第一行应为 #!/system/bin/sh")

    if (PACKAGE / "customize.sh").read_text(encoding="utf-8").count("\nexit ") != 0:
        fail("customize.sh 被 source 执行，不得调用 exit")

    updater = (PACKAGE / "META-INF/com/google/android/updater-script").read_bytes()
    if updater != b"#MAGISK\n":
        fail("META-INF updater-script 必须恰好是 #MAGISK")

    installer = (PACKAGE / "META-INF/com/google/android/update-binary").read_bytes()
    if b"util_functions.sh" not in installer or b"install_module" not in installer:
        fail("update-binary 不是 Magisk 官方 module_installer.sh")


def make_archive(output: Path, override: dict[str, bytes] | None = None) -> list[dict[str, object]]:
    override = override or {}
    actual = {p.relative_to(PACKAGE).as_posix() for p in PACKAGE.rglob("*") if p.is_file()}
    if actual != EXPECTED_FILES:
        fail(
            "包内容与清单不一致；缺失="
            f"{sorted(EXPECTED_FILES - actual)} 多余={sorted(actual - EXPECTED_FILES)}"
        )
    manifest: list[dict[str, object]] = []
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for relative in sorted(EXPECTED_FILES):
            data = override.get(relative) or (PACKAGE / relative).read_bytes()
            executable = relative in EXECUTABLE
            mode = 0o100755 if executable else 0o100644
            entry = zipfile.ZipInfo(relative, (2026, 11, 30, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = mode << 16
            entry.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(entry, data, compresslevel=9)
            manifest.append(
                {"path": relative, "size": len(data), "mode": oct(mode), "sha256": sha256(data)}
            )
    with zipfile.ZipFile(output) as archive:
        if archive.testzip() is not None:
            fail("ZIP 完整性检查失败")
        if set(archive.namelist()) != EXPECTED_FILES:
            fail("ZIP 文件清单不一致")
        for record in manifest:
            entry = archive.getinfo(str(record["path"]))
            if oct(entry.external_attr >> 16) != record["mode"]:
                fail(f"ZIP 权限不一致：{record['path']}")
            if sha256(archive.read(entry)) != record["sha256"]:
                fail(f"ZIP 内容哈希不一致：{record['path']}")
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="只校验，不生成 ZIP")
    parser.add_argument(
        "--update-json",
        metavar="URL",
        help="在打包时给 module.prop 追加 updateJson=<URL>（仓库里的 module.prop 不变）",
    )
    args = parser.parse_args()

    verify_text_tree()
    props = verify_properties()
    digests = verify_binaries()
    verify_scripts()
    print(f"模块 {props['id']} v{props['version']} (versionCode {props['versionCode']}) 校验通过")

    if args.check:
        return

    DIST.mkdir(exist_ok=True)
    name = f"Dell-PN7522W-liuqin-Magisk30.7-v{props['version']}.zip"
    output = DIST / name
    if output.exists():
        output.unlink()
    override: dict[str, bytes] = {}
    if args.update_json:
        prop_text = (PACKAGE / "module.prop").read_bytes().decode("utf-8")
        lines = [line for line in prop_text.splitlines() if not line.startswith("updateJson=")]
        lines.append("updateJson=" + args.update_json.strip())
        override["module.prop"] = ("\n".join(lines) + "\n").encode("utf-8")
    files = make_archive(output, override)
    digest = sha256(output.read_bytes())
    report = {
        "artifact": name,
        "sha256": digest,
        "size": output.stat().st_size,
        "module_id": props["id"],
        "version": props["version"],
        "versionCode": props["versionCode"],
        "native_sha256": digests,
        "files": files,
    }
    (DIST / "build-manifest.json").write_bytes(
        (json.dumps(report, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    )
    (output.with_name(output.name + ".sha256")).write_bytes(
        f"{digest}  {name}\n".encode("ascii")
    )
    print(json.dumps({k: report[k] for k in ("artifact", "sha256", "size")}, indent=2))


if __name__ == "__main__":
    main()
