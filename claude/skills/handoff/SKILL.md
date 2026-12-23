---
name: handoff
description: Move this session and its running job to the homeserver
disable-model-invocation: true
---

Continue this session, and whatever job it is running, on the homeserver. Optional hint: $ARGUMENTS

Session ID: `${CLAUDE_SESSION_ID}` (if that shows unexpanded, use `$CLAUDE_CODE_SESSION_ID`).

Shell state does not persist between Bash calls, so start each one that needs the server with:

    H=${HANDOFF_HOST:-$(grep -oP "^alias hs='mosh \K\S+" ~/dotfiles/.zshrc)}

## 1. Preflight (change nothing on this machine yet)

If any of these fails, stop, say why, and leave the job running.

- `cat /etc/hostname` is not `homeserver`.
- `ssh -o BatchMode=yes -o ConnectTimeout=8 $H true` works.
- `~/dotfiles/sync-setup.sh --status` is `synced` or `syncing N`.
- `ssh $H 'git -C ~/dotfiles pull --ff-only'` succeeds (the server does not auto-pull).
- The cwd exists on the server. Only `~/Projects`, `~/Documents`, `~/Pictures`, `~/Videos` and
  `~/.claude/projects` sync. List every other file the job reads or writes: it needs rsync.
  A git repo outside these (such as `~/dotfiles`) goes by commit and pull; ask before committing.
- The job fits: compare its memory use (`ps -o rss=`) with the **available** column of `ssh $H free -g` (not free). The server has 4 cores
  and **no GPU**. For a GPU job, say how to run it on CPU and roughly how much slower, and ask first.
- You know how to resume it: the checkpoint it writes and the command that loads it. A job that
  can't resume would restart from zero, so say so and ask.

## 2. Stop the job

The job(s) this session started, or the one the hint names; ask before stopping any other process. Write down the command, cwd, environment variables, log and
checkpoint first. Send SIGINT (or SIGTERM), wait for the process to exit (Monitor with an until-loop, not `sleep`), and check that the
checkpoint is newer than the last logged step you expect to keep.

## 3. Move the files

- Not synced: files over 100 MB, model files (`*.pt`, `*.pth`, `*.ckpt`, `*.safetensors`), `nosync` folders, `.venv`, `venv`, `node_modules`, `wandb`, anything outside the
  synced folders. Copy the ones the job needs to the same paths:
  `cd ~ && rsync -aR --info=progress2 ./Projects/x/ckpt.pt $H:`
  Don't copy venvs; rebuild them there (`uv sync`).
  Before copying a big file into a synced folder, add its path (relative to that folder, e.g.
  `/x/ckpt.pt`) to the folder's `.stignore-local` on the server, so it can't be sent on to other machines.
- Then run `~/dotfiles/sync-setup.sh --check` here and again over ssh, so both machines list the
  big files as local-only. Otherwise a fresh one may also sync, or hold up the wait below.
- Transcript: `t=$(ls ~/.claude/projects/*/${CLAUDE_SESSION_ID}.jsonl); stat -c %s "$t"`, then
  `~/dotfiles/sync-setup.sh --wait 600`, then `ssh $H stat -c %s "$t"` must be at least that size.

## 4. Start it on the server

Pick a short name `N`. Write two scripts locally and `scp` them to `$H:.cache/handoff/`
(`ssh $H mkdir -p .cache/handoff` first). This avoids quoting trouble.

`N-job.sh`:

    cd <cwd> && <env vars> <resume command, with CPU device if needed> 2>&1 | tee -a <log>
    exec zsh   # keeps a crash on screen

`N-claude.sh`:

    cd <cwd> && ~/.local/bin/claude --resume ${CLAUDE_SESSION_ID} --fork-session "$(cat ~/.cache/handoff/N.md)"
    exec zsh

`N.md` is the prompt, with every fact needed, because the end of the transcript may not have synced:
you were handed off from <this machine> and are now on the homeserver; the job runs in tmux window
`N-job` (do not start a second copy); command, cwd, log, checkpoint, last step seen; what is left to do.

Launch each in the existing `main` session:

    ssh $H 'tmux has -t main 2>/dev/null || tmux new -d -s main'
    ssh $H 'tmux new-window -d -t main: -n N-job "zsh -lic \"zsh ~/.cache/handoff/N-job.sh\""'

Start the job first. Wait with Monitor and confirm a **new** step in the log that continues from the checkpoint
(`ssh $H 'tmux capture-pane -p -t main:N-job -S -50'`), not from zero. Only then launch `N-claude`
the same way, and `capture-pane` it: it must show this conversation. A trust or login prompt, or
"No conversation found", is a failure. Don't answer prompts for the user; tell them.

If the job fails to start on the server, say so and give the command to restart it here.

## 5. Report

What runs where, the last step before and after, files copied, and the CPU slowdown if any.
Attach with `hs`. Tell the user to `/exit` this session: two live copies would drift apart.
Results written on the server sync back on their own, except files over 100 MB.
