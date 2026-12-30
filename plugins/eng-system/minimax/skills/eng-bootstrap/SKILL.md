---
name: eng-bootstrap
description: 建立、补建或原地升档闭环工程骨架（精简 AGENTS.md、热 ROADMAP.md、CHANGELOG、docs 目录与冷热归档），钉死能力边界、版本节奏、探索期轻量锁与机验 Eval 基准。适用于新项目起步、存量收敛或轻量档升档；不用于改单个普通文档。触发词：搭骨架、新项目规划、初始化规范、写 AGENTS、写 ROADMAP、轻量档升档、探索期轻量、存量项目补规范、bootstrap。
---

# eng-bootstrap · 闭环工程骨架

一次性钉死四件事：**不做什么**、**用什么机验 Eval 证明做对了**、**版本号怎么涨**、**如何防止文档膨胀污染上下文**。

> 模板：`../../templates/`（`AGENTS` / `ROADMAP` / `CHANGELOG` / `README` / `gitignore`）。本技能目录的上两级即模板根；宿主提供插件根路径变量时优先使用。

---

## 一、先选入口与档位（四种入口）

| 入口 | 适用 | 第一步 |
|---|---|---|
| **A 冷启动** | 全新项目，范围已清楚 | §三 四项设定点确认 → §四 生成骨架 |
| **B 调研先行** | 范围不确定 / 可行性未知 | §二 建最小目录 → `eng-research` ×N → 回来定稿 |
| **C 补建/迁移** | 存量已有散乱文档 | §五 盘点编号 → 迁移归类 → `eng-audit` |
| **D 轻量档升档** | 从 `tier: exploration` 达标升级至 `tool`/`full` | §六 核对升档判据 → 保留既有文件原地增量补齐 |

**两条前置判据**：
1. 答不上「明确不做什么」和「技术栈约束」→ **必须走 B（调研先行）**，禁止先写死 `AGENTS.md`。
2. 处于**探索验证期（尚无真实外部用户或业务闭环）** → 默认锁定 **`tier: exploration` 轻量骨架**：仅建 `AGENTS.md`（标注 `tier: exploration`、Kill Criteria 与升档线）+ 精简 `README.md`（**不硬链不存在的 `ROADMAP`/`CHANGELOG` 和五目录**）+ 最小 `evals/` 探针，**禁止提前铺开五目录与完整 M01–M09**。

---

## 二、入口 B · 最小目录

骨架定稿前只建三处：

```text
<project>/
├── docs/research/     # 调研报告（NN-slug，从 01 起）
├── docs/decisions/    # 高代价取舍与止损条件
└── _refs/             # 外部参考源码快照（gitignore）
```

调研跑通、可行性与边界清晰后，再回到入口 A 定稿骨架。

---

## 三、入口 A · 四项设定点必问（不可代填）

| # | 必问 | 为什么不能猜 |
|---|---|---|
| 1 | **能力边界与止损线**：明确**不做**什么（探索期须附 Kill Criteria） | 「不做什么」是唯一有效的防蔓延手段 |
| 2 | **规模档位**：`exploration` / `tool` / `full` | 决定目录结构、是否启用并发 Shard 与冷热归档 |
| 3 | **机验 Eval 基准**：核心链路怎么用真实运行验证（L2–L4 命令与环境） | 没有可机验传感器，闭环必然退化成 Mock 自嗨 |
| 4 | **版本节奏**：单线推进还是多里程碑并发（决定 `y` 位绑里程碑还是发布批次） | 决定 ROADMAP 结构，并防止并行发版 SemVer 倒挂 |

默认值提案（能力边界与真实 Eval 方式不可代填）：

```text
能力边界：由用户定（不可代填）
规模档位：exploration 或 tool（满足升档判据后再走入口 D 升 full）
机验 Eval：L1 单测 + 至少 1 条真实依赖 L2/L3 端到端命令（覆盖率仅作辅助观察）
版本节奏：单线推进 y 绑里程碑（M01 → 0.1.z）；启用多里程碑并发时强制 y 绑发布批次
```

---

## 四、入口 A · 生成骨架（含冷热分层）

### 4.1 完整体系目录结构（`exploration` / `tool` 按档裁剪）

```text
<project>/
├── README.md            # 定位、快速启动与导览
├── AGENTS.md            # 热规约（唯一权威，含 tier 声明，软上限 ≤200 行）
├── ROADMAP.md           # 热路线图（活跃里程碑、并行批次与生效决策，≤250 行）
├── CHANGELOG.md         # 热变更记录（Unreleased + 近期版本，≤400 行）
├── .gitignore           # 见 templates/gitignore.tpl
├── evals/               # 可选：跨里程碑持续复用的机验 Eval 套件（E<N>-slug）
├── docs/
│   ├── architecture/    # A<N>-slug（跨模块约束 C<N> 与契约）
│   ├── rfcs/            # 可选（full 档按需启用，不初始化空目录）：RFC-<NNNN>-slug
│   ├── research/        # NN-slug（四档取证）
│   ├── milestones/      # M<NN>-slug（设定点、写权 Shard 与 eval-manifest）
│   ├── decisions/       # D<N>-slug（高代价 ADR 与止损条件）
│   ├── reviews/         # R<N>-slug（逻辑审查与冻结记录）
│   └── archive/         # 冷归档（历史 ROADMAP 摘要 / 早期 CHANGELOG）
└── _refs/               # 外部参考源码快照（gitignore）
```

**单源与冷热规则**：
- 五个 `docs/` 活跃子目录各司其职，不建 `misc/` / `notes/` / `tmp/`（并发分支暂存片段统一走 `.eng-pending/`，合入即清理）。
- `AGENTS.md` 只写不可违背公理、技术栈硬约束、双节点门禁、机验 Eval 基准与目录契约；**不写**“单函数 ≤80 行”“任何三方依赖必写 ADR”这类过细微操，控在 **≤200 行**内。
- 各目录索引模板：`research-index.md.tpl` / `milestones-index.md.tpl` / `architecture-index.md.tpl`（`frontmatter` 统一 `type: index`）。

### 4.2 顶层文件职责边界

| 文件 | 只写什么 | **不写**什么 |
|---|---|---|
| `README.md` | 定位、启动运行方式、导览入口 | 设计公理（在 `AGENTS.md`）、里程碑细表 |
| `AGENTS.md` | `tier`、公理、栈约束、版本规则、闭环门禁与 Eval 基准、明确不做 | 进度流水账、过细编码风格微操 |
| `ROADMAP.md` | 活跃里程碑 ↔ 版本/批次映射（唯一权威）、生效决策索引 | 设计论证、已归档历史细账 |
| `CHANGELOG.md` | 用户可感知的变化 | 内部重构、注释、纯测试整理 |

### 4.3 版本号规则（x.y.z，防并行倒挂）

```text
x — 主版本：破坏既有用户数据或对外契约时递增；x=1 表示首个对外交付基线
y — 单线项目绑里程碑（M01 → 0.1.z）；启用多里程碑并发时强制绑「发布批次」（单调递增，防 M02 先发 v0.2.0 致 M01 倒挂）
z — 里程碑/批次内增量迭代
```

三条铁律：① 通过独立 Verifier 防篡改机验后打 `.0`；② 同阶段修补走 `.1`、`.2`… 不得跨 `y`；③ 跨阶段由单点整合统一同步 `ROADMAP.md` 与 `CHANGELOG.md`。

### 4.4 闭环验收门禁（写进 `AGENTS.md`）

```text
[ ] 设定点、非目标与 base_commit 已锁定，受影响客观约束 C<N> 已映射为 Eval 断言
[ ] 机验 Eval 全绿（涉及 IO/外部依赖必须含 L2+ 真实验证，禁止纯 Mock 冒充）
[ ] 独立 Verifier 已完成防篡改 Diff 审计并落盘命令、退出码与实测输出
[ ] eng-audit 机械校验归零，热文档未超软上限
[ ] .eng-pending/ 已由单点整合消费清理，ROADMAP / CHANGELOG / 版本号已同步
```

---

## 五、入口 C · 存量补建/迁移

存量项目**禁止直接套冷启动**，否则必撞号、必双权威：

1. **先盘点编号与机械现状**：运行 `bash <技能目录>/scripts/number-inventory.sh [项目根或docs目录]`（脚本已兼容项目根并联合扫描 `docs/archive/`；无脚本环境手工 `find docs evals -maxdepth 2 -type f -name '*.md' 2>/dev/null | sort`），再跑 `eng-audit` 机械检查。
2. **确认映射表**：列出「旧文件 → 目标目录」映射，确认每类新号起点。
3. **移动而非复制**：归类到对应子目录并补齐 `frontmatter`；历史冗余归档至 `docs/archive/` 且保留原前缀。
4. **回归验证**：重跑 `eng-audit` 机械校验归零后再更新 `AGENTS.md` 与 `ROADMAP.md`。

---

## 六、入口 D · 探索期轻量档原地升档

当项目满足 `eng-system §4.2` **升档判据（任二达标）**时，走原地增量升档（**禁止覆写已有核心资产**）：

1. **保留原位资产**：保留既有 `AGENTS.md` 中的设计公理与技术栈约束、保留已有 `evals/` 探针与代码；
2. **更新档位声明**：将 `AGENTS.md` 的 `tier` 由 `exploration` 升为 `tool` 或 `full`，补齐双节点门禁与冷热目录段；
3. **增量补建顶层与目录**：仅补建尚不存在的 `ROADMAP.md`、`CHANGELOG.md` 与所需 `docs/` 子目录，更新 `README.md` 导览链接；
4. **基线核验**：运行 `number-inventory.sh .`（自动兼容无 `docs/` 或已有 `evals/` 状态）与 `mechanical-check.sh .` 确认退出码 `0`。

---

## 七、反模式

| 反模式 | 后果 | 正确做法 |
|---|---|---|
| 探索期就搭满 5 目录 + 9 个里程碑 | 工程仪式吃光验证窗口 | 锁定 `exploration` 档，达标后再走入口 D 升档 |
| 轻量期套用完整 `README.md.tpl` | 满屏 `[[ROADMAP]]` 死链，首日审计报错 | 轻量期裁剪无效链接，升档时再补齐 |
| `AGENTS.md` 塞进几十条风格微操 | 文件超 200 行污染每次上下文 | 控在 ≤200 行，风格交给 Formatter/Linter 机验 |
| 门禁只写行覆盖率百分比 | Agent 用 Mock 刷绿，真实链路崩溃 | 门禁以 `eng-eval` L2–L4 真实验证为主 |
| 存量迁移用复制而非移动 | 出现两份权威，后续全漂 | 预检编号后直接移动并回归机械校验 |

---

## 八、自检

```text
[ ] 已选定正确入口（A/B/C/D）并在 AGENTS.md 声明 tier 档位
[ ] AGENTS.md 精炼（≤200 行），含明确不做的事、闭环熔断与机验 Eval 基准
[ ] 目录命名统一为 A<N> / M<NN> / D<N> / R<N> / E<N> / NN（full 档按需可选 RFC-<NNNN>），含 reviews/ 与 archive/ 约定
[ ] 并发项目已明确 y 位绑发布批次（或排队发版），无版本号倒挂隐患
[ ] 顶层文件职责无重叠，探索期 README 无指向未建文件的死链
[ ] 已运行 mechanical-check.sh（及入口 C/D 的 number-inventory.sh）实测退出码 0
```

---

## 九、下一步

- 骨架定稿 / 升档完毕 → `eng-milestone` 切分首个里程碑设定点与 Eval 契约
- 边界仍未想清 → 回入口 B，先用 `eng-research` 取证
- 需建跨里程碑回归套件或探索期最小探针 → `eng-eval`
- 存量迁移完毕 → `eng-audit` 做一致性校对
