<div align="center">

<img src="logos/logo-256.png" alt="tidalto-plugins logo" width="128" height="128" />

# tidalto-plugins

**TidaltoLabs 官方多宿主 Agent 插件市场**

[![Plugins](https://img.shields.io/badge/plugins-3-0EA5E9)](#插件目录)
[![Agent Plugins](https://img.shields.io/badge/Agent_Plugins-1.0.0-334155)](https://agent-plugins.org/schemas/1.0.0/plugin.schema.json)
[![Antigravity Plugin](https://img.shields.io/badge/Antigravity_Plugin-v1-334155)](https://antigravity.google/schemas/v1/plugin.json)
[![License: MIT](https://img.shields.io/badge/license-MIT-64748B)](LICENSE)

简体中文 · [English](README_EN.md) &nbsp;|&nbsp; [插件目录](#插件目录) · [安装方式](#安装方式) · [仓库结构](#仓库结构) · [参与贡献](AGENTS.md)

</div>

---

本仓库是 **TidaltoLabs** 维护的统一 Agent 插件市场（原 `TidaltoLabs/eng-system` 单插件仓库升级而来）。每个插件只维护一份内容源，由构建脚本生成各宿主可直接识别的独立插件包，并通过仓库根目录的市场清单统一分发。

---

## 插件目录

| 插件 | 版本 | 简介 | 技能数 | Claude Code | Codex / Cursor / Copilot | Antigravity | ZCode | DSH | Qoder | MiniMax Code | 文档 |
|---|---:|---|---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|---|
| **[eng-system](packages/eng-system/README.md)** | `1.1.0` | 闭环工程体系技能组：总控并发托管、冷热骨架引导、四档调研、ADR 决策与止损、架构约束与可选 RFC 提案、设定点里程碑、可机验负反馈 Eval、静态一致性自愈审计 | 8 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | [中文](packages/eng-system/README.md) · [EN](packages/eng-system/README_EN.md) |
| **[brand-kit-maker](packages/brand-kit-maker/README.md)** | `0.2.0` | 品牌制作套件：从品牌需求与设计讨论出发，定稿 Logo、配色、文案与字体，并跨平台导出完整站点品牌套件（Python Pillow / PowerShell 7） | 1 | ✅ | ✅ | ✅ | — | — | — | — | [中文](packages/brand-kit-maker/README.md) · [EN](packages/brand-kit-maker/README_EN.md) |
| **[formal-doc-studio](packages/formal-doc-studio/README.md)** | `0.3.0` | 严肃正式文档多载体编排套件（5 套出版主题 × 3 原型 × 中英双语）：单一 JSON/YAML 真源按需产出 Markdown、双轨/无分页离线 HTML、A4 竖横版 PDF 与移动端窄屏长图 PNG，内置环境检查、前置 Schema 校验及 6 项 DOM/SVG 门禁 | 1 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | [中文](packages/formal-doc-studio/README.md) · [EN](packages/formal-doc-studio/README_EN.md) |

> **为什么 `brand-kit-maker` 目前开放给 Claude Code、Codex 与 Antigravity？**
> 该插件的设计讨论阶段依赖宿主会话原生的图像生成与看图评审能力，目前优先承接给原生具备生图能力的 Claude Code、Codex 与 Antigravity；导出脚本现已提供跨平台 Python（`Pillow`）与 Windows PowerShell 7 双实现。

---

## 安装方式

本仓库既是**插件市场**（marketplace），也是**构建产物仓库**。各宿主按下方方式接入后即可按需选择安装其中的插件。

### Claude Code

```bash
# 1. 添加本市场（会话内用 /plugin ... 同样可用）
claude plugin marketplace add TidaltoLabs/tidalto-plugins

# 2. 按需安装插件
claude plugin install eng-system@tidalto-plugins
claude plugin install brand-kit-maker@tidalto-plugins
claude plugin install formal-doc-studio@tidalto-plugins
```

### Codex CLI（Agent Plugins 1.0）

```bash
# 1. 添加本市场
codex plugin marketplace add TidaltoLabs/tidalto-plugins

# 2. 按需安装插件
codex plugin add eng-system@tidalto-plugins
codex plugin add brand-kit-maker@tidalto-plugins
codex plugin add formal-doc-studio@tidalto-plugins
```

### Cursor / GitHub Copilot

在各自插件面板中添加本 GitHub 仓库（识别 `.agents/plugins/marketplace.json`），按需启用 `eng-system`、`brand-kit-maker` 或 `formal-doc-studio`。

### Google Antigravity（`agy`）

Antigravity 目前通过 GitHub 子目录 URL 安装（安装后 App / CLI / IDE 自动同步；升级只需重跑同一条命令，保留启用/禁用状态）：

```bash
agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/antigravity
agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/brand-kit-maker/antigravity
agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/antigravity
```

> **注意**：请务必传入具体插件的子目录 URL，不要直接传仓库根 URL，避免触发 `agy` 对 `plugins/` 的批量扫描。

### ZCode

在 ZCode UI 中打开：**插件市场 → 添加 → 添加插件市场**，填写 `TidaltoLabs/tidalto-plugins`，随后在列表中选择安装 `eng-system` 或 `formal-doc-studio`（ZCode 无 CLI 入口；当同仓存在 `.claude-plugin/marketplace.json` 时 ZCode 优先读取该清单）。

### Qoder

Qoder 公开市场采用**发布中心审核制**，不支持把 GitHub 仓库添加为插件市场。构建脚本会产出以下 ZIP 包（顶层直接包含 `.qoder-plugin/plugin.json`），用于本地安装或发布中心提审：

- `plugins/eng-system/eng-system-<version>-qoder.zip`
- `plugins/formal-doc-studio/formal-doc-studio-<version>-qoder.zip`

- **本地安装**：将对应 ZIP 作为本地插件导入 Qoder（安装到用户级插件目录）；
- **公开市场**：上架审核通过后，可直接在 Qoder 插件市场搜索 `eng-system` 或 `formal-doc-studio` 安装，升级随市场版本（SemVer）更新。

### MiniMax Code

MiniMax Code 有三种接入方式，**填的位置不同，客户端读到的文件也不同**——填错位置就会出现「发现不了插件」：

- **添加插件市场**：填 `TidaltoLabs/tidalto-plugins`，客户端读仓库根的 `.agents/plugins/marketplace.json`，再按清单逐个解析插件包；
- **从 Git 仓库导入**：必须填**单个插件的产物子目录**，例如 `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/minimax` 或 `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/minimax`（MiniMax 官方格式；各插件的 `.../agent-plugins` 与 `.../claude` 两种同样可识别）。**填仓库根地址会失败**——根目录是多插件市场清单，不是插件包；
- **本地安装**：把 `plugins/<plugin>/minimax/` 复制到 `~/.minimax/plugins/<plugin>/`（如 `eng-system`、`formal-doc-studio`），Desktop 自动重扫识别。

构建脚本会产出 `plugins/<plugin>/minimax/`（官方包，根含 `.minimax-plugin/plugin.json`）与投稿用 `plugins/<plugin>/<plugin>-<version>-minimax.zip`；官方上架目录只能经飞书投稿表单进入，上架后可在插件市场搜索对应插件名安装，升级随官方 SemVer 更新。

### DSH（DeepSeek Harness）

```bash
# 从 GitHub 安装 bundle（市场收录前建议固定 commit 或分支）
dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/eng-system/dsh"
dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/formal-doc-studio/dsh"
```

零安装用法见 [packages/eng-system/adapters/dsh/README.md](packages/eng-system/adapters/dsh/README.md) 与 [packages/formal-doc-studio/adapters/dsh/README.md](packages/formal-doc-studio/adapters/dsh/README.md)。

---

## 宿主清单与更新机制

| 市场清单 | 适用宿主 | 指向产物 | 更新机制 |
|---|---|---|---|
| `.claude-plugin/marketplace.json` | Claude Code（ZCode 优先兼容） | `plugins/<plugin>/claude/` | SemVer（随各插件 `VERSION` 升号） |
| `.agents/plugins/marketplace.json` | Codex CLI / Cursor / Copilot | `plugins/<plugin>/agent-plugins/` | SemVer（随各插件 `VERSION` 升号） |
| `marketplace.json` | ZCode 根清单 / 官方市场格式 | `plugins/<plugin>/zcode/` | SemVer（随各插件 `VERSION` 升号） |
| 本地 ZIP / 发布中心 | Qoder | `plugins/<plugin>/qoder/`（另产出 `<plugin>-<version>-qoder.zip`） | SemVer（随各插件 `VERSION` 升号；ZIP 每次构建重新生成） |
| 官方包 / 投稿 ZIP | MiniMax Code | `plugins/<plugin>/minimax/`（另产出 `<plugin>-<version>-minimax.zip`） | 官方市场按 SemVer 更新；「从 Git 仓库导入」取的是导入时 commit 的快照，升级需重新导入；本地副本需重新复制 |
| 子目录直装 | Antigravity / DSH | `plugins/<plugin>/antigravity/`、`dsh/` | Antigravity 重跑 `install` 覆盖升级；DSH 随 git ref / bundle 版本 |

---

## 仓库结构

```text
tidalto-plugins/
├── README.md                          # 中文总览（本文件）
├── README_EN.md                       # 英文总览
├── AGENTS.md                          # 贡献者与技能写作规约
├── CHANGELOG.md                       # 市场级变更记录
├── LICENSE                            # MIT
├── logos/                             # 市场总览 Logo（logo.svg + 512/256/128 透明底 PNG）
├── .claude-plugin/marketplace.json    # Claude Code（及 ZCode 优先）市场清单
├── .agents/plugins/marketplace.json   # Codex / Cursor / Copilot 市场清单
├── marketplace.json                   # ZCode 根市场清单
├── packages/                          # 唯一手写源（每个插件一个独立目录）
│   ├── eng-system/                    # v1.1.0：8 技能 + 16 模板 + logos + 7 宿主适配
│   │   ├── VERSION
│   │   ├── CHANGELOG.md
│   │   ├── README.md / README_EN.md
│   │   ├── skills/
│   │   ├── templates/
│   │   ├── logos/
│   │   └── adapters/
│   ├── brand-kit-maker/               # v0.2.0：品牌套件技能 + 模板 + Python/PS7 双脚本 + 字体 + 案例 + logos + 3 宿主适配
│   │   ├── VERSION
│   │   ├── README.md / README_EN.md
│   │   ├── skills/
│   │   ├── templates/
│   │   ├── scripts/
│   │   ├── assets/
│   │   ├── examples/
│   │   └── adapters/
│   └── formal-doc-studio/             # v0.3.0：1 技能 + 3 诊断/脚手架/DOM门禁脚本 + 4 模板 + logos + 7 宿主适配
│       ├── VERSION
│       ├── CHANGELOG.md
│       ├── README.md / README_EN.md
│       ├── skills/
│       ├── templates/
│       ├── logos/
│       └── adapters/
├── plugins/                           # 构建产物（入库，由 scripts/build.sh 生成，勿手改）
│   ├── eng-system/{agent-plugins,antigravity,claude,minimax,qoder,zcode,dsh}/
│   ├── brand-kit-maker/{agent-plugins,claude}/
│   └── formal-doc-studio/{agent-plugins,antigravity,claude,minimax,qoder,zcode,dsh}/
└── scripts/
    └── build.sh                       # 全量自检 + 多插件构建脚本
```

### 设计原则

1. **内容只有一份**：所有手写技能、模板、脚本、素材只维护在 `packages/<plugin>/` 下；`plugins/` 全部由 `./scripts/build.sh` 生成，且产物 README 顶部带「构建产物勿手改」横幅。
2. **内容与适配分离**：每个插件的 `adapters/<host>/` 只放对应宿主的清单与薄适配壳，不放技能正文或模板。
3. **按插件独立版本**：每个插件维护自己的 `packages/<plugin>/VERSION`，构建脚本自动校验所有适配清单与市场条目版本一致。

---

## 本地校验与构建

```bash
# 仅跑内容、规范与清单一致性自检
./scripts/build.sh check

# 自检并全量构建 plugins/<plugin>/<host>/（本机装有 agy 时自动跑 agy plugin validate --strict）
./scripts/build.sh
```

新增插件与贡献细则请先阅读 [AGENTS.md](AGENTS.md)。

---

License: [MIT](LICENSE)（各插件随附第三方字体等素材保留其原有开源协议，如 `brand-kit-maker` 附带字体的 [OFL](packages/brand-kit-maker/assets/fonts/OFL.txt)）。
