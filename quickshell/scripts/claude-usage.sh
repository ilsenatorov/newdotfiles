#!/bin/sh
# Current Claude subscription limit utilisation, as JSON on stdout.
#
# This is the same endpoint Claude Code's own /usage view calls (its binary logs
# "fetchUtilization: GET /api/oauth/usage"). It is undocumented, so treat a
# non-200 as "no data" rather than an error worth shouting about -- the widget
# keeps showing its last good value.
#
# The bearer token is Claude Code's OAuth access token. It is deliberately NOT
# passed on the curl command line: argv is world-readable via /proc, and a
# credential there would leak to every process on the box. It goes to curl as a
# config on stdin instead (printf is a builtin, so it never hits argv). Not a
# temp file: apparmor's curl profile denies reads from /run/user and /dev/shm.
set -eu

CREDS="$HOME/.claude/.credentials.json"
[ -r "$CREDS" ] || exit 0

TOKEN=$(jq -r '.claudeAiOauth.accessToken // empty' "$CREDS")
[ -n "$TOKEN" ] || exit 0

printf 'header = "Authorization: Bearer %s"\n' "$TOKEN" |
	curl -sS --max-time 10 -K - \
		-H 'Content-Type: application/json' \
		https://api.anthropic.com/api/oauth/usage 2>/dev/null || exit 0
