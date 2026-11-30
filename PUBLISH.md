# 发布到 GitHub 的步骤

## 0. 先确认仓库内容

```
dell-pen-bridge-magisk/
├── README.md                 # 主文档（含下载入口、安装、实测记录）
├── MAGISK-PORT.md            # 移植说明：逐文件改动、验证清单
├── NOTICE.md                 # 与上游的关系、改了什么、商标声明
├── CHANGELOG.md
├── LICENSE                   # MIT（沿用上游声明）
├── THIRD_PARTY_NOTICES.md    # musl / Zig 等第三方声明
├── LICENSES/                 # 第三方许可全文
├── build_module.py           # 校验 + 打包脚本（不需要 Zig）
├── update.json               # Magisk 内更新用的清单（发布后填 OWNER/REPO）
├── RELEASE-v0.3.4.md         # Release 正文，直接粘到 GitHub
├── .gitignore
├── .github/workflows/build.yml
├── package/                  # 模块源文件（ZIP 内容）
└── dist/                     # 构建产物（默认被 .gitignore 忽略）
```

**不要提交**：`device/`（驱动 .ko 分析文件）、`dist/`、任何 `.log`、个人截图。
`.gitignore` 已经挡住这些。

## 0.5 分支模型（推荐）

单人维护的模块仓库不需要复杂流程，`main` + `dev` + 短期分支 + tag 就够了：

| 分支 | 用途 | 规则 |
| --- | --- | --- |
| `main` | 发布分支：只放**已验证**的版本 | 开分支保护，只接受 PR/合并，不直接改 |
| `dev` | 日常开发：改脚本、改文档 | 可以直接提交，攒够一个版本再合回 `main` |
| `feature/<名字>`、`fix/<名字>` | 单个改动的短期分支 | 从 `dev` 切，做完合回 `dev` 后删除 |
| tag `v0.3.4` | 版本锚点，GitHub Release 挂在这里 | 只打在 `main` 上，名字与 `module.prop` 的 version 一致 |

```
main   ──●──────────────●──────────●──   (v0.3.4)  (v0.3.5)
          \            /          /
dev        ●──●──●──●──●──●──●────●
                 \   /
feature/xxx       ●─●
```

### 命令（装好 Git 之后）

```bash
# 1) 初始化：默认分支直接叫 main（git ≥ 2.28）
git init -b main
# 老版本 git 用：git init && git branch -M main

git add .
git commit -m "Magisk 30.7 port of the Dell PN7522W pen bridge (v0.3.4)"
git remote add origin https://github.com/<OWNER>/<REPO>.git
git push -u origin main

# 2) 建开发分支
git checkout -b dev
git push -u origin dev

# 3) 做单个改动：从 dev 切短期分支
git checkout dev
git checkout -b feature/top-menu
# …改文件…
git add -A && git commit -m "顶部键：新增按应用分流"
git push -u origin feature/top-menu
# 在 GitHub 上对这个分支发 PR → 目标选 dev → Squash and merge

# 4) 本地合并的做法（不用 PR 时）
git checkout dev && git merge --no-ff feature/top-menu
git branch -d feature/top-menu && git push

# 5) 发版：dev 合回 main，打 tag
git checkout main
git merge --no-ff dev
git tag -a v0.3.4 -m "v0.3.4: Magisk 30.7 适配，MIUI 14.0.3 实测"
git push origin main --tags
```

发布 Release 时在 GitHub 选这个 tag，附件放 `dist/` 的两个文件。

### 没有本地 Git 时（用网页建分支）

1. 仓库首页 → 分支下拉框（默认显示 `main`）→ 输入 `dev` → **Create branch: dev from 'main'**；
2. 之后改文件时选 “Create a new branch for this commit and start a pull request”，
   自动开 `feature/xxx` 并开 PR；
3. 合并走 PR 的 **Squash and merge**；
4. 发版：Releases → Draft a new release → **Choose a tag** → 输入 `v0.3.4` → “Create new tag”；
5. 建议给 `main` 开保护：Settings → Branches → Add branch protection rule → 勾选
   “Require a pull request before merging”。

### 命名与习惯

- 分支名用英文小写 + 连字符：`feature/top-menu`、`fix/flock-fd`，**不要**中文或空格；
- 一个分支只做一件事，合完就删；
- 版本号只在该发版的那个提交上改（`package/module.prop` + `CHANGELOG.md` + `update.json` 三处一起改）；
- `dist/`、`release/` 不进仓库（`.gitignore` 已挡），发布资产只挂 Release 附件。

## 1. 建仓库并推送

```bash
cd dell-pen-bridge-magisk
git init
git add .
git commit -m "Magisk 30.7 port of the Dell PN7522W pen bridge (v0.3.4)"
git branch -M main
git remote add origin https://github.com/<OWNER>/<REPO>.git
git push -u origin main
```

仓库名建议 `dell-pen-bridge-liuqin-magisk`，避免与上游同名造成混淆。

## 2. 本地构建并核对产物

```bash
python build_module.py --check     # 静态校验
python build_module.py             # 生成 dist/*.zip + .sha256 + build-manifest.json
cd dist && sha256sum -c ./*.sha256
```

## 3. 发布 Release

1. GitHub → Releases → **Draft a new release**；
2. Tag：`v0.3.4`，Target：`main`；
3. 标题：`v0.3.4 — Magisk 30.7 适配（MIUI 14.0.3 实测）`；
4. 正文：把 `RELEASE-v0.3.4.md` 的内容整段粘进去；
5. 附件上传：
   - `dist/Dell-PN7522W-liuqin-Magisk30.7-v0.3.4.zip`
   - `dist/Dell-PN7522W-liuqin-Magisk30.7-v0.3.4.zip.sha256`
6. 发布。

## 4. 让 Magisk 应用能“检查更新”（可选）

1. 把 `update.json` 里的 `OWNER/REPO` 换成真实地址（两处 `zipUrl`、一处 `changelog`）；
2. 用带 `updateJson` 的方式重新打包并替换 Release 附件：

   ```bash
   python build_module.py --update-json https://raw.githubusercontent.com/<OWNER>/<REPO>/main/update.json
   ```

   这会在打包时给 `module.prop` 追加 `updateJson=`，仓库里的 `module.prop` 本身不变。
3. 以后每次发版：改 `package/module.prop` 的 `version`/`versionCode`、更新 `update.json`、重新打包上传。

## 5. 发版前自检

- [ ] `python build_module.py --check` 通过（文件清单、LF/BOM、权限、ELF 架构、SHA256、脚本要点）
- [ ] `dist` 里 ZIP 与 `.sha256` 一致
- [ ] README 里的实测环境、版本号、下载说法与实际一致
- [ ] `NOTICE.md` 明确写了“上游 MIT + 本仓库改了什么”
- [ ] Release 正文里的 SHA256 与实际产物一致
- [ ] 没有把 `.ko`、设备日志、序列号、蓝牙地址等提交上去
- [ ] 在真机上装一次 Release 里的 ZIP（不要用本地工作副本），确认能启动

## 6. 建议的仓库设置

- Description：`Magisk port of the Dell PN7522W pen bridge for Xiaomi Pad 6 Pro (liuqin)` + 中文说明；
- Topics：`magisk`、`xiaomi-pad-6-pro`、`liuqin`、`stylus`、`dell-pn7522w`、`kprobe`；
- Releases 里勾选 “Set as the latest release”；
- Issues 模板：让反馈带上机型、ROM 版本、内核版本、`bin/compat.sh` 输出（README「排查」一节已列）。
