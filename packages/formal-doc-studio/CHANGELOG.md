# Changelog · formal-doc-studio

本插件遵循语义化版本（SemVer）；版本真源为本目录 `VERSION`。

## 0.1.0 (2026-12-28)

### 新增
- 首发严肃正式文档编排插件 `formal-doc-studio`，标准化产出 **同源 Markdown + A4 竖版 PDF**。
- 内建双主题设计体系：
  - `navy-gold`（藏蓝细金正式立项与治理规划风）：独立正式封面、点线目录、一页一策六要素里程碑、工作量×角色矩阵、附表与结语；
  - `mono-print`（黑白印刷严肃规格汇报风）：高对比灰度表头、斑马纹明细表、边界对照卡、调优与前置协同清单，专为激光黑白打印优化。
- 新增 `skills/formal-doc-studio/scripts/check_env.py`：零依赖 Python 3 环境检测工具，支持 `uv` / `conda` / `.venv` 环境识别与切换提示，分级探测 Chrome/Chromium/Edge 与 `weasyprint` / `playwright` 及可选依赖包安装建议。
- 新增 `skills/formal-doc-studio/scripts/scaffold_doc.py` 与 `templates/build_doc.py.tpl`：支持一键初始化模板工程、三类参数化矢量 SVG 图表（架构图、甘特排期图、双联工作量分布图）与四道程序化门禁（多向算术校验、锚点互印证、禁用词/凭据/报价词拦截、PDF 精确页数断言）。
- 完整提供 7 个宿主适配清单（Claude Code、Agent Plugins / Codex / Cursor / Copilot、Antigravity、ZCode、Qoder、MiniMax Code、DSH）。
