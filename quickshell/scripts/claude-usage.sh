#!/bin/sh
# Undocumented endpoint behind Claude Code's /usage; the token goes in on stdin so it never shows in ps.
set -eu

CREDS="$HOME/.claude/.credentials.json"
[ -r "$CREDS" ] || exit 0

TOKEN=$(jq -r '.claudeAiOauth.accessToken // empty' "$CREDS")
[ -n "$TOKEN" ] || exit 0

printf 'header = "Authorization: Bearer %s"\n' "$TOKEN" |
	curl -sS --max-time 10 -K - \
		-H 'Content-Type: application/json' \
		https://api.anthropic.com/api/oauth/usage 2>/dev/null || exit 0
