# ai-diary

把每天与多个 AI agent 的对话，自动总结成 Markdown 日记。本地运行，复用已有的 AI CLI，不产生额外费用。

## 功能

- 解析 DSH、Codex、Claude Code 三者的会话记录，提取当天的用户提问（带时间戳）
- 结合当天的 Git 提交、修改文件和提问，生成按主题分节、带时间点的日记
- 系统定时自动执行；也可手动触发
- 输出普通 `.md` 文件，默认写到 Obsidian 的日记目录

现有的同类工具多只支持 Claude Code / Codex，输出 SQLite + Web UI。本项目覆盖 DSH，输出纯文本文件，可以直接纳入已有的笔记工作流。

## 输出格式

纯 Markdown，如 `11.24.md`。任何编辑器都能打开：Typora、VS Code、文本编辑器均可。输出目录由 `AI_DIARY_DIR` 指定，改动即可换到任意笔记软件。

默认路径是 `~/Documents/Obsidian Vault/个人/日记`，因为 Obsidian 以本地纯文本文件存储笔记、支持双向链接和知识图谱，适合长期按日期积累日记。它不内置 AI，但有社区插件可扩展。这只是默认值，不是依赖。

## 工作原理

```
各 agent 的会话文件
   ↓ extract_sessions.py（适配器，统一提取"提问 + 时间戳"）
当天提问 + Git 提交 + 修改文件 → 证据文件
   ↓ 本机 AI CLI
按日记风格生成 Markdown
   ↓
写入日记，定时任务每天触发
```

DSH 的会话是 zstd 压缩的 `session.v4.jsonl.zstd`，Codex 和 Claude Code 是明文 JSONL。提取脚本把三种格式归一化，后续流程不关心数据来源。

## 安装

```bash
git clone https://github.com/Torricelli0/ai-diary.git
cd ai-diary
chmod +x scripts/*.sh
bash scripts/install_schedule.sh        # 默认每天 23:30
bash scripts/summarize.sh               # 立即手动运行一次
```

也可以把仓库地址发给 agent，让它执行上述步骤。

## 快速配置（建议先看这里）

绝大多数人**只用"提问"证据就够了**——不配任何环境变量，直接：

```bash
bash scripts/summarize.sh              # 立即体验一次
bash scripts/install_schedule.sh       # 装每天 23:30 的定时任务
```

日记依然会生成，内容是"今天你问了 AI 什么"。**这套配置一次即可，不用每天跑。**

如果你想让日记额外包含"做了什么"（Git 提交 + 改过的文件），再配置下面两个变量——**只需配一次**，写进 shell 配置（如 `~/.zshrc`），然后**重新运行一次** `install_schedule.sh` 让定时任务读到：

```bash
export AI_DIARY_REPOS="$HOME/项目1 $HOME/项目2"
export AI_DIARY_SCAN_DIRS="$HOME/项目1 $HOME/项目2"
bash scripts/install_schedule.sh
```

**环境变量**（可选）：

| 变量 | 作用 | 默认 |
|---|---|---|
| `AI_DIARY_DIR` | 日记输出目录 | `~/Documents/Obsidian Vault/个人/日记` |
| `AI_DIARY_REPOS` | 纳入的 Git 仓库（空格分隔）。**重要**：需在 `install_schedule.sh` 之前 export，否则定时任务读不到 | 无 |
| `AI_DIARY_SCAN_DIRS` | 扫描当天修改文件的目录（空格分隔），用于"做了什么"证据 | 无 |
| `AI_DIARY_ANSWERS` | 设为 `1` 时额外提取 AI 回答摘要（"学到了什么"更准，但证据更大、token 更多） | 关 |
| `AI_DIARY_HOUR` / `AI_DIARY_MIN` | 定时时间 | 23 / 30 |

## 提问如何筛选

脚本会过滤明显的闲聊与系统注入（如"你好/在吗/继续"、system-reminder、工具结果等），
只保留有实质内容的提问；总结时 AI 会把同类提问**按主题归纳**，而不是逐条罗列。
若开启 `AI_DIARY_ANSWERS=1`，还会抓取 AI 回答摘要，作为"学到了什么 / 用 AI 完成了什么"的实据。

## 日记格式与可读性（2026-12-04 改进）

生成的日记按以下结构，强调"给人读"而非堆砌证据：

- **今日一句话**：当天最重要的一件事
- **小目录**：3-5 个主题关键词
- **用 AI 完成了什么 / 今天推进了什么 / 解决了哪些疑问 / 学到了什么 / 下一步**：五节归纳
- 详略得当：重要决策写清楚，琐碎提问合并；时间戳只在关键节点保留；每段 2-4 行、段间空行
- 列表项之间空行、重点 **加粗**、今日一句话和关键结论用 `>` 引用块
- 末尾有"详细附录（可选阅读）"：用 `<details>` 折叠，放被压缩掉的时间点/原文片段/commit 细节，想看再展开
- 支持 `AI_DIARY_DATE=2026-12-02` 指定日期重新生成；重新生成会替换旧总结段（不重复追加）

## 输出与同步（2026-12-04 修复）

- 脚本生成到 `~/.local/share/ai-diary/日记/`（避开 macOS TCC 对 launchd 访问 ~/Documents 的限制）
- 生成后**自动 cp 到 Obsidian 目录**（默认 `~/Documents/Obsidian Vault/个人/日记/`）——不需要手动同步
- 若改了环境变量，需重装定时任务：`bash scripts/install_schedule.sh`

## 依赖

- Python 3（仅标准库）
- 本机已安装 `claude` 或 `codex` CLI 之一，脚本自动检测并使用其登录态：
  1. 有 `claude` → `claude -p --model haiku`
  2. 否则有 `codex` → `codex exec`
  3. 都没有 → 报错退出
- DSH 会话解析需要 `zstd`；缺失时跳过 DSH，不影响另外两个

不需要单独的 API Key。

## 定时方式

`install_schedule.sh` 在 macOS 上安装 launchd 任务，在 Linux 上安装 cron 任务。系统级调度的好处是：不要求任何 agent 保持运行，且在当天结束后一次性读取已落盘的完整会话。

也支持 agent 内的 hook 或产品自带自动化，但那些绑定单个软件、且需要对应进程运行；skill（`SKILL.md`）仅提供"总结今天"的手动入口，不负责定时。

Windows 未做一键安装：可用任务计划程序调用 `scripts/summarize.sh`（Git Bash 环境），或自行改成 PowerShell。

## 隐私

- 只读本地会话文件
- 总结通过本机的 AI CLI 完成，数据发给用户已有的服务
- 系统注入内容（环境上下文、后台通知等）被过滤，只保留真实提问
- 无云存储、无遥测

## 文件

| 文件 | 作用 |
|---|---|
| `scripts/extract_sessions.py` | 三种 agent 会话提取与格式归一化 |
| `scripts/detect_ai.sh` | 检测本机可用的 AI CLI |
| `scripts/summarize.sh` | 主流程：收集证据 → 调用 AI → 写入日记 |
| `scripts/install_schedule.sh` | 安装 launchd / cron 定时任务 |
| `SKILL.md` | agent skill 封装（手动触发） |
