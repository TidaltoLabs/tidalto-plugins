---
title: <PROJECT> 项目开发规约
type: agents-guide
tier: <exploration|tool|full>
status: active
updated: <YYYY-MM-DD>
applies_to: 全项目
---

# AGENTS.md · <PROJECT> 开发规约

> 本文件为本仓库的**热规约唯一权威**（软上限 ≤200 行）。与用户全局规约叠加生效；冲突时以本文件为准。

---

## 一、项目定位、公理与档位边界（不可漂移）

<一句话说清这个项目是什么、给谁用、以及明确不做什么。>

1. **<公理一>** —— <一句可判真伪的解释>
2. **<公理二>** —— <一句可判真伪的解释>
3. **<公理三>** —— <一句可判真伪的解释>

> 任何设计与实现若与公理冲突，一律否决。
> **探索期（`tier: exploration`）必填**：止损线（Kill Criteria）= `<可观测放弃条件>`；升档线（Graduation Criteria）= `<满足外部复用/模块>3/并发协作任二走 eng-bootstrap 入口 D 原地升档>`。

---

## 二、闭环协作与双节点门禁

- **设定点对齐（开工前）**：架构/契约变更、新模块或里程碑开工前对齐目标态、非目标、写权边界与机验 Eval 契约，并在主线固化 `base_commit`；获批后自主闭环执行，直至全部 Eval 绿灯，中途不反复停等微审批。
- **高危熔断（必确认）**：删除重要数据、远端写入（PR 合并 / 强推 / 打 tag 发版 / 公开包发布）、生产或共享集群变更、修改全局配置前必须征得确认。
- **收敛熔断（自动停机上报）**：同一 Eval 连续 3 轮修复不收敛、实测推翻客观约束 `C<N>`、实现需**突破既定非目标**、或核心回归基线越界退化时，立即停机带证据上报。

---

## 三、技术栈约束（硬性）

| 项 | 规定 | 理由 |
|---|---|---|
| 语言与运行时 | <语言与版本> | <理由> |
| 禁止引入 | <明确禁用的框架/中间件> | <理由> |
| 存储与部署形态 | <方案与形态> | <理由> |

> 仅引入具有高耦合/高迁移代价的核心依赖、合法 Re-baseline 或方向止损时记录 `docs/decisions/D<N>`，普通可替换工具库不写冗余 ADR。

---

## 四、版本号与并发整合规则（x.y.z）

```text
x — 主版本：破坏既有用户数据或对外契约时递增；x=1 表示首个对外交付基线
y — 单线项目绑里程碑（M01 → 0.1.z）；启用多里程碑并发时强制绑「发布批次」（单调递增，严禁先发 v0.2.0 再发 v0.1.0 倒挂）
z — 同阶段内增量迭代
```

- 并行里程碑在独立 Worktree 按独占写权 Shard 推进，**严禁并发 Worker 抢写 `ROADMAP.md`、`CHANGELOG.md`、共享 `A<N>`、`evals/E<N>` 或任何全局自增号**；并行产物统一暂存 `.eng-pending/M<NN>-<类型>-<slug>.md`，合入主线时由单点整合统一落号消费并打 `v<x>.<y>.0`。

---

## 五、机验 Eval 与验收门禁（唯一权威）

本仓库以 **`eng-eval` 机验真实运行证据**为主门禁，行覆盖率仅作辅助观察信号（不得以纯 Mock 覆盖率冒充真实集成/故障验证）：

| 验证层级 | 本项目基线命令 / 要求 | 允许 Mock |
|---|---|---|
| L1 逻辑与静态检查 | `<如：lint / typecheck / unit test 命令>` | 仅限隔离外围 |
| L2 真实依赖集成 | `<如：真实数据库/容器/进程集成命令>` | ❌ 禁止 |
| L3 端到端冒烟 | `<如：冷构建 + 主链路冒烟命令>` | ❌ 仅外部不可控服务录播 |
| L4 故障与边界 | `<如：超时/畸形输入/并发幂等测试命令>` | 故障可注入，降级须真实 |

### 里程碑收口门禁（独立 Verifier 逐条验真）

```text
[ ] 设定点、base_commit 与受影响客观约束 C<N> 已锁定并映射为 eval-manifest
[ ] 独立 Verifier 完成步骤 0 防篡改 Diff 审计（契约与既有 L2–L4 测试未被私改或塞 Mock）
[ ] L1–L4 适用项实测绿灯（涉及 IO/外部依赖满足 --require-l2）并落盘时间/Commit/命令/退出码
[ ] eng-audit 机械校验归零，热文档未超软上限（AGENTS ≤200 / ROADMAP ≤250 / CHANGELOG ≤400）
[ ] .eng-pending/ 已由单点整合消费清理，ROADMAP / CHANGELOG / 版本号已同步
```

---

## 六、目录、命名与冷热归档

```text
<PROJECT>/
├── README.md            # 定位、启动方式与导览
├── AGENTS.md            # 热规约（本文件，≤200 行）
├── ROADMAP.md           # 热路线图（≤250 行；exploration 档可暂缺）
├── CHANGELOG.md         # 热变更记录（≤400 行；exploration 档可暂缺）
├── evals/               # 可选：跨里程碑持续复用 Eval 套件（E<N>-slug）
├── docs/
│   ├── architecture/    # 架构规格与约束 C<N>（A<N>-slug）
│   ├── rfcs/            # 可选（full 档大型/模糊跨模块需求）：RFC-<NNNN>-slug
│   ├── research/        # 四档调研报告（NN-slug）
│   ├── milestones/      # 里程碑设定点与 eval-manifest（M<NN>-slug）
│   ├── decisions/       # 高代价 ADR 与止损条件（D<N>-slug）
│   ├── reviews/         # 逻辑审查与冻结基线（R<N>-slug）
│   └── archive/         # 冷归档（历史 ROADMAP 摘要 / 早期 CHANGELOG）
└── _refs/               # 外部参考源码快照（gitignore）
```

- `frontmatter` 必填 `title` / `type` / `updated`；`type` 枚举：`research-report | design-spec | rfc | milestone | decision | eval-spec | review-record | index | roadmap | changelog | agents-guide | project-readme`；`status` 枚举：`draft | draft-vN | in-review | active | accepted | verifying | blocked | completed | implemented | rejected | withdrawn | superseded`（其中 `verifying` 对应 ROADMAP `🧪`，`blocked` 对应 `⛔`）。
- 文档内互引优先用双链 `[[文件名不含扩展名]]`；调研四档标注与完整协议以 `eng-research` 为准。
- **冷热治理**：历史 `ROADMAP` 摘要与早期 `CHANGELOG` 定期沉入 `docs/archive/`；已完成 `M<NN>`/`D<N>`/`A<N>`/`NN` 优先原位保留，若物理迁入 `docs/archive/` 必须保留原编号前缀。

---

## 七、明确不做的事

| 不做 | 原因 |
|---|---|
| <不做项一> | <为什么不划算 / 明确边界> |
| <不做项二> | <为什么不划算 / 明确边界> |

---

## 八、会话启动最小读取顺序

1. 读 `AGENTS.md` 确认 `tier` 档位；`tool`/`full` 档继续读 `ROADMAP.md` → 当前活跃 `M<NN>`（不预读 `docs/archive/`）。
2. 按需查阅当前任务引用的 `C<N>` 架构章节与 `evals/` 套件；风格与格式交由项目 Linter/Formatter 机验。
