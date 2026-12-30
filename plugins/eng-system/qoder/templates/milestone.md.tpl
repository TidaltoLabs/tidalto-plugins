---
title: M<NN> · <名称>
type: milestone
status: draft
milestone: M<NN>
version_range: <x>.<y>.z
updated: <YYYY-MM-DD>
related:
  - "[[ROADMAP]]"
---

# M<NN> · <名称>

## 一、目标与设定点

- **终态目标**：<一句话说清本里程碑交付的可演示或可度量变化>
- **关联约束、决策与提案**：`C<N>`（见 `[[A<N>-<slug>]]`）、`D<N>` / `D-<N>`、`RFC-<NNNN>`（若承接大型提案，须已 `accepted`）
- **设定点基准 Commit（`base_commit`）**：`<开工前主线提交 SHA，供独立 Verifier 防篡改 Diff 审计>`

## 二、非目标与止损条件

- ❌ <明确不做项一> —— <原因>
- ❌ <明确不做项二> —— <原因>
- **止损条件（Kill Criteria，探索/高不确定项必填；确定性交付可标 N/A）**：<若在 X 周期/实测下未达成 Y，则止损切换>

## 三、前置探查、依赖与并发写权 Shard

- **前置依赖**：<依赖的已完成里程碑 / 外部前置，无则写「无」>
- **独占写权路径（Shard）**：`<允许本里程碑修改的目录/模块>`
- **默认只读共享边界**：`<其他并行分支模块、docs/architecture/A<N>、evals/、已冻结回归测试夹具，以及 ROADMAP.md / CHANGELOG.md / 目录索引 README.md；并发产物暂存 .eng-pending/M<NN>-<类型>-<slug>.md>`

### 3.1 内部影响面（按需给出具体文件/接口/编号）

| 维度 | 具体证据（文件路径 / 接口名 / `C<N>` / `D<N>`） |
|---|---|
| 复用模块 | |
| 改动接口 | |
| 约束冲突点 | |

### 3.2 外部调研

<需要 / 不需要。需要则给 `[[NN-<slug>]]` 双链或列出 `[待确认]` 转 PoC 探针；不需要说明理由。>

## 四、交付物

- [ ] <可机验的交付项一>
- [ ] <可机验的交付项二>

## 五、机验 Eval 契约（完工硬门禁）

> 遵循 `eng-eval`：禁止以纯 Mock 覆盖率冒充 L2–L4 真实验证；下方 `eval-manifest` 代码块为唯一命令源，可直接通过 `bash <eng-eval 技能目录>/scripts/eval-gate.sh --from-md docs/milestones/M<NN>-<slug>.md --require-l2` 执行。不适用层级用 `SKIP:<具体理由>` 显式声明，严禁用 `true` 凑数。

| # | 断言目标（对应设定点 / `C<N>`） | 层级 | 硬通过判据（退出码 / 阈值） |
|---|---|---|---|
| E1 | <纯逻辑与静态检查> | L1 | `exit 0` |
| E2 | <真实依赖集成，禁止 Mock> | L2 | `exit 0` 且 `<断言>` |
| E3 | <端到端主链路冒烟> | L3 | `exit 0` 且 `<断言>` |
| E4 | <故障注入与边界降级> | L4 | `exit 0` 且 `<降级符合预期>` |

```eval-manifest
E1|L1|静态与单测|<command>
E2|L2|真实依赖集成|<command>
E3|L3|端到端冒烟|<command 或 SKIP:纯计算库无端到端入口>
E4|L4|故障注入与边界|<command>
```

- **回归基线守卫**：<引用的 `evals/E<N>` 基线指标与退化上限，无则写「首版建基线」>

## 六、风险、Schema 变更与熔断条件

- **数据模型 / 协议变更**：<无变更直接写「无 Schema 变更」；有变更给可执行 DDL 与唯一索引>
- **已知风险**：<风险与预案>
- **四条标准熔断条件**：同一 Eval 连续 3 轮不收敛 / 推翻客观约束 `C<N>` 或实现需**突破既定非目标** / 核心基线越界退化 / 触及高危外部副作用 → 停机带证据上报。

## 七、独立 Verifier 验收记录（支持多轮留痕）

> 由独立于实现者的 Verifier 在干净环境先执行步骤 0 防篡改 Diff 审计（`git diff <base_commit>..HEAD -- docs/milestones/M<NN>-*.md evals/ tests/`），再重跑 §五 `eval-manifest` 后逐轮填写。

| 轮次 / 日期 | Commit | Verifier | 契约基线 Diff 复核（无私改/无偷塞 Mock） | 执行命令与退出码 | 结论与关键指标 / 未闭环债 |
|---|---|---|---|---|---|
| R1 / `<YYYY-MM-DD>` | `<sha>` | 独立子代理 / 人工 | 通过 / 驳回 | `eval-gate.sh --from-md ...` (`exit 0`) | — |
