# 视觉令牌、五套主题、多渲染形态与门禁验收手册

本参考手册配套 [SKILL.md](../SKILL.md)，定义 `formal-doc-studio` v0.3.0 的 5 套严肃出版主题令牌、无分页流式网页与移动端窄屏长图规范、`tech-spec` 积木契约、前置 Schema 校验、`zh`/`en` 双语文案开关、桌面/移动双套 SVG 规约及 6 项 DOM/SVG 自动化门禁。

---

## 一、五套严肃出版主题令牌（Theme，全部零外链字体）

| 主题 ID | 中文定位 | 主色 / 辅色 / 强调 | 画布 / 纸面 | 标题字体栈 | 参考体系与适用场景 |
|---|---|---|---|---|---|
| `navy-gold` | 藏蓝细金 | `#0B2545` / `#1E40AF` / `#0F766E`（细金 `#B8860B`） | `#F1F5F9` / `#FFFFFF` | 无衬线 | 央国企立项规划、年度治理方案、合同实施计划 |
| `mono-print` | 黑白印刷 | `#111827` / `#374151` / `#4B5563` | `#F3F4F6` / `#FFFFFF` | 无衬线 | 服务器规格报告、基线审计底稿、激光黑白打印（零彩色依赖） |
| `warm-editorial` | 暖纸衬线 | `#034641` / `#1F4E5F` / `#3B6E48`（暖石 `#8B7E6A`） | `#EFECE6` / `#FBFBFA` | 系统宋体衬线 | 对标 McKinsey/BCG & Tufte CSS；白皮书、战略研判、高管备忘录（打印自动转纯白底省墨） |
| `gov-slate` | 政务青灰 | `#0B0C0C` / `#005EA2` / `#00703C` | `#F3F2F1` / `#FFFFFF` | 无衬线 | 对标 GOV.UK & USWDS；WCAG AAA 高对比，政策简报、安全合规审计、标准解读 |
| `crimson-official` | 绛红典雅 | `#8B1A1A` / `#1C1917` / `#4A5568`（暗金 `#B45309`） | `#F4F0EE` / `#FFFFFF` | 系统宋体衬线 | 政企正式汇报、项目结项验收书、专项评审意见书（双红线抬头） |

> 5 套主题通过 CSS 变量驱动，可与 3 种原型（`plan` / `spec` / `tech-spec`）任意正交组合；系统衬线栈为 `"Songti SC", "STSong", "Noto Serif CJK SC", "Source Han Serif SC", Georgia, serif`。

---

## 二、五种输出与渲染形态规范

| 形态 | 触发参数 | 核心排版特征 |
|---|---|---|
| **1. 同源 Markdown** | `--out-md` | 纯文本审阅底稿，零平台专有语法，数字与锚点同 HTML/PDF/长图严格一致 |
| **2. 分页双轨 HTML** | `--out-html --html-layout paginated`（默认） | 桌面 `.page` 白卡（`max-width: 960px`）+ `224px` Sticky 目录 + ScrollSpy + 打印按钮；`@media print` 自动切回 A4 紧凑印刷（`7.5–8.1pt`），补齐 `thead` 重复表头与 `tr { break-inside: avoid; }` |
| **3. 无分页流式 HTML** | `--out-html --html-layout web` | 单张连续长画布 `.web-article`（无卡片阴影断层）、顶部固定 `3px` 阅读进度条、`plan` 目录页码自动转为可点击章内跳转链接；按 `Cmd+P` 依然自动按章分页还原 A4 印刷 |
| **4. A4 竖/横版 PDF** | `--out-pdf --orientation portrait\|landscape` | 首选无头 Chrome（回退 `weasyprint` / `playwright`）；横版适合宽矩阵规格表，若配置 `checks.expected_pages_landscape` 则精确校验页数 |
| **5. 移动端窄屏长图 PNG** | `--out-mobile-png`（+ 可选 `--out-mobile-html`） | 默认 CSS 宽 `390px` × `DPR 2.0` → **`780px` 宽高清 PNG**（落在微信免糊压缩甜点区 `750–828px`）；`>= 4` 列宽表自动渲染为 `.mob-rec-card` 键值信息卡；全部 SVG 自动切至 `viewBox="0 0 360 H"` 纵向版；`--mobile-split auto` 在总高 `> 4800px` 时自动按章切分为 `<stem>_01.png, 02.png...` 并附微页标 |

> `@media screen` 硬字号底线：正文 `15px`（`line-height: 1.65`）、章节大标题 `21px`、`h3 15px`、标准表 `13.5px`、紧凑表 `13px`、表内 `code 12px`、所有徽章/图注/页脚严格 `>= 12px`；深色表头内 `code` 采用半透明白底白字细边框。

---

## 三、`tech-spec` 声明式章节积木契约

`sections` 数组每项自动生成独立章节与左侧目录锚点，支持：
- `lead_box`（`label`, `text`）、`paragraph`（`text`）
- `kpi_strip`（`items: [{ label, value, note }]`）
- `formula_box`（`label`, `formula`, `note`）
- `table`（`title`, `headers`, `col_widths`, `aligns`, `compact`, `rows`）：支持反引号 `` `code` `` 及徽章对象 `{ "pill": "...", "kind": "st|dec|prio", "tone": "ok|warn|info|neutral" }`；移动端 `>= 4` 列自动转为键值信息卡
- `cards_2col` / `cards_3col`（`cards: [{ title, tone, body, items }]`）
- `callout`（`tone: warn|info|ok`, `title`, `text`）
- `list`（`title`, `items`）
- `svg`（`kind: pipeline|compare|architecture|gantt|workload|raw`）：`raw` 严格拦截 `<script>`、`<foreignObject>`、`on*=` 与 `javascript:`

---

## 四、桌面与移动端双套 SVG 硬规约

- **桌面 SVG**：统一 `viewBox="0 0 820 H"`，全部 `<text>` 显式 `font-size >= 11`；
  - `svg_architecture`：完整展示最多 5 条 bullets 不截断，动态计算卡片高度，2×2 双行排布时最底行正交连至底座零悬空；
  - `svg_workload_dual` / `svg_compare`：上下堆叠全宽 + 独立图例行 + 数值右列对齐；
  - `svg_pipeline`：蛇形正交零交叉箭头。
- **移动端 SVG**：统一 `viewBox="0 0 360 H"`，全部 `<text>` 显式 `font-size >= 11`（`2×` DPR 实测 `22–24px` 物理像素），纵向单列堆叠与双行进度/对比条，超长说明自动双行折行。

---

## 五、编译期门禁与 6 项 DOM/SVG 自动化验收

### 编译期（`build_doc.py`）
0. **前置 Schema 校验**：校验 `theme`/`preset`/`lang` 枚举、必填结构、`tech-spec` `block.type` 白名单、表格 `col_widths` 列数与百分比之和 `<= 100.5%`、每行单元格列数，并对未知顶层/block 键发出拼写告警；
1. **门禁 1**：`plan` 多向算术一致 / `spec` & `tech-spec` 结构完整；
2. **门禁 2**：`required_anchors` 在 Markdown 与 HTML 中 100% 互印证；
3. **门禁 3**：`forbidden_literals` 与 `forbidden_regex` 零命中；
4. **门禁 4A（桌面 + 移动 HTML）**：零外链（`<link>/<script>/<img>/url()`）、全部 `<a href="#id">` 锚点全命中、SVG 数量与 `<text font-size >= 11>` 扫描；
5. **门禁 4B（PDF）**：竖版断言 `checks.expected_pages`，横版若配置 `checks.expected_pages_landscape > 0` 则精确断言。

### 浏览器机验（`verify_layout.py --mode desktop|mobile`）
1. 整页 `scrollWidth <= innerWidth`；
2. 全部表格 `right <= 容器内容右边界` 且 `.tbl-wrap` 零横向溢出；
3. 全部徽章/状态标签零溢格；
4. 常规文本 computed `fontSize >= 12px`（`code >= 11.5px`）；
5. 全部内联 SVG `<text>` 实测缩放像素 `>= 11px` 且不越出所属 `<svg>`；
6. **同张 SVG 内任意两段可见 `<text>` 包围盒零重叠碰撞**（内缩 `1.5px` 容差排除抗锯齿边缘）。

```text
[ ] 桌面 HTML（paginated 或 web）通过 verify_layout.py --mode desktop 全部 6 项指标
[ ] 移动端 HTML 通过 verify_layout.py --mode mobile 全部 6 项指标
[ ] 移动端 PNG 宽 780px（390px@2x），无面条表、无蚂蚁字、微信直看清晰
[ ] A4 PDF 竖版/横版跨页长表表头正常重复、无单元格截断、无孤页溢出
[ ] 5 套主题对比度清晰，无营销词、无凭据、无内部代号、无外链
```
