---
name: cp
description: Commit and push the current work
disable-model-invocation: true
---

Commit and push the current repo, on the current branch. Optional hint: $ARGUMENTS

1. Check `git status` and the diff. Stage only files that belong to this work, not `git add -A`.
2. Read the staged diff for secrets. If the repo is public (`gh repo view --json visibility`),
   also look for personal data and unpublished research. Stop and ask if you find any.
3. Commit in the repo's existing message style, then push. With no remote, commit and say so.
4. If the push is rejected, `git pull --rebase` and push again; stop and report any conflict.

Never use `--no-verify` or force-push. Report the commit hash and anything left uncommitted.
