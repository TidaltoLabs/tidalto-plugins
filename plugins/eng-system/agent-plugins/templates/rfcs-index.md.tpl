---
title: RFC 提案索引
type: index
status: active
updated: <YYYY-MM-DD>
---

# RFC 提案索引

> 本目录为 `tier: full` 档项目按需启用的**可选目录**；规则见 `eng-architecture` 与 `eng-system`。
> 编号采用 4 位补零 **`RFC-<NNNN>`**（与审查记录 `R<N>` 彻底隔离），分配前运行 `number-inventory.sh` 预检。

## 状态流转说明

```text
draft（起草中） → in-review（评审收敛） → accepted（已定稿，可拆 M<NN> 开工） → implemented（已落地并回写 A<N>）
                                       ↘ rejected（否决）/ withdrawn（撤回）/ superseded（被新 RFC 取代）
```

> - 终结态（`implemented` / `rejected` / `withdrawn` / `superseded`）属合法历史档案，保留留痕勿删改。
> - `accepted` 后若发现需求或约束被推翻，按 `eng-research §五` 回写清单更新或另起新 RFC 取代旧号。

## 提案清单

| 编号 | 提案文档 | 核心边界 / 一句话结论 | 影响 `A<N>` / `C<N>` | 关联 `M<NN>` | 状态 |
|---|---|---|---|---|---|
| RFC-0001 | [[RFC-0001-<slug>]] | <一句话说明边界与增量变更> | `A1` / `C<N>` | `M<NN>` | draft |
