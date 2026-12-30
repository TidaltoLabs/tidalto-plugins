> ⚠️ **本目录是构建产物**（由 `scripts/build.sh` 从 `packages/formal-doc-studio/` 生成）。
> 请勿直接修改；改动请改源文件后重新构建。

<div align="center">

<img src="logos/logo-256.png" alt="formal-doc-studio logo" width="128" height="128" />

# formal-doc-studio

**严肃正式文档编排套件 · 单一真源多载体按需同出 × 5 主题 × 3 原型 × 6 项 DOM/SVG 门禁**

[![Version](https://img.shields.io/badge/version-v0.3.0-0EA5E9)](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/formal-doc-studio/VERSION)
[![Agent Plugins](https://img.shields.io/badge/Agent_Plugins-1.0.0-334155)](https://agent-plugins.org/schemas/1.0.0/plugin.schema.json)
[![Antigravity Plugin](https://img.shields.io/badge/Antigravity_Plugin-v1-334155)](https://antigravity.google/schemas/v1/plugin.json)
[![Bundle](https://img.shields.io/badge/skills-1_%7C_templates_4-10B981)](#目录结构多插件仓内)
[![License: MIT](https://img.shields.io/badge/license-MIT-64748B)](LICENSE)

简体中文 · [English](README_EN.md) &nbsp;|&nbsp; [安装](#安装) · [核心能力](#核心能力) · [运行环境前提](#运行环境前提) · [快速上手](#快速上手) · [变更记录](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/formal-doc-studio/CHANGELOG.md)

</div>

---

面向技术规划书、立项方案、资源规格汇报与技术架构评审的**严肃、保守、严谨**跨宿主 Agent 插件：从一份结构化 JSON 或 YAML 数据真源出发，按需组合同源产出零漂移的 **Markdown 文档 / 分页双轨或无分页流式离线 HTML（零外链、无浏览器依赖）/ A4 竖横版 PDF / 移动端窄屏长图 PNG（`390px@2x`）**，并内置分级环境诊断与 6 项 DOM/SVG 自动化排版门禁。内容只有一份，构建到 Claude Code、Codex CLI、ZCode、Cursor / Copilot、Antigravity、DSH、Qoder、MiniMax Code 等多类宿主。

> 它不是花哨的创意海报或 PPT 模板，而是**政企/央企正式立项与规格汇报的编排纪律**——所有数字、锚点、术语与版式均受程序化门禁约束，确保审阅稿与打印稿严格一致。

---

## 核心能力

- **单一真源（JSON / YAML）多载体按需同出**：通过 `--out-md` / `--out-html` / `--out-pdf` 与 `--formats` 任意组合输出；仅输出 MD + 离线 HTML 时**零浏览器/PDF 引擎依赖**，纯 Python `>= 3.10` 标准库即可编译（`.yaml`/`.yml` 需已安装 `PyYAML`）。
- **屏显 + 印刷双轨离线 HTML（零 CDN / 零外链）**：`@media screen` 提供舒适桌面字号（正文 `15px`、表格 `13–13.5px`、徽章/图注/页脚 `>= 12px`）、左侧 Sticky 目录导航（原生 ScrollSpy、窄屏自动折叠、屏显专属「打印 / 另存 PDF」按钮）、`.tbl-wrap` 防破卡滚动与深色表头 `code` 反白；`@media print` 自动切回 A4 竖版紧凑印刷字号与精确分页。
- **「视觉主题 × 文档原型 × 渲染形态」全解耦**：**5 套严肃出版主题**（`navy-gold` 藏蓝细金、`mono-print` 黑白印刷、`warm-editorial` 暖纸衬线、`gov-slate` 政务青灰、`crimson-official` 绛红典雅）自由搭配 **3 种原型**（`plan` / `spec` / `tech-spec`），支持分页双轨 HTML、**无分页流式网页**（`--html-layout web`）、**A4 竖/横版 PDF**（`--orientation landscape`）以及 **移动端窄屏高清长图 PNG**（`--out-mobile-png`，`390px@2x=780px` 微信防糊宽图、宽表转键值卡片、`360px` 窄 SVG、超长自动按章切图）。
- **桌面 + 移动双套矢量 SVG 图表库**：桌面统一 `viewBox="0 0 820 H"`、移动统一 `viewBox="0 0 360 H"`，全部 `<text>` 强制 `font-size >= 11`；内置分层架构图（动态算高零截断、双行全连线）、甘特图、堆叠全宽工作量图、蛇形正交流水线图与双联对比图。
- **自适应程序化强门禁 + 6 项 DOM/SVG 自动化验收**：多向算术/结构校验、双端锚点互印证、禁用词/凭据/正则拦截、门禁 4A（零外链/锚点/SVG 字号）、门禁 4B（PDF 页数断言），以及 `verify_layout.py --mode desktop|mobile`（含同张 SVG 文本两两零碰撞检测）。
- **分级环境诊断助手**：`check_env.py --mode html|pdf|all` 自动检测 Python 版本、环境切换命令与 PDF 渲染引擎。

---

## 运行环境前提

本插件的 PDF 生成与脚手架脚本需在本地环境运行，执行前请先运行环境检测脚本：

```bash
# 仅产出 Markdown / 离线双轨 HTML（只需 Python >= 3.10，零浏览器依赖）
python3 skills/formal-doc-studio/scripts/check_env.py --mode html

# 同时需要导出 A4 竖版 PDF 或执行自动化 DOM 验收（默认模式）
python3 skills/formal-doc-studio/scripts/check_env.py --mode pdf
```

- **Python 版本**：要求 `>= 3.10`（推荐使用 `uv`、`conda` 或项目 `.venv` 中的 Python 3.12，避免使用 macOS 系统自带 `/usr/bin/python3` 3.9）。
- **PDF 渲染引擎（二选一即可）**：
  1. **首选（零 pip 依赖）**：本地安装 Google Chrome / Chromium / Microsoft Edge（脚本自动探测路径并调用 `--headless=new --print-to-pdf`）；
  2. **回退**：安装 `weasyprint`（`uv pip install weasyprint`）或 `playwright`（`pip install playwright && playwright install chromium`）。
- **可选 Python 包**：`pypdf`（精确页数校验，缺省时脚本自动回退内置正则）、`Pillow`（图标校验）、`PyYAML`（YAML 输入扩展）。

> 判定规则：`check_env.py` 退出码为 `0` 时方可进行 PDF 编译；退出码为 `2` 时按脚本输出提示切换 Python 环境或补装引擎，勿静默跳过 PDF 导出。

---

## 快速上手

```bash
# 1. 按目标载体检查环境（--mode html 零浏览器依赖；--mode pdf 检查渲染引擎）
python3 skills/formal-doc-studio/scripts/check_env.py --mode html

# 2. 初始化文档工程（支持 --preset plan|spec|tech-spec 与 --theme navy-gold|mono-print 自由组合）
python3 skills/formal-doc-studio/scripts/scaffold_doc.py \
  --out ./my-arch \
  --preset tech-spec \
  --theme navy-gold \
  --formats md,html,pdf \
  --title "统一检索服务架构评审报告" \
  --doc-code "ARCH-2027-V1.0"

# 3. 仅编译 Markdown + 离线双轨 HTML（纯 Python 标准库零依赖，亦支持 .yaml/.yml）
python3 ./my-arch/build_doc.py \
  --data ./my-arch/doc_data.json \
  --out-md ./my-arch/report.md \
  --out-html ./my-arch/report.html

# 4. 或四载体全出（无分页流式 HTML + A4 PDF + 移动端窄屏长图 PNG）并运行 6 项 DOM/SVG 门禁
python3 ./my-arch/build_doc.py \
  --data ./my-arch/doc_data.json \
  --out-md ./my-arch/report.md \
  --out-html ./my-arch/report.html \
  --html-layout web \
  --theme warm-editorial \
  --out-pdf ./my-arch/report.pdf \
  --out-mobile-png ./my-arch/report_mobile.png \
  --out-mobile-html ./my-arch/report_mobile.html \
  --formats md,html,pdf,mobile-png
python3 skills/formal-doc-studio/scripts/verify_layout.py --html ./my-arch/report.html --mode desktop
python3 skills/formal-doc-studio/scripts/verify_layout.py --html ./my-arch/report_mobile.html --mode mobile
```

省略 `--preset` 时自动按旧 `--theme` 映射（`navy-gold → plan`、`mono-print → spec`），完全向后兼容。

---

## 安装

### 作为市场源安装

本插件收录在 **TidaltoLabs/tidalto-plugins** 官方插件市场中。各工具只需识别市场仓库地址即可安装。

| 工具 | 市场清单 | 安装方式 |
|---|---|---|
| **Claude Code** | `.claude-plugin/marketplace.json` | `claude plugin marketplace add TidaltoLabs/tidalto-plugins` → `claude plugin install formal-doc-studio@tidalto-plugins`（会话内用 `/plugin ...` 同样可用） |
| **Codex CLI** | `.agents/plugins/marketplace.json` | `codex plugin marketplace add TidaltoLabs/tidalto-plugins` → `codex plugin add formal-doc-studio@tidalto-plugins` |
| **ZCode** | `.claude-plugin/marketplace.json`（优先）与根 `marketplace.json` | 插件市场 → 添加 → 添加插件市场 → 填 `TidaltoLabs/tidalto-plugins`（**仅 UI 入口，无 CLI**） |
| **Qoder** | 无（发布中心审核制，不读取 GitHub 市场清单） | 本地导入构建产出的 `plugins/formal-doc-studio/formal-doc-studio-0.3.0-qoder.zip`（顶层含 `.qoder-plugin/plugin.json`）；公开市场上架后可直接搜索 `formal-doc-studio` 安装 |
| **MiniMax Code** | `.agents/plugins/marketplace.json`（「添加插件市场」入口读取）；官方市场经飞书投稿审核 | 「从 Git 仓库导入」须指向产物子目录 `.../tree/main/plugins/formal-doc-studio/minimax`（填仓库根会失败）；也可复制 `plugins/formal-doc-studio/minimax/` 到 `~/.minimax/plugins/formal-doc-studio/`；官方市场上架后可在插件市场搜索 `formal-doc-studio` 安装 |
| **Cursor / Copilot** | 同 Codex（Agent Plugins 1.0） | 插件面板添加 `TidaltoLabs/tidalto-plugins` |
| **Antigravity** | 暂未上架市场 | CLI 从 GitHub 子目录安装：`agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/antigravity`（安装后 App / IDE 自动同步；也可复制 `plugins/formal-doc-studio/antigravity/` 到 `~/.gemini/config/plugins/formal-doc-studio/` 或业务项目 `.agents/plugins/formal-doc-studio/`） |
| **DSH** | 暂未上架市场 | bundle 安装：`dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/formal-doc-studio/dsh"`（或本地仓库路径）；零安装见 [adapters/dsh/README.md](adapters/dsh/README.md) |

> 各清单指向对应宿主目录：Claude → `plugins/formal-doc-studio/claude/`，Codex/Cursor/Copilot → `plugins/formal-doc-studio/agent-plugins/`，ZCode → `plugins/formal-doc-studio/zcode/`，Qoder → `plugins/formal-doc-studio/qoder/`（另附 `formal-doc-studio-0.3.0-qoder.zip`），MiniMax Code → `plugins/formal-doc-studio/minimax/`（另附 `formal-doc-studio-0.3.0-minimax.zip`）；Antigravity 直接指向 `plugins/formal-doc-studio/antigravity/`（**不要传仓库根 URL**，否则 `agy` 会触发 `plugins/` 批量扫描）。

> **更新机制因宿主而异**：Claude Code / ZCode / Codex / DSH 均统一按 SemVer 版本号更新（随 `packages/formal-doc-studio/VERSION` 升号），Qoder 本地 ZIP 安装需在新版本构建后重新导入，MiniMax Code 本地副本同理需重新复制（官方市场上架后随 SemVer 自动更新）；Antigravity 的 GitHub URL 安装为一次性 clone 落盘，不会自动检查远端更新，升级需重新执行一次 `agy plugin install`（覆盖安装，保留启用/禁用状态）；DSH 市场收录前用 git 安装请固定 commit 或分支。

### Qoder（本地 ZIP 导入 / 发布中心提审）

Qoder 公开市场采用**发布中心审核制**，不读取 GitHub 仓库的市场清单，因此不走「添加插件市场」路径，而是使用构建产物安装或提审：

1. **获取 ZIP**：运行 `./scripts/build.sh` 后，`plugins/formal-doc-studio/` 下会生成 `formal-doc-studio-0.3.0-qoder.zip`——顶层直接包含 `.qoder-plugin/plugin.json` 与 `skills/`、`templates/` 等组件目录（由 Python 标准库确定性打包，无需外部 `zip` 命令）
2. **本地安装**：将 ZIP 作为本地插件导入 Qoder，安装到用户级插件缓存（默认 `~/.qoder/plugins/cache/local/formal-doc-studio/<version>/`；Qoder CN 为 `~/.qoder-cn/plugins/cache/local/...`）
3. **生效验证**：重启 Qoder（或先在插件列表确认版本），新开会话用触发语验证——如「先用 formal-doc-studio 检查本地 Python 环境和 PDF 渲染引擎」或「用 navy-gold 主题起草一份正式年度技术规划书并导出 PDF」
4. **升级**：新版本构建后重新导入同名 ZIP，新旧版本按版本目录并存并启用新版本
5. **上架**：把同一份 ZIP 连同图标、展示信息与自测报告提交 Qoder 发布中心审核；通过后可直接在 Qoder 插件市场搜索 `formal-doc-studio` 安装

### MiniMax Code（三条安装路径）

MiniMax Code 客户端有三种接入方式，**填的位置不同、客户端读到的文件也不同**——填错位置就会出现「发现不了插件」：

| 路径 | 填什么 | 客户端实际读取 |
|---|---|---|
| **添加插件市场** | `TidaltoLabs/tidalto-plugins` | 仓库根的 `.agents/plugins/marketplace.json`，再按清单里每个条目的 `source` 解析插件包 |
| **从 Git 仓库导入** | `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/minimax` | 该**子目录**作为插件包根，读包根的 `.minimax-plugin/plugin.json` |
| **本地复制** | `plugins/formal-doc-studio/minimax/` → `~/.minimax/plugins/formal-doc-studio/` | 数据目录下的 `plugins` 源，Desktop 自动重扫 |

> **「从 Git 仓库导入」不能填仓库根地址**：本仓库是多插件市场仓库，根目录只有市场清单、没有插件清单，客户端会直接报「找不到插件清单」。该入口必须指向**单个插件的产物目录**。
>
> 客户端只识别三类包格式：包根 `plugin.json`（Agent Plugins 1.0）、`.minimax-plugin/plugin.json`（MiniMax 官方格式）、`.claude-plugin/plugin.json` 与 `.codex-plugin/plugin.json`（兼容格式）。因此本仓库可被 MiniMax Code 导入的产物有且只有三个：

| 产物目录 | 客户端识别为 | 导入地址 |
|---|---|---|
| `plugins/formal-doc-studio/minimax/` | MiniMax Plugin（官方格式，推荐） | `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/minimax` |
| `plugins/formal-doc-studio/agent-plugins/` | Agent Plugins 1.0 | `.../tree/main/plugins/formal-doc-studio/agent-plugins` |
| `plugins/formal-doc-studio/claude/` | 兼容格式（Claude Code 形态） | `.../tree/main/plugins/formal-doc-studio/claude` |

> `qoder/`、`zcode/`、`antigravity/`、`dsh/` 是其他宿主的私有包格式，MiniMax Code 无法识别，不要拿它们的地址去导入。

1. **构建产物**：运行 `./scripts/build.sh` 后得到 `plugins/formal-doc-studio/minimax/`（官方包，根含 `.minimax-plugin/plugin.json` 与 `icon.png`）与 `plugins/formal-doc-studio/formal-doc-studio-0.3.0-minimax.zip`（投稿用，ZIP 顶层直接是 `.minimax-plugin/`）
2. **生效验证**：新开会话用触发语验证——如「先用 formal-doc-studio 检查本地 Python 环境和 PDF 渲染引擎」或「用 mono-print 主题生成一份硬件资源规格汇报」；运行时技能名形如 `formal-doc-studio:formal-doc-studio`
3. **升级**：官方市场上架后随 SemVer 更新；「从 Git 仓库导入」按导入时的 commit 取快照，升级需重新导入；本地副本需在新版本构建后重新覆盖复制
4. **投稿上架**：把同一份 ZIP（或公开仓库的 `plugins/formal-doc-studio/minimax/` 子目录）提交到官方投稿表单，选区域 CN / US、启用端「桌面端」，填写展示名 `Formal Doc Studio`、分类 `Productivity` 与最多 3 条示例 query

> 官方包规范化与投稿清单见 [adapters/minimax/README.md](adapters/minimax/README.md)；包内 `*.py` 统一降为 0644，技能正文以 `python3 <脚本路径>` 显式调用。

### DSH（DeepSeek Harness）

```bash
# 从 GitHub 安装 bundle（市场收录前建议固定 commit 或分支）
dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/formal-doc-studio/dsh"

# 或从本地构建产物安装
dsh plugin --profile web add /path/to/tidalto-plugins/plugins/formal-doc-studio/dsh

# 验证安装
dsh plugin --profile web list
dsh --profile web --dump-config
```

详细说明与项目级零安装路径见 [adapters/dsh/README.md](adapters/dsh/README.md)。

### 零安装（不装插件）

适合只想用技能、不想装插件的场景（在 `tidalto-plugins` 仓库根执行）：

```bash
# 技能
mkdir -p ~/.agents/skills
cp -R plugins/formal-doc-studio/dsh/skills/* ~/.agents/skills/

# 模板必须放到技能目录的上两级，否则 ../../templates 解析失败
mkdir -p ~/.agents/templates
cp -R packages/formal-doc-studio/templates/* ~/.agents/templates/
```

> 同一份 `~/.agents/skills/` 会被 **Codex / Cursor / Copilot / Gemini CLI / DSH** 读取。

---

## 目录结构（多插件仓内）

```text
tidalto-plugins/
├── packages/formal-doc-studio/       # 唯一手写源
│   ├── README.md / README_EN.md
│   ├── CHANGELOG.md
│   ├── VERSION                       # 版本号单一来源（v0.3.0）
│   ├── skills/formal-doc-studio/
│   │   ├── SKILL.md                  # 编排规范、判据、反模式表与自检清单
│   │   ├── references/style-and-gates.md  # 5 主题视觉令牌、多形态规范、积木契约与 6 项门禁 SOP
│   │   └── scripts/
│   │       ├── check_env.py          # Python/多模式（html/pdf/all）/引擎与依赖诊断工具
│   │       ├── scaffold_doc.py       # 一键脚手架生成器（--preset / --theme / --html-layout / --orientation / --formats）
│   │       └── verify_layout.py      # 桌面/移动端 6 项自动化 DOM/SVG 排版验收门禁
│   ├── templates/
│   │   ├── build_doc.py.tpl          # 单一真源（JSON/YAML）MD + HTML + PDF + 移动长图编译器
│   │   ├── doc_data.navy-gold.json.tpl    # plan 立项规划样板数据
│   │   ├── doc_data.mono-print.json.tpl   # spec 资源规格样板数据
│   │   └── doc_data.tech-spec.json.tpl    # tech-spec 通用架构/评审样板数据
│   ├── logos/                        # logo.svg + 512/256/128 PNG
│   └── adapters/                     # 7 个宿主的清单与薄适配壳
├── plugins/formal-doc-studio/        # 构建产物（由 scripts/build.sh 生成，勿手改）
│   ├── {agent-plugins,antigravity,claude,dsh,minimax,qoder,zcode}/
│   ├── formal-doc-studio-0.3.0-minimax.zip
│   └── formal-doc-studio-0.3.0-qoder.zip
└── scripts/build.sh                  # 全量自检 + 构建脚本
```

**设计原则：内容只有一份（`packages/formal-doc-studio/skills/` + `templates/`），适配层只放清单。**

---

## 设计取舍

| 取舍 | 原因 |
|---|---|
| 单一 JSON 真源 + 编译器双端同出 | 杜绝审阅版 Markdown 与印刷版 PDF 之间出现口径、汇总数或日期漂移 |
| Chrome/Edge 无头打印优先、`weasyprint` 回退 | 多数办公机已预装浏览器，无需为原生 C 依赖库折腾安装，同时兼顾无桌面环境容器 |
| 零依赖前置 `check_env.py` | 将 Python 3.9 误用、引擎缺失与可选包提示显式化，避免静默产出损坏文档或纯 HTML 冒充 PDF |
| 模板外置而非内联 | 样式与编译器可单点迭代；`../../templates/` 相对引用兼容全宿主与零安装 |
| `*.py` 统一降 0644 并由 `python3` 显式调用 | 满足 MiniMax 等不接受依赖可执行位文件的官方包规范 |
| 内建 6 项 DOM/SVG + 4 道编译门禁 | 用算术核对、锚点印证、纯文本禁词正则、外链/脚本白名单、真实页数断言与 SVG 碰撞检测替代肉眼抽查 |

---

当前版本 **v0.3.0**（单一来源：[VERSION](VERSION)）· 变更历史见 [CHANGELOG.md](CHANGELOG.md) · License: MIT © TidaltoLabs
