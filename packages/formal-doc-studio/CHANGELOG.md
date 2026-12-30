# Changelog · formal-doc-studio

本插件遵循语义化版本（SemVer）；版本真源为本目录 `VERSION`。

## 0.3.0 (2026-12-30)

### 新增
- **前置数据真源 Schema 校验（`validate_data_schema`）**：`build_doc.py.tpl` 在渲染前一次性汇总校验 `theme`/`preset`/`lang` 枚举、必填字段、`tech-spec` `block.type` 白名单、表格 `col_widths` 长度/百分比之和（`<= 100.5%`）与每行列数，并对未知顶层/block 键输出拼写 `[WARN]` 提示。
- **中英文界面文案开关（`--lang zh|en`）**：数据源顶层新增可选 `"lang": "zh" | "en"`，CLI `build_doc.py.tpl` 与 `scaffold_doc.py` 同步新增 `--lang zh|en`（默认 `zh`），覆盖 `<html lang>`、侧栏目录、打印按钮、`@page` 页码、移动端切片徽章、文末落款与关键元数据标签。
- **跨插件协同说明**：在 `SKILL.md` 注明与 `eng-system` 定稿 `RFC-<NNNN>` / `A<N>` 的轻量协作路径（零代码耦合）。

### 变更
- 同步更新 7 个宿主适配清单、3 份根市场清单、文档与参考手册至 `0.3.0`。

## 0.2.0 (2026-12-30)

### 新增
- **多载体按需组合输出（CLI 与环境检查解耦）**：`build_doc.py.tpl` 解除 `--out-md` 与 `--out-pdf` 强制同传限制，新增 `--out-html`（离线自包含单文件 HTML）与 `--formats`（`md`/`html`/`pdf` 任意组合）；仅输出 `MD + HTML`（或纯 `HTML`）时零浏览器/PDF 引擎依赖，纯 Python `>= 3.10` 标准库即可编译；同时补齐 `playwright` PDF 渲染回退实现。
- **`check_env.py --mode html|pdf|all`**：默认 `pdf` 保持向后兼容；`--mode html` 只要 Python `>= 3.10` 即判定就绪（退出码 `0`）。
- **屏显 + 印刷双轨离线 HTML（零 CDN / 零外链）**：
  - `@media screen`：桌面舒适字号（正文 `15px`、章节大标题 `21px`、`h3 15px`、标准表 `13.5px`、紧凑表 `13px`、表内 `code 12px`、所有徽章/图注/页脚严格 `>= 12px`）、左侧 Sticky 目录（`224px`，原生轻量 JS 实现 ScrollSpy 与窄屏折叠）、屏显专属「打印 / 另存 PDF」按钮、`.tbl-wrap` 防溢出容器、深色表头内 `code` 反白样式；
  - `@media print`：隐藏侧栏与工具栏，自动切回 A4 竖版紧凑印刷字号与精确分页，确保浏览器 `Cmd+P` 与无头 Chrome 打印一致。
- **「视觉主题 × 文档原型」解耦 + 新增 `tech-spec` 通用原型**：新增 `templates/doc_data.tech-spec.json.tpl`，支持声明式章节积木（`lead_box`、`kpi_strip`、`formula_box`、`table`、`cards_2col`/`cards_3col`、`callout`、`list`、`svg`）；`plan`、`spec`、`tech-spec` 均可自由搭配 `navy-gold` 或 `mono-print` 配色；`scaffold_doc.py` 新增 `--preset` 与 `--formats` 并保持旧 `--theme` 自动映射兼容。
- **YAML 数据真源支持**：`build_doc.py.tpl` 自动识别 `.json` 与 `.yaml`/`.yml`（未装 `PyYAML` 时给出清晰安装提示）。
- **5 套严肃出版主题（全部零外链字体）**：在原有 `navy-gold`（藏蓝细金）与 `mono-print`（黑白印刷）基础上，新增对标 McKinsey/BCG & Tufte CSS 的 `warm-editorial`（暖纸衬线，宋体标题 + 森林墨绿 + 打印转纯白）、对标 GOV.UK/USWDS 的 `gov-slate`（政务青灰，WCAG AAA 高对比）以及政企汇报风 `crimson-official`（绛红典雅，双红线 + 宋体标题）。
- **无分页流式网页与 A4 横版 PDF**：新增 `--html-layout web`（连续单画布 + 顶部阅读进度条 + `plan` 目录页码转章内可点击跳转，`Cmd+P` 仍自动按章分页）与 `--orientation landscape`（A4 横版宽表打印，支持可选 `checks.expected_pages_landscape`）。
- **移动端窄屏无分页长图 PNG（`--out-mobile-png` / `mobile-png`）**：默认 `390px@2x=780px` 高清宽图（落在微信免糊甜点区）；`>= 4` 列宽表自动重排为移动端键值信息卡（`.mob-rec-card`）；全部内置 SVG 提供 `viewBox="0 0 360 H"` 纵向窄画布版；支持 `--mobile-split auto|none|section` 智能切图（超 `4800px` 自动按章切分并附微页标）。
- **自动化 DOM/SVG 6 项硬指标门禁 `verify_layout.py`**：升级支持 `--mode desktop|mobile`，并新增**第 6 项：同张 SVG 内任意两段可见 `<text>` 包围盒零重叠碰撞检测**。

### 修复
- 修复 `svg_architecture` 在 3–4 条主线（`2×2`）时第二行卡片悬空无连线及静默截断 `bullets[:3]` 的问题（动态算高展示最多 5 条要点，最底行正交连至底座）。
- `@media print` 补齐 `thead { display: table-header-group; }`、`tfoot { display: table-footer-group; }` 与 `tr { break-inside: avoid; }`，防止长表跨页丢失表头或切断单元格。
- `raw` SVG 安全过滤追加拦截 `<foreignObject>`，CSS `@page` 字符串转义补充 `\r`。

### 变更
- **内置 SVG 桌面可读性升级**：全部内置 SVG 桌面版统一为 `viewBox="0 0 820 H"`、移动版统一为 `viewBox="0 0 360 H"`，全部 `<text>` 强制显式 `font-size >= 11`。
- **门禁 4 按输出格式自适应**：新增门禁 4A（桌面与移动 HTML 静态零外链、目录锚点全命中、SVG 数量与 `<text font-size >= 11>` 扫描），保留门禁 4B（PDF 精确页数断言）。
- 同步更新 `SKILL.md`、`references/style-and-gates.md`、7 个宿主适配清单与 3 份市场清单至 `0.2.0`。

## 0.1.0 (2026-12-28)

### 新增
- 首发严肃正式文档编排插件 `formal-doc-studio`，标准化产出 **同源 Markdown + A4 竖版 PDF**。
- 内建双主题设计体系：
  - `navy-gold`（藏蓝细金正式立项与治理规划风）：独立正式封面、点线目录、一页一策六要素里程碑、工作量×角色矩阵、附表与结语；
  - `mono-print`（黑白印刷严肃规格汇报风）：高对比灰度表头、斑马纹明细表、边界对照卡、调优与前置协同清单，专为激光黑白打印优化。
- 新增 `skills/formal-doc-studio/scripts/check_env.py`：零依赖 Python 3 环境检测工具，支持 `uv` / `conda` / `.venv` 环境识别与切换提示，分级探测 Chrome/Chromium/Edge 与 `weasyprint` / `playwright` 及可选依赖包安装建议。
- 新增 `skills/formal-doc-studio/scripts/scaffold_doc.py` 与 `templates/build_doc.py.tpl`：支持一键初始化模板工程、三类参数化矢量 SVG 图表（架构图、甘特排期图、双联工作量分布图）与四道程序化门禁（多向算术校验、锚点互印证、禁用词/凭据/报价词拦截、PDF 精确页数断言）。
- 完整提供 7 个宿主适配清单（Claude Code、Agent Plugins / Codex / Cursor / Copilot、Antigravity、ZCode、Qoder、MiniMax Code、DSH）。
