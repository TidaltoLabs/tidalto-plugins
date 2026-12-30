---
name: formal-doc-studio
description: 编写严肃、保守、严谨的技术规划书、立项方案、资源规格与架构评审报告；单一 JSON/YAML 真源按需同源产出 Markdown、零外链双轨/无分页 HTML、A4 竖横版 PDF 与移动端窄屏长图 PNG（390px@2x），内置 5 套出版主题、3 种原型、环境检查及 6 项 DOM/SVG 自动化门禁。适用于正式对外汇报、立项、规格与评审文档；不用于闲聊简报、海报、PPT 或交互原型。
---

# formal-doc-studio · 严肃正式文档编排技能

**一句话解决的问题**：把零散技术材料收敛为**单一结构化数据真源（JSON / YAML）**，按「5 套严肃主题 × 3 种文档原型 × 多输出形态」正交组合，同源编译出零漂移的 **Markdown / 分页双轨或无分页流式 HTML / A4 竖横版 PDF / 移动端窄屏高清长图 PNG**，并经内容与 6 项 DOM/SVG 自动化门禁验收。

> **资源路径约定**：以下路径均以**本技能目录上两级**（`../../`）为插件根；若宿主提供插件根路径变量，优先使用宿主变量。所有脚本统一使用 `python3 <脚本>` 显式解释器调用（兼容无执行位打包宿主）。

---

## 一、执行流程（必须按序推进）

### 步骤 1：按目标载体执行环境检查（强制前置）

```bash
# 仅产出 Markdown 和/或离线 HTML（零浏览器/PDF 引擎依赖，只需 Python >= 3.10）
python3 skills/formal-doc-studio/scripts/check_env.py --mode html

# 需要导出 A4 PDF、移动端长图 PNG 或运行 verify_layout.py（默认模式）
python3 skills/formal-doc-studio/scripts/check_env.py --mode pdf
```

- 要求 Python `>= 3.10`；macOS 系统 Python 3.9 时按提示切换至 `uv`、`conda` 或项目 `.venv`。
- **`--mode html`**：只要 Python `>= 3.10` 即就绪（退出码 `0`）。
- **`--mode pdf` / `all`**：至少具备 Chrome / Chromium / Edge（首选，零 pip 依赖），或 `weasyprint`（仅 PDF）/ `playwright`。
- 可选增强包：`pypdf`（精确 PDF 页数校验，缺失时正则兜底）、`Pillow`、`PyYAML`（支持 `.yaml`/`.yml` 真源）。
- **判定规则**：退出码为 `0` 方可进入步骤 2；退出码为 `2` 时原样展示切换或安装命令，禁止静默跳过目标载体或用纯 HTML 冒充 PDF。

### 步骤 2：选定「原型 × 主题 × 形态」并初始化脚手架

| 维度 | 可选值 | 适用说明 |
|---|---|---|
| **原型 `--preset`** | `plan` / `spec` / `tech-spec` | `plan`（立项规划/里程碑/人月矩阵）；`spec`（多档位资源规格/边界对照）；`tech-spec`（声明式 8 类积木架构与评审报告） |
| **主题 `--theme`** | `navy-gold`（藏蓝细金） | 央国企立项规划、年度治理方案、合同实施计划 |
| | `mono-print`（黑白印刷） | 服务器规格报告、基线审计底稿、激光黑白打印（零彩色依赖） |
| | `warm-editorial`（暖纸衬线） | 咨询白皮书、战略研判、高管备忘录（象牙纸面 + 森林墨绿 + 宋体标题） |
| | `gov-slate`（政务青灰） | 政策简报、安全合规审计、标准解读（对标 GOV.UK/USWDS，高对比） |
| | `crimson-official`（绛红典雅） | 政企正式汇报、项目结项验收书、专项评审意见书（深绛红双线 + 宋体标题） |
| **HTML 形态 `--html-layout`** | `paginated`（默认） / `web` | `paginated` 分页白卡对照印刷态；`web` 无分页连续流式长画布 + 顶部阅读进度条 + 可点击目录跳转 |
| **PDF 方向 `--orientation`** | `portrait`（默认） / `landscape` | 宽矩阵表可切换 `landscape` A4 横版 |
| **移动长图 `--out-mobile-png <路径>`** | 配合 `--mobile-split auto\|none\|section` | 默认 `390px@2x=780px` 宽（微信防糊甜点区），宽表自动转键值信息卡、SVG 切 `360px` 窄画布版，超 `4800px` 自动按章切图 |

一键初始化（兼容旧参数：省略 `--preset` 时自动映射 `mono-print→spec`，其余→`plan`）：

```bash
python3 skills/formal-doc-studio/scripts/scaffold_doc.py \
  --out ./target-doc \
  --preset tech-spec \
  --theme warm-editorial \
  --html-layout web \
  --formats md,html,pdf,mobile-png
```

### 步骤 3：填充单一数据真源（JSON 或 YAML）

所有内容写入 `doc_data.json`（或同结构 `.yaml`/`.yml`，需已安装 `PyYAML`），**严禁手工修改生成产物**。编译前会自动执行**前置 Schema 校验**（拦截缺失必填字段、未知 `block.type`、表格 `col_widths` 列数不匹配或百分比之和超 `100%`，并警告未知拼写字段）。可通过数据源顶层 `"lang": "zh" | "en"` 或 CLI `--lang zh|en` 切换界面外壳文案（默认 `zh`；当前 `en` 完整覆盖 `tech-spec` 外壳与通用导航/打印页脚，`plan`/`spec`/Markdown 正文固定标签暂以中文为主）。五套主题令牌、双轨与无分页网页规范、移动端重排策略、`tech-spec` 积木契约及 SVG 硬规约见 [references/style-and-gates.md](references/style-and-gates.md)。

> **与 `eng-system` 轻量协同**：若项目使用 `eng-system` 维护定稿的 `RFC-<NNNN>` 或 `A<N>` 架构规格，需要正式对外汇报/评审签字版时，可将核心内容映射到本插件 `tech-spec` 原型导出双轨 HTML / A4 PDF / 移动端长图（零代码耦合）。

### 步骤 4：按需组合编译与自适应强门禁

```bash
# 仅 MD + 无分页流式 HTML（零浏览器依赖）
python3 ./target-doc/build_doc.py \
  --data ./target-doc/doc_data.json \
  --out-md ./target-doc/report.md \
  --out-html ./target-doc/report.html \
  --html-layout web

# 四载体全出（MD + 离线 HTML + A4 竖/横版 PDF + 移动端窄屏长图 PNG）
python3 ./target-doc/build_doc.py \
  --data ./target-doc/doc_data.json \
  --out-md ./target-doc/report.md \
  --out-html ./target-doc/report.html \
  --out-pdf ./target-doc/report.pdf \
  --out-mobile-png ./target-doc/report_mobile.png \
  --out-mobile-html ./target-doc/report_mobile.html \
  --mobile-split auto \
  --formats md,html,pdf,mobile-png
```

编译期自动执行门禁 1（算术/结构）、门禁 2（锚点双端互印证）、门禁 3（禁用词/凭据/正则拦截）、门禁 4A（桌面与移动 HTML 零外链/锚点全命中/SVG `<text font-size >= 11>`）与门禁 4B（竖版校验 `expected_pages`；横版仅在配置 `expected_pages_landscape` 时校验）。

### 步骤 5：6 项自动化 DOM/SVG 门禁与视觉抽检

```bash
python3 skills/formal-doc-studio/scripts/verify_layout.py \
  --html ./target-doc/report.html --mode desktop --screenshot-dir ./target-doc/shots
python3 skills/formal-doc-studio/scripts/verify_layout.py \
  --html ./target-doc/report_mobile.html --mode mobile
```

断言 6 项硬指标：整页零横向滚动、表格零破容器与 `.tbl-wrap` 零溢出、徽章零溢格、屏显字号 `>= 12px`（`code >= 11.5px`）、SVG 实测像素 `>= 11px` 且零越界、**同张 SVG 内任意两段 `<text>` 包围盒零重叠碰撞**（无浏览器时默认返回退出码 `3`，`--allow-skip` 才返回 `0`）。最后抽检关键章节截图 / 移动端长图 / PDF 页面，发现瑕疵只改源数据或模板重跑复验。

---

## 二、可判真伪的核心判据

| 维度 | 合格判据（必须全部满足） | 不合格判据（命中任一即驳回） |
|---|---|---|
| **单一真源** | 仅维护一份 JSON/YAML + `build_doc.py`，按需重跑 MD/HTML/PDF/长图 | 手改生成产物导致多端数字或口径漂移 |
| **零外链离线交付** | 零 CDN/外链字体/JS/CSS；打印态自动隐藏侧栏与进度条 | 引入外链资源导致内网/离线白屏或错版 |
| **主题与形态适配** | 5 套主题全部通过 CSS 变量驱动，无衬线/衬线零外链字体；`web` 态无假纸质页码 | 暗黑花哨渐变、跨主题硬编码色彩或在无分页网页残留假页码 |
| **移动端窄屏可读** | `390px@2x=780px` 宽图；`>=4` 列宽表转键值卡；SVG 切 `360px` 窄画布版且无面条表/蚂蚁字 | 直接把 `1280px` 桌面网页缩窄截图导致文字糊成灰点 |
| **SVG 质量** | 桌面 `viewBox="0 0 820 H"`、移动 `viewBox="0 0 360 H"`，全 `font-size >= 11`，零悬空连线、零碰撞 | 静默截断条目、双行卡片悬空、字号 `< 11` 或标签重叠 |
| **脱敏与排版门禁** | 零凭据/内网地址/业务耦合；门禁 1–4A/4B 全绿；`verify_layout.py` 6 项全 PASS | 徽章溢格、长表丢表头断单元格、整页横向滚动或孤页溢出 |

---

## 三、反模式表

| 常见错法 | 造成后果 | 正确做法 |
|---|---|---|
| 仅需 MD + HTML 却强行要求安装浏览器/PDF 引擎 | 无浏览器容器无故卡死 | 运行 `check_env.py --mode html` 并仅传 `--out-md` / `--out-html` |
| 直接把桌面 HTML 缩窄到 `390px` 截长图 | 6 列宽表变竖排面条、横版 SVG 缩成 `5px` 蚂蚁字、微信强压变糊 | 使用 `--out-mobile-png` 专用窄屏管线（宽表转键值卡 + `360px` 窄 SVG + `780px` 甜点宽度） |
| `svg_architecture` 仅给第一行连线或硬切 `bullets[:3]` | 2×2 双行下半部悬空、丢失第 4–5 条要点 | 按实际条目动态算高并连接最底行至底座 |
| 仅测桌面 `1280×800` 忽略 SVG 文字碰撞 | 漏检图例与折线徽标重叠 | 使用升级后的 `verify_layout.py`（含第 6 项碰撞检测与 `--mode mobile`）并抽检截图 |
| 在离线 HTML 引入 Google Fonts 或 CDN 脚本 | 政企内网/离线打开失效 | 严守系统衬线/无衬线字体栈与原生内联 JS |

---

## 四、交付前自检清单

- [ ] 已按目标载体运行 `check_env.py --mode html` 或 `--mode pdf` 且退出码为 `0`
- [ ] 已选定合适的 `--preset`、`--theme`（5 套之一）、`--html-layout`、`--orientation`
- [ ] 所有数据、日期与结论来自核实真源，零敏感凭据与无关业务内容
- [ ] `build_doc.py` 门禁 1/2/3/4A/4B 全部通过
- [ ] 输出 HTML（桌面/移动）已跑 `verify_layout.py` 且 6 项硬指标全 PASS（无浏览器时完成人工核查）
- [ ] 已抽检关键桌面截图 / 移动长图（`780px` 宽清晰可读）/ PDF 页面无溢页与碰撞
- [ ] 最终交付路径清晰完整（无 `.docx` 或未授权外链）
