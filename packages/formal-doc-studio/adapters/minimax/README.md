# MiniMax Code 适配层 · formal-doc-studio

本目录只放 MiniMax Code（MiniMax Plugin）宿主的清单与适配说明，**不含技能正文或模板**。

## 官方包规范对照

| 官方要求 | 本仓库实现 |
|---|---|
| 包根 `.minimax-plugin/plugin.json` | 源文件 `adapters/minimax/.minimax-plugin/plugin.json`，构建时复制到 `plugins/formal-doc-studio/minimax/` |
| `icon` 为包内相对路径的 PNG / JPEG / WebP | manifest 写 `icon.png`，构建时从 `packages/formal-doc-studio/logos/logo.png` 复制到包根（不重复维护二进制） |
| `author` 为字符串（不是对象） | `"author": "TidaltoLabs"` |
| `category` 取官方固定枚举 | `"Productivity"` |
| `apps` / `mcpServers` / `skills` 为数组，未用留空 | 前两项为 `[]`，`skills` 列出 `skills/formal-doc-studio/SKILL.md` |
| 不接受 `darkIcon`、不受理 `hooks` | 清单中均不出现这两个字段 |
| 路径每段匹配 `^[A-Za-z0-9._-]+$` | 产物只落在 `skills/`、`templates/`、`logos/` 等纯 ASCII 路径下 |
| 不接受依赖可执行位的文件 | 官方包内 `*.py` 统一降为 0644，技能正文用 `python3 <脚本路径>` 显式解释器调用 |
| ZIP 顶层直接是 `.minimax-plugin/`，不得多套一层 | 构建产出 `plugins/formal-doc-studio/formal-doc-studio-<version>-minimax.zip` |

## 运行环境前提

本插件仅输出 Markdown 与离线 HTML 时只需 Python `>= 3.10`（零浏览器依赖）；需要导出 A4 PDF、移动端窄屏长图 PNG 或运行 `verify_layout.py` 时需本地具备 Google Chrome / Chromium / Microsoft Edge 或 `playwright`（`weasyprint` 仅支持 PDF）。使用前先执行自检脚本：

```bash
python3 skills/formal-doc-studio/scripts/check_env.py --mode html   # 离线 HTML / MD
python3 skills/formal-doc-studio/scripts/check_env.py --mode pdf    # PDF / 自动化验收
```

## 从 Git 仓库导入（客户端入口）

MiniMax Code 客户端的「从 Git 仓库导入」把**仓库或子目录本身当作一个插件包**读取，包根必须命中它认得的清单格式：

| 包根清单位置 | 格式 | 本仓库对应目录 |
|---|---|---|
| 包根 `plugin.json` | Agent Plugins 1.0 | `plugins/formal-doc-studio/agent-plugins/` |
| `.minimax-plugin/plugin.json` | MiniMax 官方格式 | `plugins/formal-doc-studio/minimax/` |
| `.claude-plugin/plugin.json` | 兼容格式（Claude Code 形态） | `plugins/formal-doc-studio/claude/` |
| `.codex-plugin/plugin.json` | 兼容格式（Codex 形态） | 无 |

导入地址（GitHub 仓库可指定子目录）：

- `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/minimax`（推荐）
- `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/agent-plugins`
- `https://github.com/TidaltoLabs/tidalto-plugins/tree/main/plugins/formal-doc-studio/claude`

> **不要填仓库根地址**：本仓库是多插件市场仓库，根目录只有市场清单、没有插件清单，客户端会报「找不到插件清单」。

## 本地安装（桌面端）

MiniMax Code 的本地插件源是数据目录下的 `plugins`（默认 `~/.minimax/plugins/`，profile 目录下为 `~/.minimax-<profile>/plugins/`）：

```bash
# 1. 构建产物
./scripts/build.sh

# 2. 复制到本地插件目录（插件名即目录名）
mkdir -p ~/.minimax/plugins/formal-doc-studio
cp -R plugins/formal-doc-studio/minimax/. ~/.minimax/plugins/formal-doc-studio/

# 3. Desktop 会自动重扫，无需手动刷新；新开会话验证触发
```

> 格式优先级：Agent Plugins V1 根 `plugin.json` > MiniMax > 兼容厂商格式（Claude 等）> Codex。
> 本地若已有旧版 Claude 格式副本，新增 `.minimax-plugin/` 后由 MiniMax 格式生效；旧清单保留即可，不要手动删除。

## 官方市场投稿

MiniMax **官方上架目录**不读取 GitHub 市场清单，只能通过飞书投稿表单提交（ZIP 附件或公开 GitHub 仓库 + Plugin 子目录）。这与客户端本地的「添加插件市场」入口是两回事——后者读的是仓库根的 `.agents/plugins/marketplace.json`：

1. 构建并取得 `plugins/formal-doc-studio/formal-doc-studio-<version>-minimax.zip`（或直接用公开仓库的 `plugins/formal-doc-studio/minimax/` 子目录作为 GitHub 来源）
2. 在投稿表单选择「新 Plugin」或「更新已有 Plugin」，目标区域 CN / US，启用端选「桌面端」
3. 表单填写：展示名 `Formal Doc Studio`、分类 `Productivity`、图标（包内 `icon.png`）、最多 3 条示例 query、作者 `TidaltoLabs`
4. 提交后保存 `submission_id`，用同一飞书账号 + 提交邮箱在「查询进度」表单跟踪审核结果
5. 上架后用户在插件市场搜索 `formal-doc-studio` 安装，版本随官方 SemVer 更新

## 提交前自查

- [ ] ZIP 顶层直接包含 `.minimax-plugin/plugin.json`，无多余嵌套目录
- [ ] `name`、包目录与 manifest 一致；包内容变化时已提升 `version`
- [ ] `formal-doc-studio` 技能已被 manifest `skills` 引用，且 frontmatter `name` 与目录名一致
- [ ] 图标、展示名、描述、分类与示例 query 均为正式内容
- [ ] 包内无密钥、无个人数据、无安装脚本、无软链接、无依赖可执行位的文件
