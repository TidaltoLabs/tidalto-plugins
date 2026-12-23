---
title: <PROJECT> — <一句话定位>
type: project-readme
status: active
updated: <YYYY-MM-DD>
related:
  - "[[AGENTS]]"
  - "[[ROADMAP]]"
  - "[[CHANGELOG]]"
---

# <PROJECT>

> <一句话说明它是什么、解决什么问题。>

## 一句话定位

<给谁用、用到什么规模、明确不做什么。>

## 设计公理

> 公理的**唯一权威在 [[AGENTS]] §一**，此处不复述，避免两处漂移。

一句话概括：<用一行提示公理的主旨，细节看 AGENTS>。

---

## 从哪读起

| 你想做什么 | 读这个 |
|---|---|
| 了解项目规则（**必读**） | [[AGENTS]] |
| 看当前进度与版本号 | [[ROADMAP]] |
| 看变更历史 | [[CHANGELOG]] |
| 理解系统设计与约束 | `docs/architecture/` |
| 看活跃里程碑设定点与 Eval | `docs/milestones/` |
| 跑跨里程碑回归套件（按需） | `evals/` |
| 查调研依据 | `docs/research/` |
| 查高代价取舍与止损条件 | `docs/decisions/` |
| 查一致性审查与冻结基线 | `docs/reviews/` |

---

## 目录结构

```text
<PROJECT>/
├── README.md
├── AGENTS.md            # 热规约（≤200 行）
├── ROADMAP.md           # 热路线图
├── CHANGELOG.md         # 热变更记录
├── evals/               # 可选：跨里程碑复用 Eval 套件（E<N>-slug）
├── docs/
│   ├── architecture/    # A<N>-slug
│   ├── research/        # NN-slug
│   ├── milestones/      # M<NN>-slug
│   ├── decisions/       # D<N>-slug
│   ├── reviews/         # R<N>-slug
│   └── archive/         # 冷归档
└── _refs/               # 外部参考源码快照（gitignore）
```

---

## 设计要点（一屏速览）

| 维度 | 决定 |
|---|---|
| 语言 | <语言> |
| 核心 | <核心机制一句话> |
| 存储 | <方案> |
| 部署 | <形态> |

---

## 当前阶段

<当前在做哪个里程碑；或「调研阶段已完成，进入里程碑开发」。>

> 开工前请对齐当前里程碑的**设定点、并发写权 Shard 与机验 Eval 契约**（见 [[AGENTS]] §二、§五）；收口须由独立 Verifier 实测绿灯后经单点整合合入。
