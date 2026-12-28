<div align="center">

<img src="logos/logo-256.png" alt="formal-doc-studio logo" width="128" height="128" />

# formal-doc-studio

**Formal Document & PDF Studio · Single-Source Dual Output × Dual Print Themes × Environment-Checked Quality Gates**

[![Version](https://img.shields.io/badge/version-v0.1.0-0EA5E9)](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/formal-doc-studio/VERSION)
[![Agent Plugins](https://img.shields.io/badge/Agent_Plugins-1.0.0-334155)](https://agent-plugins.org/schemas/1.0.0/plugin.schema.json)
[![Antigravity Plugin](https://img.shields.io/badge/Antigravity_Plugin-v1-334155)](https://antigravity.google/schemas/v1/plugin.json)
[![Bundle](https://img.shields.io/badge/skills-1_%7C_templates_3-10B981)](#package-layout-inside-tidalto-plugins)
[![License: MIT](https://img.shields.io/badge/license-MIT-64748B)](LICENSE)

[简体中文](README.md) · English &nbsp;|&nbsp; [Installation](#installation) · [Key Capabilities](#key-capabilities) · [Runtime Prerequisites](#runtime-prerequisites) · [Quick Start](#quick-start) · [Changelog](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/formal-doc-studio/CHANGELOG.md)

</div>

---

A cross-host agent plugin for authoring **serious, conservative, and rigorous** technical proposals, project charters, implementation plans, and resource specification reports — compiling a single structured JSON source into **synchronized Markdown + print-ready A4 portrait PDF**, complete with zero-dependency Python runtime, PDF engine, and optional package diagnostics. One content source, built out to Claude Code, Codex CLI, ZCode, Cursor / Copilot, Antigravity, DSH, Qoder, MiniMax Code, and other hosts.

> It is not a decorative poster or slide template — it encodes **formal enterprise proposal and specification editorial discipline**, keeping review drafts and printed deliverables strictly reconciled via automated gates.

---

## Key Capabilities

- **Single-source dual output**: A structured JSON data source compiles via `build_doc.py` into both review-ready Markdown and print-ready A4 portrait PDF, preventing numerical or wording drift.
- **Two formal visual themes**:
  - `navy-gold` (deep navy & subtle gold for formal proposals/charters): deep navy `#0B2545`, subtle gold `#B8860B`, and engineering teal `#0F766E`; standalone cover page, dotted TOC, double-ruled chapter headers, 1-page-per-milestone 6-element layout, workload-by-role matrix, appendices, and closing seal;
  - `mono-print` (high-contrast grayscale for hardware/spec reports): `#111827` / `#374151` / `#F3F4F6`; compact header, crisp multi-tier quota tables, boundary comparison panels, tuning checklist, and prerequisite tracker optimized for monochrome laser printing.
- **Parameterized inline vector SVGs**: layered architecture diagram, annual Gantt chart, and dual-panel quarterly/role effort distribution chart with CJK-safe fonts.
- **Four automated quality gates**: multi-way arithmetic reconciliation, cross-artifact anchor verification, forbidden/secret/optional pricing regex guards, and exact PDF page-count assertions.
- **Python environment & dependency checker**: zero-dependency `check_env.py` detects Python version, prints `uv` / `conda` / `.venv` switch commands, and probes PDF rendering engines plus optional Python packages with install instructions.

---

## Runtime Prerequisites

Before scaffolding or compiling PDFs locally, run the environment check script:

```bash
python3 skills/formal-doc-studio/scripts/check_env.py
```

- **Python**: `>= 3.10` recommended (via `uv`, `conda`, or project `.venv`; warns on macOS system Python 3.9).
- **PDF Rendering Engine (either one)**:
  1. **Primary (zero pip deps)**: local Google Chrome / Chromium / Microsoft Edge (`--headless=new --print-to-pdf`);
  2. **Fallback**: `weasyprint` (`uv pip install weasyprint`) or `playwright` (`pip install playwright && playwright install chromium`).
- **Optional Python packages**: `pypdf` (exact page count; regex fallback built in), `Pillow`, `PyYAML`.

> Gate rule: proceed to PDF compilation only when `check_env.py` exits `0`. If it exits `2`, surface the printed environment switch or install commands instead of silently skipping PDF generation.

---

## Quick Start

```bash
# 1. Inspect Python runtime, PDF engine, and optional dependencies
python3 skills/formal-doc-studio/scripts/check_env.py

# 2. Scaffold a formal proposal project (navy-gold or mono-print)
python3 skills/formal-doc-studio/scripts/scaffold_doc.py \
  --out ./my-proposal \
  --theme navy-gold \
  --title "2027 Platform Long-Term Governance Technical Plan" \
  --doc-code "PLAN-2027-V1.0"

# 3. Edit ./my-proposal/doc_data.json, then compile Markdown + PDF
python3 ./my-proposal/build_doc.py \
  --data ./my-proposal/doc_data.json \
  --out-md ./my-proposal/report.md \
  --out-pdf ./my-proposal/report.pdf
```

Replace `--theme navy-gold` with `--theme mono-print` to generate the monochrome specification report starter.

---

## Installation

### As a marketplace source

This plugin is distributed via the **TidaltoLabs/tidalto-plugins** marketplace repository.

| Tool | Marketplace manifest | How to install |
|---|---|---|
| **Claude Code** | `.claude-plugin/marketplace.json` | `claude plugin marketplace add TidaltoLabs/tidalto-plugins` → `claude plugin install formal-doc-studio@tidalto-plugins` (`/plugin ...` works in-session too) |
| **Codex CLI** | `.agents/plugins/marketplace.json` | `codex plugin marketplace add TidaltoLabs/tidalto-plugins` → `codex plugin add formal-doc-studio@tidalto-plugins` |
| **ZCode** | `.claude-plugin/marketplace.json` (preferred) & root `marketplace.json` | Plugin Marketplace → Add → Add plugin marketplace → enter `TidaltoLabs/tidalto-plugins` (**UI only, no CLI**) |
| **Qoder** | none (review-based publishing center; GitHub marketplace manifests are not read) | import the built `plugins/formal-doc-studio/formal-doc-studio-0.1.0-qoder.zip` locally (`.qoder-plugin/plugin.json` at the ZIP top level); once listed, search `formal-doc-studio` in the Qoder plugin marketplace |
| **MiniMax Code** | `.agents/plugins/marketplace.json` (read by the "add marketplace" entry); the official marketplace is review-based via the submission form | "Import from a Git repository" must point at the product subdirectory `.../tree/main/plugins/formal-doc-studio/minimax` (the repo root fails); or copy `plugins/formal-doc-studio/minimax/` into `~/.minimax/plugins/formal-doc-studio/`; once listed, search `formal-doc-studio` in the MiniMax Code plugin marketplace |
| **Cursor / Copilot** | same as Codex (Agent Plugins 1.0) | add `TidaltoLabs/tidalto-plugins` in the plugin panel |
| **Antigravity** | not on a marketplace yet | CLI install from GitHub subdir: `agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/antigravity` (syncs automatically to App / IDE; or copy `plugins/formal-doc-studio/antigravity/` to `~/.gemini/config/plugins/formal-doc-studio/` or a project's `.agents/plugins/formal-doc-studio/`) |
| **DSH** | not on a marketplace yet | bundle install: `dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/formal-doc-studio/dsh"` (or a local repo path); zero-install in [adapters/dsh/README.md](adapters/dsh/README.md) |

> Each manifest points at its host directory: Claude → `plugins/formal-doc-studio/claude/`, Codex/Cursor/Copilot → `plugins/formal-doc-studio/agent-plugins/`, ZCode → `plugins/formal-doc-studio/zcode/`, Qoder → `plugins/formal-doc-studio/qoder/` (plus `formal-doc-studio-0.1.0-qoder.zip`), MiniMax Code → `plugins/formal-doc-studio/minimax/` (plus `formal-doc-studio-0.1.0-minimax.zip`). Antigravity installs directly from `plugins/formal-doc-studio/antigravity/` (**do not pass the bare repo root URL**, or `agy` bulk-scans `plugins/`).

> **Update mechanics differ per host**: Claude Code, ZCode, Codex, and DSH all track updates via SemVer (bumped together with `packages/formal-doc-studio/VERSION`); Qoder local ZIP installs must be re-imported after a new build, and MiniMax Code local copies must be re-copied the same way (the official marketplace updates by SemVer once listed); Antigravity GitHub URL installs are one-shot clones and do not auto-check upstream — re-run `agy plugin install` to update (your enabled/disabled toggle is preserved); until a DSH marketplace listing exists, pin a commit or branch when installing via git.

### Qoder (local ZIP / review submission)

Qoder's public marketplace is review-based and does not read GitHub marketplace manifests, so skip "add marketplace" and use the built ZIP instead:

1. **Get the ZIP**: run `./scripts/build.sh`; it emits `formal-doc-studio-0.1.0-qoder.zip` under `plugins/formal-doc-studio/` with `.qoder-plugin/plugin.json` plus `skills/`, `templates/`, and other component directories at the ZIP top level (requires the `zip` command locally; the build warns and skips packaging if it is missing)
2. **Local install**: import the ZIP as a local plugin in Qoder; it lands in the user-scope plugin cache (default `~/.qoder/plugins/cache/local/formal-doc-studio/<version>/`; `~/.qoder-cn/plugins/cache/local/...` for Qoder CN)
3. **Verify it loaded**: restart Qoder (or check the version in the plugin list), then start a new session and try a trigger phrase — e.g. "check my local Python runtime and PDF engine with formal-doc-studio" or "draft a navy-gold formal technical proposal and export Markdown and PDF"
4. **Upgrade**: rebuild and re-import the same-named ZIP; versions coexist per directory and the new one is enabled
5. **Publish**: submit the same ZIP through Qoder's publishing center together with listing assets and a self-test report; once approved, install `formal-doc-studio` from the Qoder plugin marketplace

### MiniMax Code (three install paths)

The MiniMax Code client has three ways in, and **each one reads a different file from a different place** — point it at the wrong place and the plugin is simply not discovered:

| Path | What to enter | What the client actually reads |
|---|---|---|
| **Add plugin marketplace** | `TidaltoLabs/tidalto-plugins` | `.agents/plugins/marketplace.json` at the repository root, then each entry's `source` |
| **Import from a Git repository** | `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/minimax` | that **subdirectory** as the package root, reading `.minimax-plugin/plugin.json` |
| **Local copy** | `plugins/formal-doc-studio/minimax/` → `~/.minimax/plugins/formal-doc-studio/` | the `plugins` source inside the data directory; the Desktop rescans it |

> **Do not enter the repository root for "Import from a Git repository"**: this repository is a multi-plugin marketplace, so its root holds a marketplace catalog but no plugin manifest — the client reports a missing plugin manifest. That entry point must point at **one plugin's product directory**.
>
> The client recognizes exactly three package shapes: a root `plugin.json` (Agent Plugins 1.0), `.minimax-plugin/plugin.json` (the official MiniMax format), and `.claude-plugin/plugin.json` / `.codex-plugin/plugin.json` (compatible formats). Exactly three products in this repository can therefore be imported into MiniMax Code:

| Product directory | Recognized as | Import URL |
|---|---|---|
| `plugins/formal-doc-studio/minimax/` | MiniMax Plugin (official format, recommended) | `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/minimax` |
| `plugins/formal-doc-studio/agent-plugins/` | Agent Plugins 1.0 | `.../tree/main/plugins/formal-doc-studio/agent-plugins` |
| `plugins/formal-doc-studio/claude/` | compatible format (Claude Code shape) | `.../tree/main/plugins/formal-doc-studio/claude` |

> `qoder/`, `zcode/`, `antigravity/` and `dsh/` use other hosts' private package formats; MiniMax Code cannot read them — do not try to import their addresses.

1. **Build artifacts**: `./scripts/build.sh` produces `plugins/formal-doc-studio/minimax/` (the official package, with `.minimax-plugin/plugin.json` and `icon.png` at its root) and `plugins/formal-doc-studio/formal-doc-studio-0.1.0-minimax.zip` (for submission, with `.minimax-plugin/` directly at the ZIP top level)
2. **Verify it loaded**: start a new session and try a trigger phrase — e.g. "check my local Python runtime, PDF rendering engine, and optional dependencies with formal-doc-studio" or "generate a mono-print hardware resource specification report"; runtime skill name looks like `formal-doc-studio:formal-doc-studio`
3. **Upgrade**: the official marketplace updates by SemVer; a Git import is a snapshot of the commit it resolved, so it must be re-imported to upgrade; a local copy must be overwritten after each new build
4. **Publish**: submit the same ZIP (or the `plugins/formal-doc-studio/minimax/` subdirectory of the public repository) through the official submission form, pick region CN / US and the Desktop target, and fill in display name `Formal Doc Studio`, category `Productivity`, and up to 3 example queries

> Package normalization rules and the submission checklist live in [adapters/minimax/README.md](adapters/minimax/README.md); `*.py` files ship as 0644 and the skill body calls them via explicit `python3 <script path>`.

### DSH (DeepSeek Harness)

```bash
# Install the bundle from GitHub (pin a commit or branch until listed on a marketplace)
dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/formal-doc-studio/dsh"

# Or install from a local build output
dsh plugin --profile web add /path/to/tidalto-plugins/plugins/formal-doc-studio/dsh

# Verify installation
dsh plugin --profile web list
dsh --profile web --dump-config
```

See [adapters/dsh/README.md](adapters/dsh/README.md) for detailed instructions and project-scope zero-install paths.

### Zero install (no plugin)

For using the skill without installing a plugin (run from the `tidalto-plugins` repository root):

```bash
# skill
mkdir -p ~/.agents/skills
cp -R plugins/formal-doc-studio/dsh/skills/* ~/.agents/skills/

# templates must sit two levels above the skills dir, or ../../templates won't resolve
mkdir -p ~/.agents/templates
cp -R packages/formal-doc-studio/templates/* ~/.agents/templates/
```

> The same `~/.agents/skills/` directory is read by **Codex / Cursor / Copilot / Gemini CLI / DSH**.

---

## Package layout (inside `tidalto-plugins`)

```text
tidalto-plugins/
├── packages/formal-doc-studio/       # single hand-written content source
│   ├── README.md / README_EN.md
│   ├── CHANGELOG.md
│   ├── VERSION                       # single source of the version number (v0.1.0)
│   ├── skills/formal-doc-studio/
│   │   ├── SKILL.md                  # workflow, criteria, anti-patterns & checklist
│   │   ├── references/style-and-gates.md  # visual tokens, editorial red lines & visual QA SOP
│   │   └── scripts/
│   │       ├── check_env.py          # Python / env switcher / PDF engine & dep checker
│   │       └── scaffold_doc.py       # one-command project scaffolder
│   ├── templates/
│   │   ├── build_doc.py.tpl          # single-source MD + PDF compiler
│   │   ├── doc_data.navy-gold.json.tpl    # navy-gold proposal starter data
│   │   └── doc_data.mono-print.json.tpl   # mono-print spec starter data
│   ├── logos/                        # logo.svg + 512/256/128 transparent PNGs
│   └── adapters/                     # 7 host manifests & thin adaptation shells
├── plugins/formal-doc-studio/        # build artifacts (generated by scripts/build.sh)
│   ├── {agent-plugins,antigravity,claude,dsh,minimax,qoder,zcode}/
│   ├── formal-doc-studio-0.1.0-minimax.zip
│   └── formal-doc-studio-0.1.0-qoder.zip
└── scripts/build.sh                  # whole-repo self-check + multi-plugin builder
```

**Design rule: content lives once (`packages/formal-doc-studio/skills/` + `templates/`); adapters hold manifests only.**

---

## Design tradeoffs

| Tradeoff | Why |
|---|---|
| Single JSON source compiling both MD & PDF | Eliminates drift in numbers, wording, or dates between review drafts and print deliverables |
| Headless Chrome/Edge first, `weasyprint` fallback | Most workstations already ship a browser with zero native C-library setup, while headless containers still have a clean fallback |
| Mandatory zero-dependency `check_env.py` | Surfaces Python 3.9 traps, missing engines, and optional packages explicitly instead of silently falling back to HTML |
| External templates rather than inline blobs | Enables single-point updates; `../../templates/` resolves cleanly across bundled and zero-install layouts |
| `*.py` shipped as 0644, invoked via `python3` | Satisfies strict packaging rules (such as MiniMax) that disallow executable-bit dependencies |
| Four automated quality gates | Replaces ad-hoc eyeballing with deterministic arithmetic checks, cross-artifact anchor verification, regex guards, and exact page assertions |

---

Current version **v0.1.0** (single source: [VERSION](VERSION)) · Chinese readme: [README.md](README.md) · License: MIT © TidaltoLabs
