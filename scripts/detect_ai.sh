#!/bin/bash
# 检测本机可用的 AI CLI，输出调用命令前缀到 stdout（供 summarize.sh 使用）。
# 优先级：claude > codex > 环境变量 API Key。
set -u

# 优先 PATH 里的，其次常见绝对路径（launchd 的 PATH 很窄，可能找不到 nvm 里的 CLI）
CLAUDE_BIN="$(command -v claude 2>/dev/null || true)"
[ -z "$CLAUDE_BIN" ] && [ -x "/usr/local/bin/claude" ] && CLAUDE_BIN="/usr/local/bin/claude"
[ -z "$CLAUDE_BIN" ] && [ -x "$HOME/.nvm/versions/node/v22.23.3/bin/claude" ] && CLAUDE_BIN="$HOME/.nvm/versions/node/v22.23.3/bin/claude"
if [ -n "$CLAUDE_BIN" ]; then
  echo "$CLAUDE_BIN -p --model haiku"
  exit 0
fi
if command -v codex >/dev/null 2>&1; then
  echo "codex exec --skip-git-repo-check"
  exit 0
fi
if [ -n "${ANTHROPIC_API_KEY:-}" ] || [ -n "${OPENAI_API_KEY:-}" ]; then
  echo "api-key"
  exit 0
fi
echo ""
