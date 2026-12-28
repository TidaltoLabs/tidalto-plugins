---
title: tidalto-plugins 市场变更记录
type: changelog
status: active
updated: 2026-12-28
---

# CHANGELOG

格式遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)。各插件的细粒度变更历史维护在其各自目录下（如 [packages/eng-system/CHANGELOG.md](packages/eng-system/CHANGELOG.md)）。

---

## [Unreleased]

### 新增

- **新插件 `formal-doc-studio` v0.1.0**（`packages/formal-doc-studio/`）：面向技术规划书、立项方案与资源规格汇报的严肃正式文档编排插件，内建 `navy-gold`（藏蓝细金正式立项规划）与 `mono-print`（黑白印刷严肃规格汇报）双主题模板、参数化矢量 SVG 图表、四道程序化强门禁与零依赖 Python 环境/PDF 引擎/依赖检查脚本 `check_env.py`，同源产出 Markdown 与 A4 竖版 PDF；完整覆盖全部 7 个宿主适配；详情见 [packages/formal-doc-studio/CHANGELOG.md](packages/formal-doc-studio/CHANGELOG.md)

### 变更

- **仓库升级为多插件市场 `TidaltoLabs/tidalto-plugins`**（原 `TidaltoLabs/eng-system`）：
  - 手写源码统一迁入 `packages/<plugin>/`，构建产物统一输出到 `plugins/<plugin>/<host>/`
  - 市场清单（`.claude-plugin/marketplace.json`、`.agents/plugins/marketplace.json`、`marketplace.json`）顶层 `name` 统一改为 `tidalto-plugins`
  - `scripts/build.sh` 升级为多插件自动发现、全清单一致性校验与分宿主构建
  - 重写中英文根 `README.md` / `README_EN.md` 与 `AGENTS.md`

### 修复

- **MiniMax Code 安装指引纠正**：客户端「从 Git 仓库导入」按插件包根读取清单（包根 `plugin.json` / `.minimax-plugin/plugin.json` / `.claude-plugin/plugin.json` / `.codex-plugin/plugin.json`），仓库根只有市场清单时导入必然失败——本仓库根目录是多插件市场清单，填仓库根会报「找不到插件清单」。根 `README.md` / `README_EN.md` 与 `packages/eng-system/adapters/minimax/README.md` 改为给出「添加插件市场 / 从 Git 仓库导入产物子目录 / 本地复制」三条路径与确切导入地址

### 新增

- **`eng-system` 升级至 v1.0.0（闭环控制与机验 Eval 范式重构，破坏性升级）**：新增独立技能 `eng-eval`（含 `templates/eval-spec.md.tpl` 与可选执行器 `eval-gate.sh`），全面引入 L1–L4 真实度分级、独立 Verifier（Generator ≠ Verifier）、4 条收敛熔断器、并发 Worktree/Shard 写权与单点整合协议、热文档冷归档治理与探索期轻量锁，并修复模板与 `mechanical-check.sh` 自身不一致；完整破坏性变更与 `0.3.x → 1.0.0` 迁移指引见 [packages/eng-system/CHANGELOG.md](packages/eng-system/CHANGELOG.md)
- `eng-system` 升级至 **v0.3.6**：新增 MiniMax Code 宿主适配（`packages/eng-system/adapters/minimax/.minimax-plugin/plugin.json` → `plugins/eng-system/minimax/`），`scripts/build.sh` 同步产出官方市场投稿用 `eng-system-<version>-minimax.zip`（ZIP 顶层直接为 `.minimax-plugin/`）并新增 MiniMax 清单规范自检；`eng-system` 完整历史见 [packages/eng-system/CHANGELOG.md](packages/eng-system/CHANGELOG.md)
- **`brand-kit-maker` 升级至 v0.1.2**：新增暖色调色卡扇形设计风格图标 `packages/brand-kit-maker/logos/`（`logo.svg` + 512/256/128 透明底 PNG），补齐 Claude Code / Codex 清单与 `.claude-plugin/marketplace.json` 的图标声明，并升级双语 README 头部
- **新插件 `brand-kit-maker` v0.1.1**（`packages/brand-kit-maker/`）：承接面向具备原生生图能力的 **Claude Code** 与 **Codex** 的品牌制作套件插件（含 `brand-kit` 技能、需求/交付参考、PowerShell 7 导出脚本、Cormorant Garamond 字体及 Ravn Kolchis 案例）
- `eng-system` 升级至 **v0.3.5**：新增 Qoder 宿主适配（`packages/eng-system/adapters/qoder/.qoder-plugin/plugin.json` → `plugins/eng-system/qoder/`），`scripts/build.sh` 同步产出提审用 `eng-system-<version>-qoder.zip`（ZIP 顶层直接为 `.qoder-plugin/`）；`eng-system` 完整历史见 [packages/eng-system/CHANGELOG.md](packages/eng-system/CHANGELOG.md)，并同步更新全部仓库链接与安装路径至 `TidaltoLabs/tidalto-plugins`
