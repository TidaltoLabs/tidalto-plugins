> ⚠️ **本目录是构建产物**（由 `scripts/build.sh` 从 `packages/eng-system/` 生成）。
> 请勿直接修改；改动请改源文件后重新构建。

<div align="center">

<img src="logos/logo-256.png" alt="eng-system logo" width="128" height="128" />

# eng-system

**闭环工程体系技能组 · 确定性规格 × 可机验负反馈 × 异步并发托管**

[![Version](https://img.shields.io/badge/version-v1.1.0-0EA5E9)](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/eng-system/VERSION)
[![Agent Plugins](https://img.shields.io/badge/Agent_Plugins-1.0.0-334155)](https://agent-plugins.org/schemas/1.0.0/plugin.schema.json)
[![Antigravity Plugin](https://img.shields.io/badge/Antigravity_Plugin-v1-334155)](https://antigravity.google/schemas/v1/plugin.json)
[![Bundle](https://img.shields.io/badge/skills-8_%7C_templates_16-10B981)](#技能一览)
[![License: MIT](https://img.shields.io/badge/license-MIT-64748B)](LICENSE)

简体中文 · [English](README_EN.md) &nbsp;|&nbsp; [安装](#安装) · [技能一览](#技能一览) · [怎么用](#怎么用) · [变更记录](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/eng-system/CHANGELOG.md)

</div>

---

一套面向 AI Agent 时代的可复用**闭环工程体系**技能组：8 个 Agent Skills，将「确定性规格底座（骨架 / 调研 / 决策 / 架构 / 设定点里程碑）」与「双传感器负反馈层（可机验 `eng-eval` + 静态自愈 `eng-audit`）」及「并发异步托管协议（`eng-system`）」结合成可自主收敛的工程闭环。内容只有一份，构建到 Claude Code、Codex CLI、ZCode、Cursor / Copilot、Antigravity、DSH、Qoder、MiniMax Code 等多类宿主。

> 它不是重型瀑布文档模板，而是**闭环控制系统约束**——人类定义设定点与熔断边界，Agent 依靠机验 Eval 负反馈自主收敛至终态一致。

---

## 为什么需要它

AI 时代的工程项目通常死于四件事：

1. **没有真实验证传感器**——只看行覆盖率或主观宣称「已通过」，Agent 用 Mock 刷绿测试，真实链路照样崩溃
2. **开环微操或并发冲突**——要么靠人肉步步审批卡死吞吐，要么多 Agent 并发抢写 `ROADMAP` 与全局编号导致高冲突
3. **结论漂移与上下文膨胀**——同一件事多处打架，或 `AGENTS.md` / `ROADMAP.md` 无限膨胀毒化每次会话前缀
4. **历史与止损失明**——决策只存在对话里，没有放弃代价与止损条件（Kill Criteria），项目在低价值方向上无限死磕

8 个技能正面对应这四个死法：「无传感器」由 `eng-eval` 的 L1–L4 真实度分级、独立 Verifier 与 4 条熔断器来治；「并发与开环」由 `eng-system` 的 Worktree/Shard 写权隔离与单点整合收口来治；「漂移与膨胀」由 `eng-architecture` 约束表、`eng-bootstrap` 冷热归档与 `eng-audit` 机械自愈来治；「历史与止损」由 `eng-decision`（含 Kill Criteria）与 `eng-research` 四档取证及推翻回写来治。

---

## 技能一览

| 技能 | 解决什么 | 核心产物 / 机制 |
|---|---|---|
| `eng-system` | **总控与托管编排**：路由、探索期轻量锁、并发 Shard 写权、冷热归档、熔断升级与单点发版 | 总控协议与发版/交接（不产长文档） |
| `eng-bootstrap` | 建骨架（冷启动 / 调研先行 / 补建迁移），控热文档体积上限 | 精简顶层热骨架（`AGENTS` ≤200 行）+ `docs/archive/` |
| `eng-research` | 事实取证（而非资料汇编），并将 `[待确认]` 对接 Eval 探针 | 四档标注 + 五类谬误 + **推翻 fan-out 回写清单** |
| `eng-decision` | 高代价取舍留痕、业务/技术止损线与推翻取代 | ADR 六段（含 **Kill Criteria**）+ `superseded` |
| `eng-architecture` | 固化客观/工程约束 `C<N>` 与契约，对接 Eval 回归守卫；`full` 档大型/模糊跨模块需求提供可选 `RFC-<NNNN>` 提案模式 | 约束表（客观/工程 + 机验守卫）+ 追加校准节 + 可选 RFC 模板（衔接/迁移/回滚） |
| `eng-milestone` | 切分可机验、可并发的设定点与独占写权边界 | 七段设定点结构 + 并发 Shard + 内嵌 Eval 契约 |
| `eng-eval` | **可机验负反馈传感器**：反 Mock 自嗨、独立验真、防退化与熔断 | L1–L4 真实度分级 + Generator ≠ Verifier + `eval-gate.sh` |
| `eng-audit` | 静态一致性与热文档体积审计 | **机械六项自愈闭环** + 逻辑四项两阶段人工裁决 |

每个技能遵循同一写作纪律：一句话定位、可判真伪的判据、反模式表与自检清单；附带 4 个**可选机械脚本**（`eval-gate.sh` / `mechanical-check.sh` / `number-inventory.sh` / `keyword-residue.sh`，POSIX bash、零网络依赖，正文均含等价手工手法）。写作与贡献规约见仓库根 [AGENTS.md](../../AGENTS.md)。

---

## 怎么用

### 两条合法路径（不是一条）

| 路径 | 适用 | 顺序 |
|---|---|---|
| **骨架先行** | 范围清楚、技术栈确定 | `bootstrap` → `milestone` → `eval` 闭环 → `audit` |
| **调研先行** | 范围不确定 / 可行性未知 | 最小目录 → `research` ×N → `decision` → `architecture` → `bootstrap`（定稿）→ `milestone` → `eval` |

判据：**答不上「明确不做什么」和「技术栈约束」时，走调研先行。**

### 探索期轻量锁与规模分档（反过度工程）

| 阶段 / 规模 | 必做 | 禁止 / 可跳过 |
|---|---|---|
| **探索验证期（尚无外部用户/商业闭环）** | 最小目标 + 1–3 条真实 `eng-eval` + 止损条件 | ❌ **锁定轻量档**：禁止提前拆多仓与铺开全套重体系 |
| 一次性脚本 / 单文件 | 一行决策 + 1 条真实运行验证命令 | 骨架、里程碑、audit |
| 小工具（≤3 里程碑） | 精简骨架 + `M<NN>` 设定点与 Eval 契约 | 独立架构规格（单模块时）、audit 冻结 |
| 长期维护 / 多 Agent 并发体系 | 完整 8 个技能（按需触发；大型/模糊跨模块变更推荐可选 `docs/rfcs/RFC-<NNNN>`） | — |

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

> **更新机制因宿主而异**：Claude Code / ZCode / Codex / DSH 均统一按 SemVer 版本号更新（随 `packages/eng-system/VERSION` 升号），Qoder 本地 ZIP 安装需在新版本构建后重新导入，MiniMax Code 本地副本同理需重新复制（官方市场上架后随 SemVer 自动更新）；Antigravity 的 GitHub URL 安装为一次性 clone 落盘，不会自动检查远端更新，升级需重新执行一次 `agy plugin install`（覆盖安装，保留启用/禁用状态）；DSH 市场收录前用 git 安装请固定 commit 或分支。

### Qoder（本地 ZIP 导入 / 发布中心提审）

Qoder 公开市场采用**发布中心审核制**，不读取 GitHub 仓库的市场清单，因此不走「添加插件市场」路径，而是使用构建产物安装或提审：

1. **获取 ZIP**：运行 `./scripts/build.sh` 后，`plugins/eng-system/` 下会生成 `eng-system-<version>-qoder.zip`——顶层直接包含 `.qoder-plugin/plugin.json` 与 `skills/`、`templates/` 等组件目录（由 Python 标准库确定性打包，无需外部 `zip` 命令）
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

适合只想用技能、不想装插件的场景（在 `tidalto-plugins` 仓库根执行）：

```bash
# 技能
mkdir -p ~/.agents/skills
cp -R plugins/eng-system/dsh/skills/* ~/.agents/skills/

# 模板必须放到技能目录的上两级，否则 ../../templates 解析失败
mkdir -p ~/.agents/templates
cp -R packages/eng-system/templates/* ~/.agents/templates/
```

> 同一份 `~/.agents/skills/` 会被 **Codex / Cursor / Copilot / Gemini CLI / DSH** 读取。

---

## 目录结构（多插件仓内）

```text
tidalto-plugins/
├── packages/eng-system/         # 唯一手写源
│   ├── README.md / README_EN.md
│   ├── CHANGELOG.md
│   ├── VERSION                  # 版本号单一来源（v1.1.0）
│   ├── skills/                  # 8 个技能 + 4 个可选机械脚本
│   │   ├── eng-system/SKILL.md
│   │   ├── eng-bootstrap/       # + scripts/number-inventory.sh
│   │   ├── eng-research/        # + scripts/keyword-residue.sh
│   │   ├── eng-decision/SKILL.md
│   │   ├── eng-architecture/SKILL.md
│   │   ├── eng-milestone/SKILL.md
│   │   ├── eng-eval/            # + scripts/eval-gate.sh
│   │   └── eng-audit/           # + scripts/mechanical-check.sh
│   ├── templates/               # 14 份脚手架模板（含 eval-spec.md.tpl）
│   ├── logos/                   # logo.svg + 512/256/128 PNG
│   └── adapters/                # 7 个宿主的清单与薄适配壳
├── plugins/eng-system/          # 构建产物（由 scripts/build.sh 生成，勿手改）
│   ├── {agent-plugins,antigravity,claude,dsh,minimax,qoder,zcode}/
│   ├── eng-system-<version>-minimax.zip
│   └── eng-system-<version>-qoder.zip
└── scripts/build.sh             # 全量自检 + 构建脚本
```

**设计原则：内容只有一份（`packages/eng-system/skills/` + `templates/`），适配层只放清单。**

`plugins/eng-system/` 下每个宿主一个完整插件根，而不是共用一份。原因：若同一目录同时存在根 `plugin.json` 与 `.claude-plugin/plugin.json`，Codex/Copilot 会把根清单当 Agent Plugins 解释，忽略 Claude 专属组件。内容仍然只有一份——产物全部由 `scripts/build.sh` 生成，且产物 README 顶部带「生成物勿手改」横幅。

---

## 设计取舍

| 取舍 | 原因 |
|---|---|
| 模板外置而非内联 | 模板体积大、会随项目演进；外置便于单点修改。代价：依赖相对路径可解析 |
| 独立 `eng-eval`（共 8 技能） | 动态真实验证与里程碑规划、静态文档审计触发正交，可独立复用；双载体挂载（常规内嵌 `M<NN>`、长期套件落 `evals/`）避免多余文档目录 |
| 覆盖率降级、以 L2+ Eval 为主门禁 | 行覆盖率极易被 Mock 刷绿；真实依赖集成与故障注入才是可靠负反馈传感器 |
| 机械审计自愈、逻辑审计两阶段 | 机械错误有确定正解，自动闭环降摩擦；逻辑矛盾须人类拍板保追溯 |
| 并行 Worker 禁写中心索引 | 防止多 Worktree 抢写 `ROADMAP` / `CHANGELOG` 与自增号；统一由单点整合落号 |
| 热文档体积软上限 + 冷归档 | 避免顶层文件无限膨胀毒化 Agent 会话上下文前缀 |
| 一套内容、多份清单 | 技能层是通用标准，市场清单层各家方言，无法合并 |

---

## 这套体系从哪来

从真实长期工程与多 Harness 实战迭代而来：v0.1–v0.3 完成了静态确定性文档与多宿主打包沉淀；v1.0.0 依据闭环控制论与 Agentic 并发工程实操彻底升级，补齐机验 Eval 负反馈、独立 Verifier、并发 Shard 托管与冷热上下文治理。

---

当前版本 **v1.1.0**（单一来源：[VERSION](VERSION)）· 变更历史与迁移指南见 [CHANGELOG.md](CHANGELOG.md) · License: MIT
