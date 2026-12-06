> ⚠️ **本目录是构建产物**（由 `scripts/build.sh` 从 `packages/eng-system/` 生成）。
> 请勿直接修改；改动请改源文件后重新构建。

<div align="center">

<img src="logos/logo-256.png" alt="eng-system logo" width="128" height="128" />

# eng-system

**工程文档体系技能组 · 把流程固化成可判真伪的门禁**

[![Version](https://img.shields.io/badge/version-v0.3.6-0EA5E9)](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/eng-system/VERSION)
[![Agent Plugins](https://img.shields.io/badge/Agent_Plugins-1.0.0-334155)](https://agent-plugins.org/schemas/1.0.0/plugin.schema.json)
[![Antigravity Plugin](https://img.shields.io/badge/Antigravity_Plugin-v1-334155)](https://antigravity.google/schemas/v1/plugin.json)
[![Bundle](https://img.shields.io/badge/skills-7_%7C_templates_13-10B981)](#技能一览)
[![License: MIT](https://img.shields.io/badge/license-MIT-64748B)](LICENSE)

简体中文 · [English](README_EN.md) &nbsp;|&nbsp; [安装](#安装) · [技能一览](#技能一览) · [怎么用](#怎么用) · [变更记录](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/eng-system/CHANGELOG.md)

</div>

---

一套可跨项目复用的**工程文档体系**技能组：7 个 Agent Skills，把「接手 / 骨架 / 调研 / 决策 / 架构 / 里程碑 / 审查」固化成带门禁的流程约束。内容只有一份，构建到 Claude Code、Codex CLI、ZCode、Cursor / Copilot、Antigravity、DSH、Qoder、MiniMax Code 等多类宿主。

> 它不是项目管理模板，而是**流程约束**——解决的是"文档写了但没人守"的问题。

---

## 为什么需要它

项目文档通常死于三件事：

1. **没有门禁**——「调研做完再开工」只是口号，实际是边写边改
2. **结论会漂**——同一件事在多份文档里有多种说法，没人知道哪个是最新
3. **历史会丢**——决策只存在对话里，上下文一压缩就没了

模板救不了这三件事：模板只回答「文档长什么样」，不回答「什么时候必须写、写得不合格会怎样」。这套技能的做法是把流程固化成**可判真伪的判据**——每个技能都定义「什么算合格」「什么不能通过」，并配套反模式表与可勾选的自检清单。

7 个技能正对着这三个死法：「历史会丢」由 `eng-decision` 的留痕与 superseded 机制、`eng-research` 的多轮修订留痕来治；「结论会漂」由 `eng-architecture` 的约束固化与校准节、`eng-audit` 的全库校对来治；「没有门禁」由 `eng-bootstrap` 的验收门禁、`eng-milestone` 的开工/通过判据来治。`eng-system` 总入口负责判断当前该用哪个。

---

## 技能一览

| 技能 | 解决什么 | 核心产物 |
|---|---|---|
| `eng-system` | **总入口**：接手导览、阶段判断、轻量分档、执行闭环、发版、交接 | 路由（不产出文档） |
| `eng-bootstrap` | 建骨架（三种入口：冷启动 / 调研先行 / 补建迁移） | 五个顶层文件 + docs 五目录 |
| `eng-research` | 调研怎么写才算合格（而非资料汇编） | 四档标注 + 五类谬误 + **推翻回写清单** |
| `eng-decision` | 决策怎么记、何时独立成文、推翻后怎么留痕 | 六段结构 + superseded 机制 |
| `eng-architecture` | 把结论固化成可被引用的约束与接口 | 约束表（客观/工程）+ 校准节 |
| `eng-milestone` | 里程碑怎么切、什么算能开工、什么算通过 | 九段结构 + **阶段分档门禁** |
| `eng-audit` | 文档变多后的一致性校对 | 机械五项 + 逻辑四项 + **审查/修复两阶段** |

每个技能的正文遵循同一套写法：一句话说明解决什么问题、可判真伪的判据、反模式表（错法 + 后果 + 正确做法）、可勾选的自检清单。部分技能附**可选机械化脚本**（bash + POSIX 工具、无网络；正文含等价人工手法，无脚本环境技能完整可用）。写作与贡献规约见 [AGENTS.md](AGENTS.md)。

---

## 怎么用

### 两条合法路径（不是一条）

| 路径 | 适用 | 顺序 |
|---|---|---|
| **骨架先行** | 范围清楚、技术栈确定 | `bootstrap` → `milestone` → `research` → `audit` |
| **调研先行** | 范围不确定 / 可行性未知 | 最小目录 → `research` ×N → `decision` → `architecture` → `bootstrap`（定稿）→ `milestone` |

判据：**答不上「明确不做什么」和「技术栈约束」时，走调研先行。**

### 轻量分档（不要对小事用重流程）

| 规模 | 必做 | 可跳过 |
|---|---|---|
| 一次性脚本 / 单文件 | `decision` 记一行 + 调研带标注 | 骨架、里程碑、audit |
| 小工具（≤3 里程碑） | 简化骨架 + 里程碑九段（数据模型/故障注入可标 N/A） | audit 冻结、架构规格 |
| 完整体系（≥4 里程碑 / 长期维护） | 全部 7 个技能 | — |

### 每个技能都可以单独触发

不必为了用一个技能而装下整套流程。只用 `eng-research` 也成立——产物就是一份带四档标注的 md，不需要建五个 docs 子目录。「不知道从哪开始」时，从总入口 `eng-system` 进入，由它判断当前阶段该做什么。

---

## 安装

### 作为市场源安装

本插件收录在 **TidaltoLabs/tidalto-plugins** 官方插件市场中。各工具只需识别市场仓库地址即可安装。

| 工具 | 市场清单 | 安装方式 |
|---|---|---|
| **Claude Code** | `.claude-plugin/marketplace.json` | `claude plugin marketplace add TidaltoLabs/tidalto-plugins` → `claude plugin install eng-system@tidalto-plugins`（会话内用 `/plugin ...` 同样可用） |
| **Codex CLI** | `.agents/plugins/marketplace.json` | `codex plugin marketplace add TidaltoLabs/tidalto-plugins` → `codex plugin add eng-system@tidalto-plugins` |
| **ZCode** | `.claude-plugin/marketplace.json`（优先）与根 `marketplace.json` | 插件市场 → 添加 → 添加插件市场 → 填 `TidaltoLabs/tidalto-plugins`（**仅 UI 入口，无 CLI**） |
| **Qoder** | 无（发布中心审核制，不读取 GitHub 市场清单） | 本地导入构建产出的 `plugins/eng-system/eng-system-<version>-qoder.zip`（顶层含 `.qoder-plugin/plugin.json`）；公开市场上架后可直接搜索 `eng-system` 安装 |
| **MiniMax Code** | `.agents/plugins/marketplace.json`（「添加插件市场」入口读取）；官方市场经飞书投稿审核 | 「从 Git 仓库导入」须指向产物子目录 `.../tree/main/plugins/eng-system/minimax`（填仓库根会失败）；也可复制 `plugins/eng-system/minimax/` 到 `~/.minimax/plugins/eng-system/`；官方市场上架后可在插件市场搜索 `eng-system` 安装 |
| **Cursor / Copilot** | 同 Codex（Agent Plugins 1.0） | 插件面板添加 `TidaltoLabs/tidalto-plugins` |
| **Antigravity** | 暂未上架市场 | CLI 从 GitHub 子目录安装：`agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/antigravity`（安装后 App / IDE 自动同步；也可复制 `plugins/eng-system/antigravity/` 到 `~/.gemini/config/plugins/eng-system/` 或业务项目 `.agents/plugins/eng-system/`） |
| **DSH** | 暂未上架市场 | bundle 安装：`dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/eng-system/dsh"`（或本地仓库路径）；零安装见 [adapters/dsh/README.md](adapters/dsh/README.md) |

> 各清单指向对应宿主目录：Claude → `plugins/eng-system/claude/`，Codex/Cursor/Copilot → `plugins/eng-system/agent-plugins/`，ZCode → `plugins/eng-system/zcode/`，Qoder → `plugins/eng-system/qoder/`（另附 `<version>-qoder.zip`），MiniMax Code → `plugins/eng-system/minimax/`（另附 `<version>-minimax.zip`）；Antigravity 直接指向 `plugins/eng-system/antigravity/`（**不要传仓库根 URL**，否则 `agy` 会触发 `plugins/` 批量扫描）。

> **更新机制因宿主而异**：Claude Code / ZCode / Codex / DSH 均统一按 SemVer 版本号更新（随根 `VERSION` 升号），Qoder 本地 ZIP 安装需在新版本构建后重新导入，MiniMax Code 本地副本同理需重新复制（官方市场上架后随 SemVer 自动更新）；Antigravity 的 GitHub URL 安装为一次性 clone 落盘，不会自动检查远端更新，升级需重新执行一次 `agy plugin install`（覆盖安装，保留启用/禁用状态）；DSH 市场收录前用 git 安装请固定 commit 或分支。

### Qoder（本地 ZIP 导入 / 发布中心提审）

Qoder 公开市场采用**发布中心审核制**，不读取 GitHub 仓库的市场清单，因此不走「添加插件市场」路径，而是使用构建产物安装或提审：

1. **获取 ZIP**：运行 `./scripts/build.sh` 后，`plugins/eng-system/` 下会生成 `eng-system-<version>-qoder.zip`——顶层直接包含 `.qoder-plugin/plugin.json` 与 `skills/`、`templates/` 等组件目录（需本机有 `zip` 命令；缺失时构建会提示并跳过打包）
2. **本地安装**：将 ZIP 作为本地插件导入 Qoder，安装到用户级插件缓存（默认 `~/.qoder/plugins/cache/local/eng-system/<version>/`；Qoder CN 为 `~/.qoder-cn/plugins/cache/local/...`）
3. **生效验证**：重启 Qoder（或先在插件列表确认版本），新开会话用触发语验证——如「这个项目该从哪看起」命中 `eng-system`，「帮我拆里程碑」命中 `eng-milestone`
4. **升级**：新版本构建后重新导入同名 ZIP，新旧版本按版本目录并存并启用新版本
5. **上架**：把同一份 ZIP 连同图标、展示信息与自测报告提交 Qoder 发布中心审核；通过后可直接在 Qoder 插件市场搜索 `eng-system` 安装

### MiniMax Code（三条安装路径）

MiniMax Code 客户端有三种接入方式，**填的位置不同、客户端读到的文件也不同**——填错位置就会出现「发现不了插件」：

| 路径 | 填什么 | 客户端实际读取 |
|---|---|---|
| **添加插件市场** | `TidaltoLabs/tidalto-plugins` | 仓库根的 `.agents/plugins/marketplace.json`，再按清单里每个条目的 `source` 解析插件包 |
| **从 Git 仓库导入** | `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/minimax` | 该**子目录**作为插件包根，读包根的 `.minimax-plugin/plugin.json` |
| **本地复制** | `plugins/eng-system/minimax/` → `~/.minimax/plugins/eng-system/` | 数据目录下的 `plugins` 源，Desktop 自动重扫 |

> ⚠️ **「从 Git 仓库导入」不能填仓库根地址**：本仓库是多插件市场仓库，根目录只有市场清单、没有插件清单，客户端会直接报「找不到插件清单」。该入口必须指向**单个插件的产物目录**。
>
> 客户端只识别三类包格式：包根 `plugin.json`（Agent Plugins 1.0）、`.minimax-plugin/plugin.json`（MiniMax 官方格式）、`.claude-plugin/plugin.json` 与 `.codex-plugin/plugin.json`（兼容格式）。因此本仓库可被 MiniMax Code 导入的产物有且只有三个：

| 产物目录 | 客户端识别为 | 导入地址 |
|---|---|---|
| `plugins/eng-system/minimax/` | MiniMax Plugin（官方格式，推荐） | `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/minimax` |
| `plugins/eng-system/agent-plugins/` | Agent Plugins 1.0 | `.../tree/main/plugins/eng-system/agent-plugins` |
| `plugins/eng-system/claude/` | 兼容格式（Claude Code 形态） | `.../tree/main/plugins/eng-system/claude` |

> `qoder/`、`zcode/`、`antigravity/`、`dsh/` 是其他宿主的私有包格式，MiniMax Code 无法识别，不要拿它们的地址去导入。

1. **构建产物**：运行 `./scripts/build.sh` 后得到 `plugins/eng-system/minimax/`（官方包，根含 `.minimax-plugin/plugin.json` 与 `icon.png`）与 `plugins/eng-system/eng-system-<version>-minimax.zip`（投稿用，ZIP 顶层直接是 `.minimax-plugin/`）
2. **生效验证**：新开会话用触发语验证——如「这个项目该从哪看起」命中 `eng-system`，「帮我拆里程碑」命中 `eng-milestone`；运行时技能名形如 `eng-system:eng-audit`
3. **升级**：官方市场上架后随 SemVer 更新；「从 Git 仓库导入」按导入时的 commit 取快照，升级需重新导入；本地副本需在新版本构建后重新覆盖复制
4. **投稿上架**：把同一份 ZIP（或公开仓库的 `plugins/eng-system/minimax/` 子目录）提交到官方投稿表单，选区域 CN / US、启用端「桌面端」，填写展示名 `Engineering System`、分类 `Productivity` 与最多 3 条示例 query

> 官方包规范化与投稿清单见 [adapters/minimax/README.md](adapters/minimax/README.md)；包内 `*.sh` 统一降为 0644，技能正文以 `bash <脚本路径>` 显式调用。

### 零安装（不装插件）

适合只想用技能、不想装插件的场景：

```bash
# 技能
mkdir -p ~/.agents/skills
cp -R plugins/dsh/skills/* ~/.agents/skills/

# 模板必须放到技能目录的上两级，否则 ../../templates 解析失败
mkdir -p ~/.agents/templates
cp -R templates/* ~/.agents/templates/
```

> 同一份 `~/.agents/skills/` 会被 **Codex / Cursor / Copilot / Gemini CLI / DSH** 读取。

---

## 仓库结构

```
eng-system/
├── README.md
├── README_EN.md         # 英文版 README（产物双语源之一）
├── AGENTS.md            # 贡献者规约
├── CHANGELOG.md
├── LICENSE              # MIT
├── VERSION              # 版本号单一来源
├── skills/              # 唯一手写内容源（Agent Skills 格式，7 个技能 + 可选机械脚本）
│   ├── eng-system/SKILL.md        # 总入口：路由 / 接手 / 执行 / 发版 / 交接
│   ├── eng-bootstrap/SKILL.md
│   ├── eng-research/SKILL.md
│   ├── eng-decision/SKILL.md
│   ├── eng-architecture/SKILL.md
│   ├── eng-milestone/SKILL.md
│   └── eng-audit/SKILL.md
├── templates/           # 13 份脚手架模板（含 architecture / review / gitignore / 三份目录索引）
├── logos/               # 项目与插件图标素材（logo.svg + 512/256/128 透明底 PNG，供 README 与各宿主清单复用）
├── adapters/            # 各平台清单与适配（只放清单与适配层，不放内容）
│   ├── agent-plugins/plugin.json
│   ├── antigravity/plugin.json
│   ├── claude/.claude-plugin/plugin.json
│   ├── minimax/.minimax-plugin/plugin.json
│   ├── qoder/.qoder-plugin/plugin.json
│   ├── zcode/.zcode-plugin/plugin.json
│   └── dsh/             # DSH 适配：bundle 薄壳源 + 安装说明
│       ├── bundle/      # package.json + cordis.patch.yml + index.js（provider）
│       └── README.md
├── plugins/             # 构建产物（入库，供市场清单指向）
│   ├── agent-plugins/   # Codex / Cursor / Copilot
│   ├── antigravity/     # Google Antigravity（App / CLI / IDE）
│   ├── claude/
│   ├── zcode/
│   ├── minimax/         # MiniMax Code 插件根（构建生成）
│   ├── qoder/           # Qoder 插件根（构建生成）
│   ├── eng-system-<version>-minimax.zip  # MiniMax 官方市场投稿 ZIP（与各宿主目录平级）
│   ├── eng-system-<version>-qoder.zip    # Qoder 发布中心提审 ZIP（与各宿主目录平级）
│   └── dsh/             # 可安装 DSH bundle（eng-system-dsh）+ 零安装载荷
├── .claude-plugin/marketplace.json    # Claude 市场清单
├── .agents/plugins/marketplace.json   # Codex 市场清单
└── scripts/build.sh     # 生成 plugins/ + 自检
```

**设计原则：内容只有一份（`skills/` + `templates/`），适配层只放清单。**

`plugins/` 下每个宿主一个完整插件根，而不是共用一份。原因：若同一目录同时存在根 `plugin.json` 与 `.claude-plugin/plugin.json`，Codex/Copilot 会把根清单当 Agent Plugins 解释，忽略 Claude 专属组件。内容仍然只有一份——`plugins/` 全部由 `scripts/build.sh` 从 `skills/` + `templates/` 生成，产物 README 顶部带「生成物勿手改」横幅。

---

## 设计取舍

| 取舍 | 原因 |
|---|---|
| 模板外置而非内联 | 模板体积大、会随项目演进；外置便于单点修改。代价：依赖相对路径可解析 |
| 七个技能而非一个大技能 | 触发场景差异大；合并会导致 description 模糊、自动触发失准 |
| 不绑定具体语言/框架 | 这套约束与语言无关，绑定会限制复用 |
| 不含具体项目的结论文档 | 那是项目专属资产，不属于体系 |
| 覆盖率只在 AGENTS 写数字 | 数字分散多处必然漂移；其余文档一律写「以 AGENTS 为准」 |
| 审查与修复分两个阶段 | 边审边改会引入新矛盾，且无法区分原问题与新问题 |
| 一套内容、多份清单 | 技能层是通用标准，市场清单层各家方言，无法合并 |

---

## 这套体系从哪来

提炼自一个真实项目从零到"可开工"的全过程：9 轮调研、3 份架构规格、7 个里程碑、2 份决策记录、一次全库校对（发现 6 个阻断级 + 19 个建议级问题）。

技能里那些"反模式"和"实际踩过的坑"，都是真踩过的，不是想象中的。

---

当前版本 **v0.3.6**（单一来源：[VERSION](VERSION)）· 变更历史见 [CHANGELOG.md](CHANGELOG.md) · License: MIT
