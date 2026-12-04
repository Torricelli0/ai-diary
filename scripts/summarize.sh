#!/bin/bash
# ai-diary 主脚本：提取当天多 agent 会话 → AI 总结 → 写入 Obsidian/Markdown 日记。
# 由 install_schedule.sh 安装的 launchd/cron 定时触发，也可手动运行。
# 配置：AI_DIARY_DIR（日记目录，默认 ~/Documents/Obsidian Vault/个人/日记）
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
PY="$(command -v python3 || echo /usr/bin/python3)"
VAULT="${AI_DIARY_DIR:-$HOME/Documents/Obsidian Vault/个人/日记}"
TODAY=$(date "+%m.%d")
FULL=$(date "+%Y-%m-%d")
DIARY="$VAULT/${TODAY}.md"
LOG="$HOME/.ai-diary.log"
mkdir -p "$VAULT"

# 防重复：当天已有自动总结就跳过（FORCE=1 可强制重新生成）
if [ "${AI_DIARY_FORCE:-}" != "1" ] && [ -f "$DIARY" ] && grep -q "## 自动总结" "$DIARY"; then
  echo "[$(date '+%H:%M:%S')] $TODAY 已有自动总结，跳过（需重生成设 AI_DIARY_FORCE=1）" >> "$LOG"
  exit 0
fi
TMP=$(mktemp /tmp/ai-diary-evidence.XXXXXX)

AI_CMD=$("$HERE/detect_ai.sh")

{
  echo "# ai-diary 证据采集：$(date '+%Y-%m-%d %H:%M:%S')"
  echo ""
  echo "## 一、当天各 AI agent 的对话提问（主证据）"
  "$PY" "$HERE/extract_sessions.py" "$FULL" 2>/dev/null
  echo ""
  echo "## 二、当天 Git 提交"
  for repo in ${AI_DIARY_REPOS:-}; do
    [ -d "$repo/.git" ] || continue
    echo "### $(basename "$repo")"
    git -C "$repo" log --since="${FULL} 00:00" --until="${FULL} 23:59" \
      --date=format:'%H:%M' --pretty=format:'- %ad %h %s' 2>/dev/null
    echo ""
  done
  echo ""
  echo "## 三、当天日记已有内容（若存在，作为背景，不要重复）"
  [ -f "$DIARY" ] && head -80 "$DIARY"
} > "$TMP"

if [ -z "$AI_CMD" ]; then
  echo "[$(date '+%H:%M:%S')] 未找到可用 AI CLI（claude/codex/API key），跳过总结" >> "$LOG"
  rm -f "$TMP"; exit 1
fi

PROMPT=$(cat <<EOF
你是我的日志整理助手。根据"当天证据"，写一段 Obsidian 日记总结，追加到日记末尾。

【最重要：可读性与详略】
- 这是给人读的日记，不是数据 dumps。宁可少写，不要堆砌。
- 详略得当：重要决策/成果写清楚（2-4句）；琐碎提问、重复操作合并成一句带过，甚至不写。
- 时间戳只在关键节点保留（如"15:18 收到工单回复"），不要每句都带时间。
- 每段 2-4 行，段与段之间空一行。不要把证据里的句子原样抄进来，要归纳。

【结构】
## 今日一句话
用一句话提炼今天最重要的一件事（今天到底推进了什么）。没有实质内容就写"今天比较平静"。

## 小目录
- 主题关键词1
- 主题关键词2
- 主题关键词3
（列出今天涉及的 3-5 个主题，纯关键词，不解释）

## 用 AI 完成了什么
按成果归纳：今天借助 AI 实际做成了什么。按"做成的事"分条，每条一行。没有写"无"。

## 今天推进了什么
从 Git 提交和文件改动里提取具体产出，写结论不必罗列每个 commit。

## 解决了哪些疑问
把同类提问归纳成主题，写"原本卡在哪 → 怎么解决的"。重复/闲聊忽略。没有写"无"。

## 学到了什么
提炼当天的新认知，2-4 条即可，每条一行。看不出来写"无"，不要硬编。

## 下一步
从未完成事项里推断 1-3 条，没有就省略本节。

【硬约束】
- 中文；关键时间点不编造；证据少就简短，不硬凑；没发生的不写。
- 只输出 Markdown 正文，不要解释。

当天证据：
$(cat "$TMP")
EOF
)

if [ "$AI_CMD" = "api-key" ]; then
  echo "[$(date '+%H:%M:%S')] 检测到 API Key 但本脚本未内置直连，请配置 claude/codex CLI" >> "$LOG"
  rm -f "$TMP"; exit 1
fi

SUMMARY=$(printf '%s' "$PROMPT" | $AI_CMD 2>/dev/null)

if [ -n "$SUMMARY" ]; then
  {
    echo ""
    echo "---"
    echo ""
    echo "## 自动总结（$(date '+%H:%M') ai-diary 生成）"
    echo ""
    echo "$SUMMARY"
  } >> "$DIARY"
  echo "[$(date '+%H:%M:%S')] 已写入 $DIARY" >> "$LOG"
  # 自动同步到 Obsidian 目录（写入 Documents 在 launchd 下可行，实测）
  OBSIDIAN_DIR="$HOME/Documents/Obsidian Vault/个人/日记"
  if [ -d "$OBSIDIAN_DIR" ]; then
    cp "$DIARY" "$OBSIDIAN_DIR/$(basename "$DIARY")" 2>/dev/null && \
      echo "[$(date '+%H:%M:%S')] 已同步到 Obsidian" >> "$LOG" || \
      echo "[$(date '+%H:%M:%S')] 同步 Obsidian 失败" >> "$LOG"
  fi
else
  echo "[$(date '+%H:%M:%S')] AI 总结为空，未写入" >> "$LOG"
fi
rm -f "$TMP"
