---
name: eng-system
description: 闭环工程体系总控入口：判断阶段并路由至 7 个子技能，统筹探索期轻量锁、并发 Shard 暂存与单点收口、冷热归档、熔断升级、发版与交接。适用于接手仓库、单点合入、归档瘦身或发版；不用于局部改 bug。触发词：从哪看起、刚接手、单点收口、合入主线、归档历史文档、写 CHANGELOG、release、onboarding、熔断升级、工程体系。
---

# eng-system · 闭环工程总控入口

先回答两个问题：**现在处在哪个阶段？当前是否需要闭环托管？** 再路由到对应子技能。

> 本技能不产出长文档，只负责**总控路由、并发托管约定、冷热上下文治理与单点收口发版**。8 个技能均可按需单独触发，严禁把体系当成僵化串行瀑布。

---

## 一、闭环体系全景（v1.0）

核心控制论原则：**人类定义设定点（目标/约束/Eval 契约/熔断线），Agent 在隔离环境内依靠机验负反馈自主收敛，仅在熔断或高危副作用处升级人类。**

```mermaid
graph TD
    SYS["eng-system · 总控与托管编排<br/>路由 / 并发暂存与单点收口 / 冷热归档 / 熔断发版"]
    BOOT["eng-bootstrap · 骨架<br/>冷启动 / 调研先行 / 补建 / 轻量升档"]
    RES["eng-research · 调研<br/>四档取证 / 谬误检查 / 推翻回写"]
    DEC["eng-decision · 决策<br/>ADR六段+影响面 / 止损条件 / superseded"]
    ARCH["eng-architecture · 规格<br/>A规格 / C约束 / 追加校准"]
    MILE["eng-milestone · 设定点<br/>目标边界 / Shard写权 / base_commit / Eval挂载"]
    EVAL["eng-eval · 机验负反馈<br/>L1-L4真实验证 / 独立Verifier防篡改 / 熔断"]
    AUD["eng-audit · 静态审计<br/>机械自愈 / 逻辑人工裁决 / 体积告警"]

    SYS -->|阶段判断| BOOT
    SYS -->|边界未清，先取证| RES
    RES -->|高代价取舍| DEC
    DEC -->|固化约束与契约| ARCH
    ARCH -->|设定点与Shard切分| MILE
    MILE -->|挂接机验传感器| EVAL
    EVAL -.->|未收敛：负反馈纠偏| MILE
    EVAL -.->|触发熔断：停机升级| SYS
    RES -.->|待确认转PoC探针| EVAL
    ARCH -.->|客观约束转回归守卫| EVAL
    SYS -.->|机械自愈 / 冻结基线| AUD
```

**确定性引用链**：调研（事实证据）→ 决策（取舍与止损）→ 架构（`C<N>` 约束与契约）→ 里程碑（设定点与写权）→ **Eval（机验负反馈传感器）** → 单点整合发版。

---

## 二、子技能调用倾向

| 技能 | 什么时候优先调 | 输入（缺则补上游） | 核心产出 |
|---|---|---|---|
| `eng-bootstrap` | 新项目起步；存量散乱收敛；探索轻量档升档 | 明确「不做什么」与栈约束——答不上 → 先 `eng-research` | 精简顶层热骨架 + 冷热归档约定 |
| `eng-research` | 外部能力/开源取证；开工前事实核验；结论推翻回写 | 具体断言清单（禁止泛问） | 带四档标注的调研报告 |
| `eng-decision` | 有明显取舍代价的选型；定义放弃/止损线；推翻旧决策 | 选项、代价、可观测止损/推翻条件 | `D<N>` ADR 文件 |
| `eng-architecture` | 多模块统一约束；需要可引用的 `C<N>` 与 DDL/接口契约；**或 `full` 档大型/模糊跨模块需求立项 `RFC-<NNNN>`** | 调研结论 + 决策（或模糊原始需求） | `A<N>` 规格与校准节；可选 `RFC-<NNNN>` 提案 |
| `eng-milestone` | 切分设定点、检查并行写权冲突、规划与收口记录 | 上游 `C<N>` + 验收预期 | `M<NN>` 设定点、Shard 与 `base_commit` |
| `eng-eval` | 设计/执行动态 L1–L4 验证、跑回归测试、独立 Verifier 验真 | 设定点 / `C<N>` / `base_commit` | 机验 Eval 契约、防篡改实测证据或 `evals/E<N>` |
| `eng-audit` | 文档 ≥10 份；推翻回写后复查；顶层热文档臃肿体检 | 全库文档 | 机械自愈结果 + 逻辑矛盾 `R<N>` 报告 |

---

## 三、阶段判断与接手导览

### 3.1 快速路由

| 处境 | 去哪 |
|---|---|
| 刚接手陌生仓库 | §3.2 接手导览 |
| 从零起步、存量补规范或轻量档升档 | `eng-bootstrap`（先看 §四 选路径与分档） |
| 外部能力不确定 / 结论被推翻 | `eng-research` |
| 有重大取舍 / 要写止损放弃条件 | `eng-decision` |
| 多模块需要统一 `C<N>` 与契约 | `eng-architecture` |
| 大型/模糊跨模块需求需先收敛边界、硬约束与存量衔接 | `eng-architecture`（可选 `RFC-<NNNN>` 提案模式，见其 §六） |
| 拆里程碑、检查并行写权冲突 | `eng-milestone` |
| 写机验门禁 / 跑回归测试 / 独立 Verifier 验真 | `eng-eval` |
| 文档一致性体检 / 机械自愈 / 冻结基线 | `eng-audit` |
| 多 Agent 并发暂存、单点合入、冷归档或熔断升级 | §五、§六、§七 |

### 3.2 接手导览（按 `AGENTS.md` 声明的档位分流，保护上下文信噪比）

```text
1. AGENTS.md        → 先看顶部 tier（exploration / tool / full）、公理、边界与机验门禁
2. ROADMAP.md       → tool / full 档必读：当前活跃里程碑、版本映射与生效决策索引
3. 当前 M<NN> 文档   → tool / full 档必读：设定点、非目标、写权 Shard 与机验 Eval 契约
4. 相关架构/Eval     → 按需读取当前任务引用的 C<N> 章节与 evals/ 套件，勿通读冷历史
5. 相关调研         → 仅对「为什么这么定」有疑问时按需查阅
```

**判据（按档位分流，避免轻量锁冲突）**：
- `tier: exploration`：具备 `AGENTS.md` + 至少 1 条可执行 `eng-eval` 即视为完整，**不强制 `ROADMAP.md` 与 `M<NN>`**；
- `tier: tool` / `tier: full`：前 3 项缺任一项 → 转 `eng-bootstrap` 补建或升档，不凭空开工。

---

## 四、双路径、探索期轻量锁与升档判据

### 4.1 两条合法路径

| 路径 | 适用 | 顺序 |
|---|---|---|
| **A 骨架先行** | 范围清楚、技术栈确定 | `bootstrap` → `milestone` → `eval` 闭环 → `audit` |
| **B 调研先行** | 范围不确定 / 可行性未知 | 最小目录 → `research` ×N → `decision` → `architecture` → `bootstrap` → `milestone` |

**判据**：答不上「明确不做什么」和「技术栈约束」→ 走 B。

### 4.2 规模分档与探索期反向熔断（反过度工程）

| 档位（`AGENTS.md` `tier`） | 必做 | 禁止 / 可跳过 |
|---|---|---|
| **`exploration`（探索验证期）** | 精简 `AGENTS.md`（含 Kill Criteria 与升档线）+ 1–3 条真实 `eng-eval` 探针 | ❌ **锁定轻量档**：禁止提前拆多仓、建全套 M01–M09、起草 RFC、做无外部用户的架构纯洁度重构 |
| 一次性脚本 / 单文件 | 一行决策记录 + 1 条实测验证命令 | 跳过骨架、里程碑、RFC、audit |
| **`tool`（小工具，≤3 里程碑）** | 精简骨架 + `M<NN>` 设定点与 Eval 契约 | 可跳过独立架构规格（单模块时）与 audit 冻结；❌ 禁止起草 RFC |
| **`full`（长期 / 多人 / 多 Agent 并发）** | 完整 8 技能（按需触发，非强制串行） | 仅在命中 `eng-architecture §6.1` 量级判据时按需推荐启用可选 `docs/rfcs/` |

**探索期合法升档判据（Graduation Criteria，满足任两条即可走 `eng-bootstrap` 入口 D 原地升档）**：
1. 已有真实外部用户/业务方持续消费（非纯自嗨），或跑通首笔真实外部价值闭环；
2. 预计存在 >3 个可独立验收里程碑或跨模块共享契约；
3. 需要 2 个及以上 Agent / 开发者并行协作推进。

---

## 五、并发与异步托管协议（Worktree / Shard + 暂存片段 + 单点整合）

### 5.1 写权隔离与全面禁写清单

1. **写权隔离（Shard Ownership）**：并行推进多个里程碑或子任务时，每个 Worker 在独立 Worktree / 分支作业，并在 `M<NN>` 声明独占目录/模块写权，禁止双写同一业务模块。
2. **禁止并行抢写共享文件与全局编号**：并行 Worker **严禁直接修改** `ROADMAP.md`、`CHANGELOG.md`、目录索引 `README.md`、**共享架构文档 `docs/architecture/A<N>`**、**共享 Eval 套件 `evals/E<N>`（含 §五 验收表）**，且**严禁自行抢占任何全局自增号**（`D<N>`/`A<N>`/`RFC-<NNNN>`/`R<N>`/`M<NN>`/`NN`/`E<N>`/`C<N>`/`D-<N>`）。
3. **并发暂存片段协议（`.eng-pending/`）**：并行期间若 Worker 需要产出自增文档、用户可见变更、共享校准建议或独立 Verifier 验收行，统一写入分支内 `.eng-pending/M<NN>-<类型>-<slug>.md`（不计入 `mechanical-check.sh` 校验），支持 6 类标准片段：

| 片段类型 | 文件命名示例 | 临时占位与内容约定 |
|---|---|---|
| `changelog` | `.eng-pending/M01-changelog-auth.md` | 按 Keep a Changelog 写明「新增/变更/修复」条目 |
| `decision` | `.eng-pending/M01-decision-cache.md` | 正文按 ADR 六段+影响面写全，引用号暂写 `D-PENDING-M01-<slug>` |
| `research` | `.eng-pending/M01-research-api.md` | 正文按四档取证写全，引用号暂写 `R-PENDING-M01-<slug>` |
| `rfc` | `.eng-pending/M01-rfc-migration.md` | 正文按 `rfc.md.tpl` 写全，引用号暂写 `RFC-PENDING-M01-<slug>` |
| `calibration` | `.eng-pending/M01-calibration-a1.md` | 写明目标 `A<N>`、原假设、实测依据与拟增 `C-PENDING-M01` |
| `eval-record` | `.eng-pending/M01-eval-e1.md` | 写明目标 `evals/E<N>` §五 待追加的独立 Verifier 实测行 |

4. **波及共享约束时的并行熔断规则**：若 Worker 仅影响本 Shard，走 `.eng-pending/` 随分支合入；**一旦触发共享客观约束 `C<N>` 失效或结论推翻波及同批并行兄弟分支**，立即按熔断器 2 停机，暂停受影响兄弟分支，在主线单点完成 `eng-research` §五 fan-out 回写后再令兄弟分支 `rebase` 重对齐。
5. **并行批次与版本号防倒挂规则**：启用多里程碑并发时，**`y` 位强制绑定「发布批次」**（`M<NN>` 仅作任务号，单点按合入/批次顺序单调递增 `y`）；若项目坚持 `M<NN> → <x>.<N>.0` 强绑定，则单点整合必须排队按序打 tag，严禁先完工的 `M02` 先打出 `v0.2.0` 造成 `v0.1.0` 倒挂。

### 5.2 四条标准熔断器（触发即停机升级人类）

| # | 触发条件 | 上报必带内容与恢复方式 |
|---|---|---|
| 1 | 同一 Eval 连续 **3 轮**自主修复仍不收敛或出现震荡 | 失败日志、3 次根因假设与卡点（计数记入交接区，人类裁决后归零） |
| 2 | 实测推翻客观约束 `C<N>`、或实现需**突破既定非目标** | 实测证据 + 涉事 `C<N>`/非目标，转 `eng-research`/`eng-decision` 重对齐设定点 |
| 3 | 核心回归基线劣化超出阈值 | 新旧指标对照表；若确需接受退化须经 `eng-decision` 合法 Re-baseline |
| 4 | 涉及高危外部副作用（删数据、强推、合并 PR、打 tag 发版、改生产集群） | 影响对象、当前上下文与待确认动作 |

---

## 六、冷热上下文治理（防止中心文档侵蚀前缀）

| 热文件 | 软上限（脚本支持环境变量覆盖） | 归档策略与物理规范 |
|---|---|---|
| `AGENTS.md` | **≤ 200 行**（`MAX_AGENTS_LINES`） | 删过细代码风格微操；细则下沉架构文档或 Linter |
| `ROADMAP.md` | **≤ 250 行**（`MAX_ROADMAP_LINES`） | 只留活跃/待做里程碑与生效决策；旧摘要沉入 `docs/archive/roadmap-history.md` |
| `CHANGELOG.md` | **≤ 400 行**（`MAX_CHANGELOG_LINES`） | 只留 `[Unreleased]` 与近 1–2 个 minor；早期版本沉入 `docs/archive/changelog-v0.x.md` |
| 已完成 `M<NN>`/`D<N>`/`A<N>`/`NN`/终结态 `RFC-<NNNN>` | 状态终结后不纳入启动必读 | **优先原位保留不物理挪走**；若确需物理移入 `docs/archive/`，必须保留原编号前缀（脚本已联合扫描 `docs/archive/` 防重号与误报） |

---

## 七、单点整合收口、发版与交接

### 7.1 单点整合 7 步收口流水线（Single Integrator）

```text
1. 独立 Verifier 完成防篡改 Diff 审计与 eng-eval 全量机验，实测证据落盘
2. 在主线运行 number-inventory.sh 预检全局可用号（联合 docs/archive/）
3. 消费分支内全部 .eng-pending/ 片段：统一落正式号（D/A/RFC-/R/NN/E/C/D-）、批量替换临时占位引用、追加架构校准与共享 Eval 验收表，随后删除已消费片段（若本次收口完成某 RFC 的全部里程碑，同时回写 A<N> 校准节并将该 RFC 标为 implemented）
4. 若推翻既有结论 → 走 eng-research §五 fan-out 回写清单（含 evals/E<N>）
5. 运行 eng-audit 机械自愈（mechanical-check.sh 退出码 0，热文档超限时同步冷归档）
6. 更新 ROADMAP.md 状态为 ✅、从 CHANGELOG [Unreleased] 切出新版本（遵守并行批次防倒挂规则）
7. 跑主线全量回归 Eval，经人类确认外部副作用熔断后打 v<x>.<y>.0 tag 并发布
```

### 7.2 交付汇报三段式（强制）

```text
1. 终态与证据 —— 达成了什么（文件路径 + 实测 Eval 命令、退出码与独立 Verifier 结论）
2. 缺口与熔断 —— 没做什么、跳过了什么、触发了哪些风险/待拍板项
3. 下一步     —— 建议路由的技能或需人类调整的设定点
```

### 7.3 跨会话交接清单

```text
[ ] 当前里程碑状态、熔断重试计数（若有）与已验证 Eval 证据已落盘
[ ] 并行分支的写权范围、待消费 .eng-pending/ 片段与阻塞原因已写清
[ ] 新结论已挂索引，被推翻旧结论已走完 fan-out 回写
[ ] 明确给出下一轮的「唯一第一动作」（禁止写「进度正常」）
```

---

## 八、反模式

| 反模式 | 后果 | 正确做法 |
|---|---|---|
| 用过程文档齐全替代机验 Eval | 文档满分、代码跑崩 | 设定点对齐后，一切以 `eng-eval` 实测终态为准 |
| 探索期项目直接铺开 8 技能 + 多仓 | 仪式感吃光验证窗口 | 锁定 `exploration` 档，达标 Graduation Criteria 再原地升档 |
| 并行 Worker 直接改中心索引或乱发明临时目录 | 高频冲突或漏收口 | 严格走 `.eng-pending/M<NN>-<类型>-<slug>.md` + 单点 7 步消费 |
| 并行批次先完工 `M02` 就先打 `v0.2.0` | 主线 SemVer tag 倒挂不可回滚 | 并发项目 `y` 位绑发布批次，或排队按序打 tag |
| 放任热文件膨胀或随意改名归档 | 毒化上下文或导致旧号重用 | 守住 200/250/400 软上限，归档保留原前缀 |

---

## 九、自检

```text
[ ] 已按 AGENTS.md 的 tier 档位路由（探索期未误判未 bootstrap，未过重铺开）
[ ] 并发场景已声明独占写权 Shard、使用 .eng-pending/ 暂存并避开版本号倒挂
[ ] 收口经独立 Verifier 防篡改 Diff 审计与 eng-eval 全绿，非主观宣称
[ ] 单点整合已消费并清理全部 .eng-pending/ 片段且 mechanical-check.sh 归零
[ ] 交付汇报含「终态与证据 / 缺口与熔断 / 下一步」三段
```
