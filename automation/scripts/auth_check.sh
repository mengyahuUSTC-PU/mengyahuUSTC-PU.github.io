#!/usr/bin/env bash
# Daily auth sentinel (cron), replacing two inline crontab lines that tested
# the /login session directly. Since 2026-12-31 the pipeline authenticates
# with a one-year token through claude-pipe, so the check goes through it too.
#   auth_check.sh           check that a call works; Discord if it does not
#   auth_check.sh --remind  also, on Mondays, remind when the token is
#                           within 30 days of its one-year expiry
set -u
cd /home/mia/site
PY=automation/.venv/bin/python
TOKEN=/home/mia/.config/claude-oauth-token
ISSUED=/home/mia/.config/claude-oauth-token.issued   # YYYY-MM-DD

rc=0
out=$(echo ping | /home/mia/bin/claude-pipe -p --output-format text --model haiku 2>&1) || rc=$?
if [ "$rc" != 0 ] && [ "$rc" != 75 ] || printf '%s' "$out" | grep -qiE 'authenticate|oauth|expired|invalid bearer'; then
  "$PY" automation/scripts/discord_notify.py "🚨 VM 上的 Claude 调用失败（登录或令牌问题），管线的 AI 步骤会全部失败。来找 Claude Code 说「VM 登录失败」。"
fi

if [ "${1:-}" = "--remind" ] && [ "$(date -u +%u)" = 1 ] && [ -s "$TOKEN" ] && [ -s "$ISSUED" ]; then
  expires=$(date -u -d "$(cat "$ISSUED") +1 year" +%F)
  left=$(( ( $(date -u -d "$expires" +%s) - $(date -u +%s) ) / 86400 ))
  if [ "$left" -le 30 ]; then
    "$PY" automation/scripts/discord_notify.py "🔑 VM 上的 Claude 长期令牌 $expires 到期（还剩 $left 天）。来找 Claude Code 说「续 VM 令牌」，点一次授权就好。"
  fi
fi
