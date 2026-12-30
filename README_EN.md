<div align="center">

<img src="logos/logo-256.png" alt="tidalto-plugins logo" width="128" height="128" />

# tidalto-plugins

**TidaltoLabs Official Multi-Host Agent Plugin Marketplace**

[![Plugins](https://img.shields.io/badge/plugins-3-0EA5E9)](#plugin-catalog)
[![Agent Plugins](https://img.shields.io/badge/Agent_Plugins-1.0.0-334155)](https://agent-plugins.org/schemas/1.0.0/plugin.schema.json)
[![Antigravity Plugin](https://img.shields.io/badge/Antigravity_Plugin-v1-334155)](https://antigravity.google/schemas/v1/plugin.json)
[![License: MIT](https://img.shields.io/badge/license-MIT-64748B)](LICENSE)

[简体中文](README.md) · English &nbsp;|&nbsp; [Plugin Catalog](#plugin-catalog) · [Installation](#installation) · [Repository Layout](#repository-layout) · [Contributing](AGENTS.md)

</div>

---

This repository is the official **TidaltoLabs** Agent Plugin Marketplace (evolved from the single-plugin `TidaltoLabs/eng-system` repository). Every plugin keeps a single hand-written source under `packages/<plugin>/`, builds clean per-host bundles under `plugins/<plugin>/<host>/`, and is distributed through the root marketplace manifests.

---

## Plugin Catalog

| Plugin | Version | Summary | Skills | Claude Code | Codex / Cursor / Copilot | Antigravity | ZCode | DSH | Qoder | MiniMax Code | Docs |
|---|---:|---|---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|---|
| **[eng-system](packages/eng-system/README_EN.md)** | `1.1.0` | Closed-loop engineering skill suite: orchestrated concurrent routing, hot/cold skeleton bootstrap, graded research, ADRs with kill criteria, architecture specs & optional RFC proposals, milestone setpoints, machine-verifiable Eval feedback, and consistency audits | 8 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | [EN](packages/eng-system/README_EN.md) · [中文](packages/eng-system/README.md) |
| **[brand-kit-maker](packages/brand-kit-maker/README_EN.md)** | `0.2.0` | Interactive brand discovery & sign-off workflow for logo, palette, copy, and typography, with cross-platform Python Pillow & PowerShell 7 brand-kit export | 1 | ✅ | ✅ | ✅ | — | — | — | — | [EN](packages/brand-kit-maker/README_EN.md) · [中文](packages/brand-kit-maker/README.md) |
| **[formal-doc-studio](packages/formal-doc-studio/README_EN.md)** | `0.3.0` | Serious formal document studio (5 themes × 3 presets × zh/en UI): compiles single-source JSON/YAML on demand into Markdown, paginated/continuous offline HTML, portrait/landscape A4 PDF, and mobile long-image PNG (390px@2x) with pre-flight schema validation & 6 automated DOM/SVG layout gates | 1 | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | [EN](packages/formal-doc-studio/README_EN.md) · [中文](packages/formal-doc-studio/README.md) |

> **Why is `brand-kit-maker` scoped to Claude Code, Codex & Antigravity?**
> Its interactive design phase relies on native image generation and visual proof review inside the host session, so it targets Claude Code, Codex, and Antigravity. Export scripts now ship in both cross-platform Python (`Pillow`) and Windows PowerShell 7.

---

## Installation

This repository acts as both the **marketplace source** and the **built plugin distribution**. Add the marketplace once in your host and install the plugins you need.

### Claude Code

```bash
# 1. Add this marketplace (/plugin ... also works inside a session)
claude plugin marketplace add TidaltoLabs/tidalto-plugins

# 2. Install plugins on demand
claude plugin install eng-system@tidalto-plugins
claude plugin install brand-kit-maker@tidalto-plugins
claude plugin install formal-doc-studio@tidalto-plugins
```

### Codex CLI (Agent Plugins 1.0)

```bash
# 1. Add this marketplace
codex plugin marketplace add TidaltoLabs/tidalto-plugins

# 2. Install plugins on demand
codex plugin add eng-system@tidalto-plugins
codex plugin add brand-kit-maker@tidalto-plugins
codex plugin add formal-doc-studio@tidalto-plugins
```

### Cursor / GitHub Copilot

Add this GitHub repository in the host's plugin marketplace panel (reads `.agents/plugins/marketplace.json`) and install `eng-system`, `brand-kit-maker`, or `formal-doc-studio`.

### Google Antigravity (`agy`)

Install directly via the GitHub subdirectory URL (syncs automatically across App / CLI / IDE; re-run the same command to update while preserving enable/disable state):

```bash
agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/antigravity
agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/brand-kit-maker/antigravity
agy plugin install https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/antigravity
```

> **Note**: Always pass the specific plugin subdirectory URL rather than the bare repository root URL to avoid `agy` bulk-scanning `plugins/`.

### ZCode

Open **Plugin Marketplace → Add → Add plugin marketplace** in the ZCode UI, enter `TidaltoLabs/tidalto-plugins`, and install `eng-system` or `formal-doc-studio` (UI only, no CLI; ZCode reads `.claude-plugin/marketplace.json` with higher priority when present alongside root `marketplace.json`).

### Qoder

Qoder's public marketplace is **review-based via its publishing center**; it does not support adding a GitHub repository as a plugin marketplace. The build emits the following ZIP archives (with `.qoder-plugin/plugin.json` directly at the ZIP top level) for local install or review submission:

- `plugins/eng-system/eng-system-<version>-qoder.zip`
- `plugins/formal-doc-studio/formal-doc-studio-<version>-qoder.zip`

- **Local install**: import the corresponding ZIP as a local plugin in Qoder (installs into the user-scope plugin directory);
- **Public marketplace**: once the review passes, search `eng-system` or `formal-doc-studio` in the Qoder plugin marketplace; upgrades follow SemVer through the marketplace.

### MiniMax Code

MiniMax Code has three ways in, and **each one reads a different file from a different place** — point it at the wrong place and the plugin is simply not discovered:

- **Add plugin marketplace**: enter `TidaltoLabs/tidalto-plugins`; the client reads `.agents/plugins/marketplace.json` at the repository root and resolves every entry's `source`;
- **Import from a Git repository**: you must enter **one plugin's product subdirectory** — e.g. `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/eng-system/minimax` or `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/minimax` (the official MiniMax format; each plugin's `.../agent-plugins` and `.../claude` directories are recognized too). **Entering the repository root fails** — the root holds a multi-plugin marketplace catalog, not a plugin package;
- **Local install**: copy `plugins/<plugin>/minimax/` into `~/.minimax/plugins/<plugin>/` (e.g. `eng-system` or `formal-doc-studio`); the Desktop rescans it automatically.

The build emits `plugins/<plugin>/minimax/` (the official package, with `.minimax-plugin/plugin.json` at its root) and the submission ZIP `plugins/<plugin>/<plugin>-<version>-minimax.zip`. The official listing catalog is reachable only through the submission form; once listed, search the plugin name in the plugin marketplace — upgrades follow the official SemVer version.

### DSH (DeepSeek Harness)

```bash
# Install bundles from GitHub (pin a commit or branch until listed on a marketplace)
dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/eng-system/dsh"
dsh plugin --profile web add "git+https://github.com/TidaltoLabs/tidalto-plugins.git#main&path:plugins/formal-doc-studio/dsh"
```

For zero-install usage, see [packages/eng-system/adapters/dsh/README.md](packages/eng-system/adapters/dsh/README.md) and [packages/formal-doc-studio/adapters/dsh/README.md](packages/formal-doc-studio/adapters/dsh/README.md).

---

## Marketplace Manifests & Update Mechanics

| Manifest | Hosts | Artifact Target | Updates |
|---|---|---|---|
| `.claude-plugin/marketplace.json` | Claude Code (also preferred by ZCode) | `plugins/<plugin>/claude/` | SemVer (bumped with each plugin's `VERSION`) |
| `.agents/plugins/marketplace.json` | Codex CLI / Cursor / Copilot | `plugins/<plugin>/agent-plugins/` | SemVer (bumped with each plugin's `VERSION`) |
| `marketplace.json` | ZCode root / official marketplace format | `plugins/<plugin>/zcode/` | SemVer (bumped with each plugin's `VERSION`) |
| Local ZIP / publishing center | Qoder | `plugins/<plugin>/qoder/` (plus `<plugin>-<version>-qoder.zip`) | SemVer (bumped with each plugin's `VERSION`; ZIP rebuilt on every build) |
| Official package / submission ZIP | MiniMax Code | `plugins/<plugin>/minimax/` (plus `<plugin>-<version>-minimax.zip`) | Official marketplace updates by SemVer; a Git import is a snapshot of the commit it resolved and must be re-imported to upgrade; local copies must be re-copied |
| Subdirectory install | Antigravity / DSH | `plugins/<plugin>/antigravity/`, `dsh/` | Antigravity: re-run `agy plugin install`; DSH: track git ref / bundle version |

---

## Repository Layout

```text
tidalto-plugins/
├── README.md                          # Chinese overview
├── README_EN.md                       # English overview (this file)
├── AGENTS.md                          # Contributor & skill authoring rules (Chinese)
├── CHANGELOG.md                       # Marketplace-level changelog
├── LICENSE                            # MIT
├── logos/                             # Marketplace logo assets (logo.svg + 512/256/128 transparent PNGs)
├── .claude-plugin/marketplace.json    # Claude Code (& ZCode preferred) catalog
├── .agents/plugins/marketplace.json   # Codex / Cursor / Copilot catalog
├── marketplace.json                   # ZCode root catalog
├── packages/                          # Single source of truth (one dir per plugin)
│   ├── eng-system/                    # v1.1.0: 8 skills + 16 templates + logos + 7 adapters
│   │   ├── VERSION
│   │   ├── CHANGELOG.md
│   │   ├── README.md / README_EN.md
│   │   ├── skills/
│   │   ├── templates/
│   │   ├── logos/
│   │   └── adapters/
│   ├── brand-kit-maker/               # v0.2.0: brand-kit skill + templates + Python/PS7 scripts + fonts + example + logos + 3 adapters
│   │   ├── VERSION
│   │   ├── README.md / README_EN.md
│   │   ├── skills/
│   │   ├── templates/
│   │   ├── scripts/
│   │   ├── assets/
│   │   ├── examples/
│   │   └── adapters/
│   └── formal-doc-studio/             # v0.3.0: 1 skill + 3 check/scaffold/DOM-audit scripts + 4 templates + logos + 7 adapters
│       ├── VERSION
│       ├── CHANGELOG.md
│       ├── README.md / README_EN.md
│       ├── skills/
│       ├── templates/
│       ├── logos/
│       └── adapters/
├── plugins/                           # Committed build artifacts (generated by scripts/build.sh)
│   ├── eng-system/{agent-plugins,antigravity,claude,minimax,qoder,zcode,dsh}/
│   ├── brand-kit-maker/{agent-plugins,claude}/
│   └── formal-doc-studio/{agent-plugins,antigravity,claude,minimax,qoder,zcode,dsh}/
└── scripts/
    └── build.sh                       # Whole-repo self-check + multi-plugin builder
```

### Design Principles

1. **Single content source**: All hand-written skills, templates, scripts, and assets live under `packages/<plugin>/`. Everything under `plugins/` is generated by `./scripts/build.sh` with a "build artifact, do not edit" banner.
2. **Content vs. adapter separation**: `packages/<plugin>/adapters/<host>/` holds manifests and thin host shells only — never skill prose or templates.
3. **Independent per-plugin versioning**: Each plugin owns its own `packages/<plugin>/VERSION`, and `scripts/build.sh` cross-checks every adapter and marketplace entry against it.

---

## Local Validation & Build

```bash
# Run content, skill, and manifest consistency checks only
./scripts/build.sh check

# Check and rebuild all plugins/<plugin>/<host>/ bundles (runs `agy plugin validate --strict` if `agy` is installed)
./scripts/build.sh
```

See [AGENTS.md](AGENTS.md) before adding a new plugin or editing existing skills.

---

License: [MIT](LICENSE) (third-party assets bundled by individual plugins retain their original licenses, such as the [OFL](packages/brand-kit-maker/assets/fonts/OFL.txt) for Cormorant Garamond in `brand-kit-maker`).
