---
title: 变更记录
type: changelog
status: active
updated: 2026-12-30
---

# CHANGELOG

格式遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)。

---

## [Unreleased]

## [1.1.0] - 2026-12-30

### 新增

- **可选大型变更提案模式 `RFC-<NNNN>`（模板总数 14 → 16，保持 8 技能架构不膨胀）**：
  - 新增 `templates/rfc.md.tpl`（八段确定性契约结构：背景与需求歧义收敛表 / 继承与新增规则硬约束 / 与存量系统的完整衔接·兼容·迁移·回滚方案 / 仅写 Delta 的 DDL 与接口契约 / 备选方案·放弃代价与 Kill Criteria / 下游 `A<N>` 回写与 `M<NN>` 拆解映射 / 阻断开放问题归零 / 评审与定稿决议）与 `templates/rfcs-index.md.tpl`（状态流转与清单索引）
  - `eng-architecture` 新增 §六「可选：大型需求 RFC 增量提案模式」，明确 `tier: full` 量级触发判据（`exploration`/`tool` 档与 0→1 首次立基线禁用 RFC）、6 条定稿硬门禁（`draft`/`in-review` → `accepted`）、状态机闭环（落地后回写 `A<N>` 校准节并标 `implemented` 封存）及与 `D<N>` 的防双写界限
  - `eng-system`、`.eng-pending/` 暂存协议（新增 `M<NN>-rfc-<slug>.md` / `RFC-PENDING-M<NN>-<slug>`）、`eng-decision`、`eng-milestone`、`eng-research` §五 fan-out 回写、`eng-audit` 与 `eng-bootstrap` 全链路对齐
- **模板与枚举扩展**：`AGENTS.md.tpl` 目录树补可选 `rfcs/` 并扩展 `type: rfc` 及 `status` 枚举（`in-review | implemented | rejected | withdrawn`）；`ROADMAP.md.tpl` 与 `architecture-index.md.tpl` 补防双写索引与回写说明

### 变更

- **机械脚本兼容可选 `docs/rfcs/` 与定稿硬门禁**：`number-inventory.sh` 与 `mechanical-check.sh` 支持联合 `docs/archive/` 校验 4 位补零 `RFC-<NNNN>` 重号/断号与扩展 `frontmatter` 枚举；无 `docs/rfcs/` 时零报错；不对正文裸词 `RFC-[0-9]+` 报错以避免误伤 IETF 标准号；对 `type: rfc` 且 `status: accepted` 的文件自动阻断未关闭 `阻断` 开放问题与模糊占位词（`TBD`/`待定`/`待补充`/`待讨论`/`视情况`）
- **独立 Verifier 步骤 0 防篡改审计脚本化**：`eval-gate.sh` 新增 `--check-tamper <base_commit>`（可单独执行或与清单联合执行），自动拦截契约/Eval 修改与新增 Mock/`SKIP:` 嫌疑（一票否决，退出码 `1`）；`keyword-residue.sh` 留痕词表补齐 `rejected`/`withdrawn`/`implemented`/`否决`/`撤回`
- 全量同步 `scripts/build.sh` 模板白名单、7 个宿主清单、3 份市场清单与中英文 README 至 **v1.1.0**（8 技能 / 16 模板）

## [1.0.0] - 2026-12-23

### 破坏性变更

- **从「开环人工重文档瀑布」彻底升级为「闭环控制 + 可机验 Eval 负反馈 + 异步并发托管」范式**：
  - **主验收门禁切换**：废除「代码行覆盖率 ≥80%/75%/100%」作为里程碑唯一硬门禁，覆盖率降级为辅助观察信号；主门禁切换为 `eng-eval` 的 L1–L4 真实运行机验契约（涉及 IO/外部依赖必须含 L2+ 真实验证，禁止纯 Mock 冒充）与独立 Verifier（Generator ≠ Verifier）实测证据。
  - **里程碑模板结构精简（九段 → 七段）**：`templates/milestone.md.tpl` 升级为「目标与设定点 / 非目标与止损条件 / 前置探查与并发写权 Shard / 交付物 / 机验 Eval 契约 / 风险、Schema 变更与熔断条件 / 独立 Verifier 验收记录」，无库表变更或无外部未知能力时按需省略空表。
  - **`AGENTS.md.tpl` 移除僵化过程微操并加装冷热约束**：删除「新增任何第三方依赖前必须写 ADR」「单函数不超过 80 行」等过程微操条款，新增热文档软上限（`AGENTS.md` ≤200 行）与 `docs/archive/` 冷归档约定。
  - **`eng-audit` 拆分机械自愈与逻辑裁决**：机械一致性问题不再默认强制停等二阶段审批，支持自主修复并重跑脚本归零；逻辑结论矛盾仍严格坚持「阶段一报告 / 阶段二修复」。
  - **从 `0.3.x` 迁移指南**：
    1. 存量项目无需推翻既有 `docs/` 文档：历史已完成里程碑保持原样或归档至 `docs/archive/`；
    2. 新开里程碑直接使用 v1.0 七段设定点模板，补充 L2+ 机验 Eval 契约与写权 Shard；
    3. 精简仓库根 `AGENTS.md` 至 ≤200 行，将历史 `ROADMAP` 与早期 `CHANGELOG` 沉入 `docs/archive/`；
    4. 跨里程碑持续防退化脚本按需沉淀至 `evals/E<N>-<slug>.md`；重装或升级宿主插件以获取新增的第 8 个技能 `eng-eval`。

### 新增

- **独立第 8 技能 `eng-eval`（`skills/eng-eval/SKILL.md`）**：定义双载体挂载（内嵌 `M<NN>` 或独立 `evals/E<N>`，统一使用 Markdown `eval-manifest` 单一命令源防双写漂移）、L1–L4 真实度分级、机验契约五要素、独立 Verifier 协议（Generator ≠ Verifier + **步骤 0 `base_commit` 防篡改 Diff 审计**）与 4 条标准收敛熔断器及合法恢复回路（重签 `base_commit` / 经 ADR 合法 Re-baseline）
- **独立 Eval 模板 `templates/eval-spec.md.tpl`**（模板总数 13 → 14）与 **可选轻量执行器 `skills/eng-eval/scripts/eval-gate.sh`**（POSIX bash、零网络；支持 `--from-md` 直接解析 Markdown `eval-manifest` 代码块、`--timeout` 兜底 watchdog、`--cwd`、`--save-evidence`、`--require-l2`、`--fail-fast`、`SKIP:<理由>`，内置 `</dev/null` + 独立 fd 隔离彻底杜绝 stdin 吞噬）
- **并发与异步托管完整协议（`eng-system` / `eng-milestone`）**：明确 Worktree / Shard 文件写权独占、全面禁写清单（含共享 `A<N>` 与 `evals/E<N>` 验收表）、确定性 **`.eng-pending/M<NN>-<类型>-<slug>.md` 暂存片段协议与单点整合 7 步消费流水线**，以及并发批次 `y` 位绑发布批次防 SemVer tag 倒挂规则
- **探索期轻量锁、升档判据与入口 D**：`AGENTS.md.tpl` 新增 `tier: exploration | tool | full` 声明与 Kill/Graduation Criteria，`eng-bootstrap` 新增「入口 D · 轻量档原地增量升档」，`eng-system` 接手导览按 `tier` 分流避免与轻量锁冲突；`eng-decision` 与 `decision.md.tpl` 补齐业务/验证止损线
- **冷热上下文治理与三脚本全面对齐**：公开热文档软上限（`AGENTS ≤200` / `ROADMAP ≤250` / `CHANGELOG ≤400`，环境变量可调）；`mechanical-check.sh` 保留 `file:line`、检出同名双链歧义、兼容 `1.x+` 版本号、校验 `frontmatter` 枚举且无 SIGPIPE 崩溃、联合扫描 `docs/archive/` 防误报；`number-inventory.sh` 兼容项目根并合并 `docs/archive/` 防旧号重用；`keyword-residue.sh` 支持 `--root`、排除冷归档/依赖目录并补架构校准留痕词

### 变更

- 全量升级 7 个既有技能正文与核心模板（`AGENTS.md.tpl` / `milestone.md.tpl` / `ROADMAP.md.tpl` / `architecture.md.tpl` / `decision.md.tpl` / `review.md.tpl`）对齐闭环控制、客观约束 `C<N>` 对接 Eval 回归守卫、调研 `[待确认]` 对接 PoC 探针
- 全量同步 7 个宿主适配清单（MiniMax 清单补入 `skills/eng-eval/SKILL.md`）、3 份市场清单、`scripts/build.sh` 与中英文 README 至 **v1.0.0**（8 技能 / 14 模板）

### 修复

- **修复 `templates/AGENTS.md.tpl` 内部矛盾**：`docs/architecture/` 命名规范由错误的 `NN-slug` 修正为 `A<N>-slug`，补齐漏列的 `docs/reviews/`，消除覆盖率数字在同一模板内的重复硬编码
- **修复 `mechanical-check.sh` 三处缺陷**：补全漏检的 `docs/architecture/A<N>` 编号校验；修复无 `.md` 文件时 `awk` 阻塞等待 stdin 的挂起隐患；排除 `node_modules/`、`.venv/`、`dist/`、`build/`、`target/`、`archive/` 等干扰目录
- **修复旧单插件残留路径**：`packages/eng-system/README.md` / `README_EN.md` 与 `adapters/dsh/README.md` 中的零安装路径修正为 `plugins/eng-system/dsh/` 与 `packages/eng-system/templates/`
- **MiniMax Code 安装指引纠正**（并入 1.0.0 发布）：明确客户端「从 Git 仓库导入」须指向单个插件产物子目录，而非仓库根市场清单

## [0.3.6] - 2026-12-06

### 新增

- **MiniMax Code 适配（`adapters/minimax/.minimax-plugin/plugin.json` → `plugins/eng-system/minimax/`）**：官方 MiniMax Plugin 清单（`schemaVersion: 1`、`author` 为字符串、`category: Productivity`、`exampleQueries` 三条），7 个技能按 `skills/<name>/SKILL.md` 形式随包分发，`../../templates/` 相对引用在包内可解析；包根 `icon.png` 由 `logos/logo.png` 映射产出，二进制不重复维护
- **官方市场投稿 ZIP**：`scripts/build.sh` 构建时自动产出 `plugins/eng-system/eng-system-<version>-minimax.zip`——ZIP 顶层直接为 `.minimax-plugin/` 与 `icon.png`、`skills/`、`templates/` 等组件目录（≤64MiB、无多余嵌套），同时用于官方市场投稿与本地安装
- **构建期规范自检**：`scripts/build.sh check` 新增 MiniMax 清单校验——必填字段与非空描述、SemVer 版本号、官方分类枚举、`icon` 解析规则（与构建块严格一致）、`skills` 引用完整性与技能 frontmatter 一致性、禁用 `darkIcon` 与 `hooks`
- **适配说明文档**：`adapters/minimax/README.md` 给出官方规范对照表、本地安装步骤与投稿自查清单（构建时随包产出为 `SUBMISSION.md`）

### 变更

- **技能可选脚本改用显式解释器调用**：`eng-audit` / `eng-bootstrap` / `eng-research` / `eng-decision` 中的脚本统一写为 `bash <技能目录>/scripts/<脚本>.sh`（跨技能引用写为 `bash <eng-bootstrap 技能目录>/scripts/number-inventory.sh`）——官方包不接受依赖可执行位的文件，正文给出解释器与基址后包内可安全降为 0644
- `README.md` / `README_EN.md`：安装表新增 MiniMax Code 行与专节（本地安装 + 官方市场投稿两条路径）；根 `README.md` / `README_EN.md` 的宿主矩阵、宿主清单表与仓库结构同步新增 MiniMax Code

## [0.3.5] - 2026-12-03

### 新增

- **Qoder 适配（`adapters/qoder/.qoder-plugin/plugin.json` → `plugins/eng-system/qoder/`）**：Qoder 原生插件清单（`displayName` / `descriptionZh` / `keywords`），技能与模板按约定目录随包分发，`../../templates/` 相对引用在包内可解析
- **Qoder 提审 ZIP**：`scripts/build.sh` 构建时自动产出 `plugins/eng-system/eng-system-<version>-qoder.zip`——ZIP 顶层直接为 `.qoder-plugin/` 与 `skills/`、`templates/` 等组件目录（≤20MB、无多余嵌套），同时用于本地导入与发布中心提审
- `README.md` / `README_EN.md`：安装表新增 Qoder 行（发布中心审核制 + 本地 ZIP 两条路径）与对应更新机制说明

## [0.3.4] - 2026-11-25

### 新增

- **多尺寸透明底 PNG 图标（`logos/`）**：由 `logos/logo.svg` 渲染并无损压缩三档 RGBA PNG：`logo.png`（`512×512`）、`logo-256.png`（`256×256`）、`logo-128.png`（`128×128`）
- **全宿主图标声明补齐**：
  - Claude Code：`adapters/claude/.claude-plugin/plugin.json` 新增 `"icon": "./logos/logo.png"`（通过 `claude plugin validate` 目录检查 0 警告）
  - Agent Plugins 1.0（Codex / Cursor / Copilot）：`adapters/agent-plugins/plugin.json` 在 `extensions["com.openai"].interface` 下补齐 `logo`、`composerIcon` 与 `brandColor`
  - DSH：`adapters/dsh/bundle/package.json` 补齐顶层 `icon` 与 `exports["./icon"]`（`./logos/logo.svg`）
  - ZCode：根 `marketplace.json` 补齐 `icon`（GitHub Raw PNG URL）

### 变更

- **双语 README 头部改版**：`README.md` / `README_EN.md` 重构为居中大图标（`logos/logo-256.png`，`128×128` 展示）+ 版本/契约徽章行 + 中英文切换与快捷导航

## [0.3.3] - 2026-11-25

### 新增

- **项目与插件 Logo（`logos/logo.svg`）**：新增 `256×256` 透明背景工程风矢量图标（适配浅色/深色主题、约 10% 安全留白），供双语 README 与插件清单复用
- `adapters/antigravity/plugin.json` 配置 `"logo": "logos/logo.svg"`，`agy plugin validate --strict` 达成 0 error / 0 warning / 0 note
- `scripts/build.sh` 与 `adapters/dsh/bundle/package.json` 同步打包 `logos/` 到各宿主产物

## [0.3.2] - 2026-11-25

### 变更

- **7 个 `SKILL.md` 的 `description` 自动触发优化**（面向 Agent 调用方渐进披露）：
  - 补齐高频口语触发词与核心英文关键词（157–199 字符、全量 <500 字节，零跨技能触发词碰撞）
  - 全部 7 个技能补齐「不用于…」负向防误触发边界（避免全局安装后误拦截单句问答、代码安全审计、文案校对或普通改 bug 对话）
  - 厘清「推翻结论」在 `eng-decision`（定案与 `superseded`）/ `eng-research`（受影响文档回写）/ `eng-audit`（回写后全库复查）间的分工边界
- **技能正文路径说明微调**：明确可选机械脚本位于「本技能目录」或「`eng-bootstrap` 技能目录」，统一 `eng-audit` 中 `../../templates/review.md.tpl` 相对路径写法

## [0.3.1] - 2026-11-25

### 新增

- **Antigravity（agy）适配（`adapters/antigravity/plugin.json` → `plugins/antigravity/`）**：基于官方 schema（`https://antigravity.google/schemas/v1/plugin.json`）生成原生 Antigravity 插件产物，含 `displayName`、`suggestedPrompts` 等 App/CLI 展示字段；支持 `agy plugin install https://github.com/TidaltoLabs/eng-system/tree/main/plugins/antigravity` 直接安装，技能与 `templates/` 一并落盘
- `scripts/build.sh`：构建 `plugins/antigravity/`、纳入清单一致性校验、本机存在 `agy` 时自动执行 `agy plugin validate --strict`，并在打包阶段清理 `.DS_Store` 残留
- `README.md` / `README_EN.md`：补充 Antigravity（agy）安装命令、更新机制与裸仓库 URL 注意事项

## [0.3.0] - 2026-11-25

### 新增

- **可选机械化脚本**（`skills/<name>/scripts/`，bash + POSIX 工具，零网络依赖；正文均含等价人工手法）：
  - `eng-audit/scripts/mechanical-check.sh`：机械五项粗筛（悬空双链 / 编号一致性 / frontmatter / 路径引用 / 版本映射行提取），剔除代码块误报，输出 `文件:行号`
  - `eng-research/scripts/keyword-residue.sh`：推翻回写后的旧结论残留扫描（自动排除留痕行）
  - `eng-bootstrap/scripts/number-inventory.sh`：编号占用预检（D/A/R/M/NN 空间的占用、断号与下一个可用号）
- **3 份目录索引模板**：`research-index` / `milestones-index` / `architecture-index`（模板数 10 → 13），对应三个技能强制要求的索引文件
- **`eng-system`**：新增 mermaid 体系全景图（主路径 + 回路 + 产物引用链）与「子技能调用倾向」表（优先时机 / 输入 / 产物）

### 变更

- **7 个 SKILL.md 全量精炼重写**（1365 → 1201 行）：说明性文字压缩为判据与表格；触发词与调用边界重写（如 `eng-research`「验证」→「能力验证」、`eng-milestone`「验收」→「里程碑验收」、`eng-system` 补「该用哪个技能」「工程体系」）
- **AGENTS.md 修正案**：脚本从「禁止」改为「可选辅助 + 门禁」——技能在无脚本环境必须完整可用、正文含等价人工手法、只用 POSIX 工具
- `milestone.md.tpl` §6.1 去掉硬编码覆盖率「≥80%」（数字唯一权威在 AGENTS）；`research.md.tpl` 章节顺序对齐正文（修订在前、待确认在后）
- `eng-audit` §八 机械检查示例编号泛化，硬编码的旧项目编号示例移除

- **DSH bundle（`eng-system-dsh`）**：`plugins/dsh/` 从「仅零安装载荷」升级为可安装的 Cordis 插件包。provider 薄壳（`adapters/dsh/bundle/index.js`）运行时扫描包内 `skills/*/SKILL.md` 的 frontmatter，注册为 bundled skill provider（`ctx.skills.registerProvider`，rank = `BUNDLED_SKILL_RANK`）；代码不硬编码技能清单，内容仍只有一份。bundle 自带 `templates/`，`../../templates/` 相对引用在包内解析，安装后模板零拷贝
- `scripts/build.sh`：`plugins/dsh/` 构建追加 bundle 三件套（package.json / cordis.patch.yml / index.js）拷贝与版本注入；自检新增 DSH bundle 门禁（三件套齐备、源版本与 VERSION 一致）

### 变更

- DSH 安装从单一零安装路径变为双路径：bundle 安装（`dsh plugin --profile web add <plugins/dsh>`）或零安装（维持原样）
- `adapters/dsh/README.md` 重写：bundle 安装与验证命令、零安装路径、provider 维护边界（DSH 破坏性变更只需改一个文件）
- 实测记录（本机 0.2.1-rc.5）：profile 安装成功、`--dump-config` 确认补丁生效、headless 启动无插件错误、provider `list/get` 沙箱单测通过（7 技能元数据与正文完整）

## [0.2.0] - 2026-11-24

### 新增

- **`eng-system`（总入口）**：阶段判断、接手导览、两条合法路径（骨架先行 / 调研先行）、轻量分档、执行闭环、发版、交接清单、交付汇报格式
- **`eng-architecture`**：架构规格协议——约束表（客观/工程分类 + 来源列）、`A<N>` 文档编号与 `C<N>` 约束编号分离、追加「校准」节而非重写、架构索引与依赖方向
- 模板 3 份：`architecture.md.tpl`、`review.md.tpl`、`gitignore.tpl`

### 修复（来自两轮技能审查）

- **`templates/milestone.md.tpl` 版本占位符错误**：`0.<NN>.z` → `0.<N>.z`。原写法会让 M01 产出 `v0.01.0`
- **`eng-audit` 角色冲突**：「不允许修改文件」与「阻断级全部修复」并存 → 拆为「阶段一审查（只报告）/ 阶段二修复（显式指令）」
- **`eng-audit` 产出物缺失**：报告落盘 `docs/reviews/R<N>-<slug>.md`；编号用 `R`，不再占用决策的 `D` 号
- **`eng-milestone` 缺产物路径与命名**：补 `docs/milestones/M<NN>-<slug>.md` 与 slug 规则、「先读 ROADMAP 取编号」
- **5 项「能否开工」门禁未进模板**：已落入 `milestone.md.tpl` §3.3
- **覆盖率数字四处重复**：统一为「以 `AGENTS.md` §五 为唯一权威」，其余不复述数字
- **覆盖率门禁在文档阶段无法判真伪**：改为按阶段分档，文档阶段标 `N/A`
- **测试分层自相矛盾**（四层 vs fixtures）：统一为「单元/集成/E2E/故障注入」，`fixtures/` 归为素材目录
- **`eng-decision` 与 `eng-research` 边界矛盾**：改为「调研写可引用的结论+证据，决策写取舍+代价」
- **设计公理双写**（README 与 AGENTS）：收敛到 AGENTS 为唯一权威
- **`eng-bootstrap` 只面向全新项目**：补三种入口（冷启动 / 调研先行 / 补建迁移），迁移补「编号占用预检」「移动而非复制」
- **「里程碑不得依赖其他里程碑」与工程常识相反**：改为「声明依赖 + 标注可并行批次」
- **触发词冲突**：`eng-research` 去掉「查一下」「技术选型」；`eng-decision` 改为「选型记录」
- **内部调研可被 4 行空话满足**：要求每行给出模块名/接口名/`C<NN>`/`D-xx`
- **验收记录被误判为反模式**：改为「填写时点说明」+ 补验收动作归属
- **`dist/` 陈旧副本已入库**：删除，并在自检中禁止其再次出现
- **构建产物可被直接编辑**：产物 README 顶部加「生成物勿手改」横幅，自检校验

### 变更

- 技能数 5 → 7；模板数 7 → 10
- 自检新增：清单一致性交叉校验（name/version/source 路径）、产物横幅、`dist/` 残留、模板清单完整性
- README 改为双路径 + 轻量分档 + 「每个技能可单独触发」声明

## [0.1.0] - 2026-11-24

### 新增

- 五个工程体系技能：
  - `eng-bootstrap`：工程骨架引导（能力边界 / 版本节奏 / 验收门禁）
  - `eng-milestone`：里程碑规划与验收（九段结构 / 前置调研硬门禁 / 覆盖率三档）
  - `eng-research`：调研协议（四档标注 / 五类谬误 / 多轮修订留痕）
  - `eng-decision`：决策记录（六段结构 / superseded 机制 / 编号约定）
  - `eng-audit`：一致性审查（机械五项 / 逻辑四项 / 分级 / 冻结流程）
- 七份脚手架模板：`AGENTS` / `ROADMAP` / `CHANGELOG` / `README` / `milestone` / `research` / `decision`
- ZCode 与 Claude Code 插件清单
- `scripts/build.sh`：从单一内容源生成各平台可安装产物

### 说明

- 内容与适配分离：`skills/` + `templates/` 是唯一内容源，`adapters/` 只放清单
- 模板以 `../../templates/` 相对路径引用；宿主提供根路径变量时优先使用
