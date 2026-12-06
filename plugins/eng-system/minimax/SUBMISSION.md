# MiniMax Code 适配层

本目录只放 MiniMax Code（MiniMax Plugin）宿主的清单与适配说明，**不含技能正文或模板**。

## 官方包规范对照

| 官方要求 | 本仓库实现 |
|---|---|
| 包根 `.minimax-plugin/plugin.json` | 源文件 `adapters/minimax/.minimax-plugin/plugin.json`，构建时复制到 `plugins/eng-system/minimax/` |
| `icon` 为包内相对路径的 PNG / JPEG / WebP | manifest 写 `icon.png`，构建时从 `packages/eng-system/logos/logo.png` 复制到包根（不重复维护二进制） |
| `author` 为字符串（不是对象） | `"author": "TidaltoLabs"` |
| `category` 取官方固定枚举 | `"Productivity"` |
| `apps` / `mcpServers` / `skills` 为数组，未用留空 | 前两项为 `[]`，`skills` 列出全部 7 个技能 |
| 不接受 `darkIcon`、不受理 `hooks` | 清单中均不出现这两个字段 |
| 路径每段匹配 `^[A-Za-z0-9._-]+$` | 产物只落在 `skills/`、`templates/`、`logos/` 等纯 ASCII 路径下 |
| 不接受依赖可执行位的文件 | 官方包内 `*.sh` 统一降为 0644，技能正文用 `bash <脚本路径>` 显式解释器调用 |
| ZIP 顶层直接是 `.minimax-plugin/`，不得多套一层 | 构建产出 `plugins/eng-system/eng-system-<version>-minimax.zip` |

## 本地安装（桌面端）

MiniMax Code 的本地插件源是数据目录下的 `plugins`（默认 `~/.minimax/plugins/`，profile 目录下为 `~/.minimax-<profile>/plugins/`）：

```bash
# 1. 构建产物
./scripts/build.sh

# 2. 复制到本地插件目录（插件名即目录名）
mkdir -p ~/.minimax/plugins/eng-system
cp -R plugins/eng-system/minimax/. ~/.minimax/plugins/eng-system/

# 3. Desktop 会自动重扫，无需手动刷新；新开会话验证触发
```

> 格式优先级：Agent Plugins V1 根 `plugin.json` > MiniMax > 兼容厂商格式（Claude 等）> Codex。
> 本地若已有旧版 Claude 格式副本，新增 `.minimax-plugin/` 后由 MiniMax 格式生效；旧清单保留即可，不要手动删除。

## 官方市场投稿

MiniMax 官方插件市场**不读取 GitHub 市场清单**，只能通过飞书投稿表单提交（ZIP 附件或公开 GitHub 仓库 + Plugin 子目录）：

1. 构建并取得 `plugins/eng-system/eng-system-<version>-minimax.zip`（或直接用公开仓库的 `plugins/eng-system/minimax/` 子目录作为 GitHub 来源）
2. 在投稿表单选择「新 Plugin」或「更新已有 Plugin」，目标区域 CN / US，启用端选「桌面端」
3. 表单填写：展示名 `Engineering System`、分类 `Productivity`、图标（包内 `icon.png`）、最多 3 条示例 query、作者 `TidaltoLabs`
4. 提交后保存 `submission_id`，用同一飞书账号 + 提交邮箱在「查询进度」表单跟踪审核结果
5. 上架后用户在插件市场搜索 `eng-system` 安装，版本随官方 SemVer 更新

## 提交前自查

- [ ] ZIP 顶层直接包含 `.minimax-plugin/plugin.json`，无多余嵌套目录
- [ ] `name`、包目录与 manifest 一致；包内容变化时已提升 `version`
- [ ] 7 个技能全部被 manifest `skills` 引用，且 frontmatter `name` 与目录名一致
- [ ] 图标、展示名、描述、分类与示例 query 均为正式内容
- [ ] 包内无密钥、无个人数据、无安装脚本、无软链接、无依赖可执行位的文件
