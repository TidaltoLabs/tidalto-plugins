<div align="center">

<img src="logos/logo-256.png" alt="eng-system logo" width="128" height="128" />

# eng-system

**Closed-Loop Engineering Skill Suite · Deterministic Specs × Machine-Verifiable Evals × Async Concurrent Delivery**

[![Version](https://img.shields.io/badge/version-v1.1.0-0EA5E9)](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/eng-system/VERSION)
[![Agent Plugins](https://img.shields.io/badge/Agent_Plugins-1.0.0-334155)](https://agent-plugins.org/schemas/1.0.0/plugin.schema.json)
[![Antigravity Plugin](https://img.shields.io/badge/Antigravity_Plugin-v1-334155)](https://antigravity.google/schemas/v1/plugin.json)
[![Bundle](https://img.shields.io/badge/skills-8_%7C_templates_16-10B981)](#the-skills)
[![License: MIT](https://img.shields.io/badge/license-MIT-64748B)](LICENSE)

[简体中文](README.md) · English &nbsp;|&nbsp; [Installation](#installation) · [The Skills](#the-skills) · [Usage](#usage) · [Changelog](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/eng-system/CHANGELOG.md)

</div>

---

A reusable **closed-loop engineering system** packaged as Agent Skills: 8 skills that combine a deterministic specification store (skeleton / research / ADRs / architecture / milestone setpoints) with dual feedback sensors (machine-verifiable `eng-eval` + mechanical self-healing `eng-audit`) and an async concurrent orchestration protocol (`eng-system`). One content source, built out to Claude Code, Codex CLI, ZCode, Cursor / Copilot, Antigravity, DSH, Qoder, MiniMax Code, and other hosts.

> It is not a heavy waterfall template — it is a **closed-loop control contract**: humans define setpoints and safety interlocks; agents converge autonomously through machine-verifiable Eval feedback.

---

## Why you need it

AI-era engineering projects typically fail in four ways:

1. **Missing verification sensors** — relying on line-coverage numbers or self-reported "looks good," allowing agents to mock their way to green tests while real systems fail
2. **Open-loop micromanagement or concurrent write collisions** — either human-in-the-loop approvals choke throughput, or parallel agents fight over `ROADMAP.md` and sequential IDs
3. **Drifting conclusions & context bloat** — conflicting facts across docs, or ever-growing `AGENTS.md` / `ROADMAP.md` files poisoning every session prefix
4. **Lost rationale & missing kill criteria** — decisions vanish in chat history and projects grind forever without observable stop conditions

The 8 skills address all four failure modes directly: `eng-eval` adds L1–L4 realness tiers, independent verification (Generator ≠ Verifier), and 4 circuit breakers; `eng-system` defines Worktree/Shard ownership and single-integrator landing; `eng-bootstrap` + `eng-architecture` + `eng-audit` enforce hot/cold archiving and mechanical self-healing; `eng-decision` + `eng-research` preserve graded evidence, tradeoffs, kill criteria, and refutation write-backs.

---

## The skills

| Skill | What it solves | Core output / mechanism |
|---|---|---|
| `eng-system` | **Orchestrator**: routing, exploration lightweight lock, concurrent Shard ownership, hot/cold archiving, escalation & single-integrator release | Control protocol & release/handoff (no long docs) |
| `eng-bootstrap` | Build or retrofit the skeleton with hot-doc size budgets | Lean hot top-level files (`AGENTS` ≤200 lines) + `docs/archive/` |
| `eng-research` | Evidence-backed research (not link dumps), connecting `[待确认]` to PoC Evals | Four-tier grading + five fallacies + **refutation fan-out write-back** |
| `eng-decision` | High-tradeoff ADRs, observable kill criteria & reversal trails | Six-part ADR (with **Kill Criteria**) + `superseded` |
| `eng-architecture` | Freeze objective/engineering constraints `C<N>` & contracts mapped to Eval guards; optional `RFC-<NNNN>` delta proposal mode for large/ambiguous cross-module changes in `full` tier | Constraint table (with Eval guard column) + append-only calibration + optional RFC templates (integration/migration/rollback) |
| `eng-milestone` | Slice verifiable, parallelizable setpoints with exclusive write Shards | Seven-part setpoint spec + Shard ownership + embedded Eval contract |
| `eng-eval` | **Machine-verifiable negative feedback sensor**: anti-mock verification, independent verifier, regression guard & circuit breakers | L1–L4 realness tiers + Generator ≠ Verifier + `eval-gate.sh` |
| `eng-audit` | Static consistency & hot-doc size audit | **Mechanical self-healing loop (6 checks)** + two-phase human-adjudicated logic review |

Every skill follows the same writing discipline: one-sentence purpose, falsifiable criteria, an anti-pattern table, and a checkable self-review list. Four **optional mechanical scripts** ship alongside (`eval-gate.sh`, `mechanical-check.sh`, `number-inventory.sh`, `keyword-residue.sh` — POSIX bash, zero network, with equivalent manual steps in the skill prose). Contribution rules live in the root [AGENTS.md](../../AGENTS.md) (Chinese).

---

## Usage

### Two legal paths (not one)

| Path | When | Order |
|---|---|---|
| **Skeleton first** | Scope clear, stack decided | `bootstrap` → `milestone` → `eval` loop → `audit` |
| **Research first** | Scope uncertain / feasibility unknown | minimal directories → `research` ×N → `decision` → `architecture` → `bootstrap` (finalize) → `milestone` → `eval` |

Criterion: **if you cannot answer "what are we explicitly NOT doing" and "what are the stack constraints," go research-first.**

### Exploration lightweight lock & right-sizing

| Stage / Scale | Required | Disallowed / Skippable |
|---|---|---|
| **Exploration phase (no external users/business loop yet)** | Minimal goal + 1–3 real `eng-eval` probes + Kill Criteria | ❌ **Locked to lightweight tier**: no multi-repo splitting or full M01–M09 heavy ceremony |
| One-off script / single file | One-line decision + 1 real execution command | skeleton, milestones, audit |
| Small tool (≤3 milestones) | Lean skeleton + `M<NN>` setpoint & Eval contract | standalone architecture spec (single module), audit freeze |
| Long-lived / multi-agent concurrent system | All 8 skills (triggered on demand; optional `docs/rfcs/RFC-<NNNN>` recommended for large/ambiguous cross-module changes) | — |

### Every skill works standalone

You don't need the whole process to use one skill. `eng-research` alone is fine — the output is a graded research md, no five docs directories required. When lost, start at the `eng-system` entry skill and let it detect the phase for you.

---

## Installation

### As a marketplace source

This plugin is distributed via the **TidaltoLabs/tidalto-plugins** marketplace repository.

| Tool | Marketplace manifest | How to install |
|---|---|---|
| **Claude Code** | `.claude-plugin/marketplace.json` | `claude plugin marketplace add TidaltoLabs/tidalto-plugins` → `claude plugin install eng-system@tidalto-plugins` (`/plugin ...` works in-session too) |
| **Codex CLI** | `.agents/plugins/marketplace.json` | `codex plugin marketplace add TidaltoLabs/tidalto-plugins` → `codex plugin add eng-system@tidalto-plugins` |
| **ZCode** | `.claude-plugin/marketplace.json` (preferred) & root `marketplace.json` | Plugin Marketplace → Add → Add plugin marketplace → enter `TidaltoLabs/tidalto-plugins` (**UI only, no CLI**) |
| **Qoder** | none (review-based publishing center; GitHub marketplace manifests are not read) | import the built `plugins/eng-system/eng-system-<version>-qoder.zip` locally (`.qoder-plugin/plugin.json` at the ZIP top level); once listed, search `eng-system` in the Qoder plugin marketplace |
| **MiniMax Code** | `.agents/plugins/marketplace.json` (read by the "add marketplace" entry); the official marketplace is review-based via the submission form | "Import from a Git repository" must point at the product subdirectory `.../tree/main/plugins/eng-system/minimax` (the repo root fails); or copy `plugins/eng-system/minimax/` into `~/.minimax/plugins/eng-system/`; once listed, search `eng-system` in the MiniMax Code plugin marketplace |
| **Cursor / Copilot** | same as Codex (Agent Plugins 1.0) | add `TidaltoLabs/tidalto-plugins` in the plugin panel |
| **Antigravity** | not on a marketplace yet | CLI install from GitHub subdir: `agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/antigravity` (syncs automatically to App / IDE; or copy `plugins/eng-system/antigravity/` to `~/.gemini/config/plugins/eng-system/` or a project's `.agents/plugins/eng-system/`) |
| **DSH** | not on a marketplace yet | bundle install: `dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/eng-system/dsh"` (or a local repo path); zero-install in [adapters/dsh/README.md](adapters/dsh/README.md) |

> Each manifest points at its host directory: Claude → `plugins/eng-system/claude/`, Codex/Cursor/Copilot → `plugins/eng-system/agent-plugins/`, ZCode → `plugins/eng-system/zcode/`, Qoder → `plugins/eng-system/qoder/` (plus `<version>-qoder.zip`), MiniMax Code → `plugins/eng-system/minimax/` (plus `<version>-minimax.zip`). Antigravity installs directly from `plugins/eng-system/antigravity/` (**do not pass the bare repo root URL**, or `agy` bulk-scans `plugins/`).

> **Update mechanics differ per host**: Claude Code, ZCode, Codex, and DSH all track updates via SemVer (bumped together with `packages/eng-system/VERSION`); Qoder local ZIP installs must be re-imported after a new build, and MiniMax Code local copies must be re-copied the same way (the official marketplace updates by SemVer once listed); Antigravity GitHub URL installs are one-shot clones and do not auto-check upstream — re-run `agy plugin install` to update (your enabled/disabled toggle is preserved); until a DSH marketplace listing exists, pin a commit or branch when installing via git.

### Qoder (local ZIP / review submission)

Qoder's public marketplace is review-based and does not read GitHub marketplace manifests, so skip "add marketplace" and use the built ZIP instead:

1. **Get the ZIP**: run `./scripts/build.sh`; it emits `eng-system-<version>-qoder.zip` under `plugins/eng-system/` with `.qoder-plugin/plugin.json` plus `skills/`, `templates/`, and other component directories at the ZIP top level (deterministically packed via Python stdlib; no external `zip` binary needed)
2. **Local install**: import the ZIP as a local plugin in Qoder; it lands in the user-scope plugin cache (default `~/.qoder/plugins/cache/local/eng-system/<version>/`; `~/.qoder-cn/plugins/cache/local/...` for Qoder CN)
3. **Verify it loaded**: restart Qoder (or check the version in the plugin list), then start a new session and try a trigger phrase — e.g. "where should I start reading this project" for `eng-system`, or "break this into milestones" for `eng-milestone`
4. **Upgrade**: rebuild and re-import the same-named ZIP; versions coexist per directory and the new one is enabled
5. **Publish**: submit the same ZIP through Qoder's publishing center together with listing assets and a self-test report; once approved, install `eng-system` from the Qoder plugin marketplace

### MiniMax Code (three install paths)

The MiniMax Code client has three ways in, and **each one reads a different file from a different place** — point it at the wrong place and the plugin is simply not discovered:

| Path | What to enter | What the client actually reads |
|---|---|---|
| **Add plugin marketplace** | `TidaltoLabs/tidalto-plugins` | `.agents/plugins/marketplace.json` at the repository root, then each entry's `source` |
| **Import from a Git repository** | `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/minimax` | that **subdirectory** as the package root, reading `.minimax-plugin/plugin.json` |
| **Local copy** | `plugins/eng-system/minimax/` → `~/.minimax/plugins/eng-system/` | the `plugins` source inside the data directory; the Desktop rescans it |

> ⚠️ **Do not enter the repository root for "Import from a Git repository"**: this repository is a multi-plugin marketplace, so its root holds a marketplace catalog but no plugin manifest — the client reports a missing plugin manifest. That entry point must point at **one plugin's product directory**.
>
> The client recognizes exactly three package shapes: a root `plugin.json` (Agent Plugins 1.0), `.minimax-plugin/plugin.json` (the official MiniMax format), and `.claude-plugin/plugin.json` / `.codex-plugin/plugin.json` (compatible formats). Exactly three products in this repository can therefore be imported into MiniMax Code:

| Product directory | Recognized as | Import URL |
|---|---|---|
| `plugins/eng-system/minimax/` | MiniMax Plugin (official format, recommended) | `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/minimax` |
| `plugins/eng-system/agent-plugins/` | Agent Plugins 1.0 | `.../tree/main/plugins/eng-system/agent-plugins` |
| `plugins/eng-system/claude/` | compatible format (Claude Code shape) | `.../tree/main/plugins/eng-system/claude` |

> `qoder/`, `zcode/`, `antigravity/` and `dsh/` use other hosts' private package formats; MiniMax Code cannot read them — do not try to import their addresses.

1. **Build artifacts**: `./scripts/build.sh` produces `plugins/eng-system/minimax/` (the official package, with `.minimax-plugin/plugin.json` and `icon.png` at its root) and `plugins/eng-system/eng-system-<version>-minimax.zip` (for submission, with `.minimax-plugin/` directly at the ZIP top level)
2. **Verify it loaded**: start a new session and try a trigger phrase — e.g. "where should I start reading this project" for `eng-system`, or "break this into milestones" for `eng-milestone`; runtime skill names look like `eng-system:eng-audit`
3. **Upgrade**: the official marketplace updates by SemVer; a Git import is a snapshot of the commit it resolved, so it must be re-imported to upgrade; a local copy must be overwritten after each new build
4. **Publish**: submit the same ZIP (or the `plugins/eng-system/minimax/` subdirectory of the public repository) through the official submission form, pick region CN / US and the Desktop target, and fill in display name `Engineering System`, category `Productivity`, and up to 3 example queries

> The package normalization rules and the submission checklist live in [adapters/minimax/README.md](adapters/minimax/README.md); `*.sh` files ship as 0644 and the skill bodies call them through an explicit `bash <script path>`.

### Zero install (no plugin)

For using the skills without installing a plugin (run from the `tidalto-plugins` repository root):

```bash
# skills
mkdir -p ~/.agents/skills
cp -R plugins/eng-system/dsh/skills/* ~/.agents/skills/

# templates must sit two levels above the skills dir, or ../../templates won't resolve
mkdir -p ~/.agents/templates
cp -R packages/eng-system/templates/* ~/.agents/templates/
```

> The same `~/.agents/skills/` directory is read by **Codex / Cursor / Copilot / Gemini CLI / DSH**.

---

## Package layout (inside `tidalto-plugins`)

```text
tidalto-plugins/
├── packages/eng-system/         # single hand-written content source
│   ├── README.md / README_EN.md
│   ├── CHANGELOG.md
│   ├── VERSION                  # single source of the version number (v1.1.0)
│   ├── skills/                  # 8 skills + 4 optional mechanical scripts
│   │   ├── eng-system/SKILL.md
│   │   ├── eng-bootstrap/       # + scripts/number-inventory.sh
│   │   ├── eng-research/        # + scripts/keyword-residue.sh
│   │   ├── eng-decision/SKILL.md
│   │   ├── eng-architecture/SKILL.md
│   │   ├── eng-milestone/SKILL.md
│   │   ├── eng-eval/            # + scripts/eval-gate.sh
│   │   └── eng-audit/           # + scripts/mechanical-check.sh
│   ├── templates/               # 14 scaffold templates (incl. eval-spec.md.tpl)
│   ├── logos/                   # logo.svg + 512/256/128 transparent PNGs
│   └── adapters/                # 7 host manifests & thin adaptation shells
├── plugins/eng-system/          # build artifacts (generated by scripts/build.sh)
│   ├── {agent-plugins,antigravity,claude,dsh,minimax,qoder,zcode}/
│   ├── eng-system-<version>-minimax.zip
│   └── eng-system-<version>-qoder.zip
└── scripts/build.sh             # whole-repo self-check + multi-plugin builder
```

**Design rule: content lives once (`packages/eng-system/skills/` + `templates/`); adapters hold manifests only.**

`plugins/eng-system/` keeps one complete plugin root per host instead of sharing a single copy. Reason: when one directory contains both a root `plugin.json` and `.claude-plugin/plugin.json`, Codex/Copilot interpret the root manifest as Agent Plugins and ignore Claude-specific components. Content still lives once — everything under `plugins/eng-system/` is generated by `scripts/build.sh`, and each artifact README carries a "build artifact, do not edit" banner.

---

## Design tradeoffs

| Tradeoff | Why |
|---|---|
| Templates external, not inline | Templates evolve independently and stay single-source; relative paths resolve per bundle |
| Standalone `eng-eval` (8 skills total) | Dynamic real-world verification triggers orthogonally to milestone planning and static doc audits; dual mounting (embedded in `M<NN>` or reusable in `evals/`) avoids extra doc ceremony |
| L2+ Eval gates over line coverage | Line coverage is trivially gamed by mocks; real integration and fault injection provide honest negative feedback |
| Mechanical self-healing, two-phase logic audit | Mechanical fixes are deterministic and safe to auto-close; logical contradictions need human judgment |
| Parallel workers barred from central indexes | Prevents multi-worktree collisions on `ROADMAP` / `CHANGELOG` and sequential IDs; single integrator lands atomically |
| Hot-doc size budgets + cold archiving | Keeps top-level files lean so they don't poison every agent session prefix |
| One content source, many manifests | Skills are universal; marketplace manifests speak per-host dialects |

---

## Where this comes from

Distilled from long-running production projects and real multi-harness agent engineering: v0.1–v0.3 established deterministic documentation hygiene and multi-host packaging; v1.0.0 shifts decisively to closed-loop control with machine-verifiable Eval sensors, independent verification, concurrent Shard ownership, and hot/cold context governance.

---

Current version **v1.1.0** (single source: [VERSION](VERSION)) · Chinese readme: [README.md](README.md) · License: MIT
