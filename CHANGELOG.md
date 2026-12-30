---
title: tidalto-plugins 市场变更记录
type: changelog
status: active
updated: 2026-12-30
---

# CHANGELOG

格式遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)。各插件的细粒度变更历史维护在其各自目录下（如 [packages/eng-system/CHANGELOG.md](packages/eng-system/CHANGELOG.md)）。

---

## [Unreleased]

### 变更

- **`brand-kit-maker` 升级至 v0.2.0**：新增跨平台 Python 导出脚本 `scripts/export_brand_kit.py`（macOS / Linux / Windows 通用，基于 Python `>= 3.10` + `Pillow`，与原 PowerShell 7 脚本 100% 等价）并新增 Antigravity 宿主适配（`adapters/antigravity/plugin.json`），支持 Claude Code / Codex / Antigravity
- **`formal-doc-studio` 升级至 v0.3.0**：新增前置数据真源 Schema 校验（`validate_data_schema`：拼写告警 + 必填/枚举/列宽百分比之和硬错误汇总）、中英文界面文案开关（`--lang zh|en` / 数据源 `lang`）及与 `eng-system` 定稿 RFC/`A<N>` 的协同指引。详情见 [packages/formal-doc-studio/CHANGELOG.md](packages/formal-doc-studio/CHANGELOG.md)
- **构建底座 `scripts/build.sh` 升级**：改用 Python `zipfile` 确定性 ZIP 打包（固定时间戳与权限，根治跨插件时间戳污染）、`stage_plugin()` 自动清理 `__pycache__`/`*.pyc`，并新增构建期 Python 3.10 AST 静态检查
- **`eng-system` 升级至 v1.1.0**：在保持 8 技能精简拓扑下，为 `tier: full` 大型/模糊跨模块需求新增可选 `RFC-<NNNN>` 增量提案模式（模板 14 → 16：`rfc.md.tpl` / `rfcs-index.md.tpl`），明确需求歧义收敛、继承与新增硬约束、存量衔接/迁移/回滚方案及 6 条定稿门禁；`mechanical-check.sh` 新增 `accepted` RFC 静态硬门禁（禁残留模糊占位词与未关闭 `阻断` 开放问题）；`eval-gate.sh` 新增 `--check-tamper <base_commit>` 脚本化步骤 0 防篡改审计；`keyword-residue.sh` 补齐终结态 RFC 留痕豁免词；同步 7 个宿主清单与 3 份市场清单。详情见 [packages/eng-system/CHANGELOG.md](packages/eng-system/CHANGELOG.md)
- **`formal-doc-studio` 升级至 v0.2.0**：支持单一 JSON/YAML 数据真源按需组合输出 **Markdown / 分页双轨或无分页流式离线 HTML / A4 竖横版 PDF / 移动端窄屏长图 PNG（`390px@2x`）**；扩充至 **5 套严肃出版主题**（`navy-gold`、`mono-print`、`warm-editorial`、`gov-slate`、`crimson-official`）× **3 种原型**（`plan`、`spec`、`tech-spec`）；升级桌面 `820px` + 移动 `360px` 双套 SVG；修复跨页表头重复与双行架构图连线；新增自适应门禁 4A/4B 与 6 项 DOM/SVG 门禁脚本 `verify_layout.py`（含 SVG 文本碰撞检测与 `--mode mobile`）；同步全部 7 个宿主清单与 3 份市场清单。详情见 [packages/formal-doc-studio/CHANGELOG.md](packages/formal-doc-studio/CHANGELOG.md)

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
