---
name: project-kb
description: Read and write the central knowledge base (Obsidian vault at ~/Projects/kb) from any project, and backfill an old project into it. Use when the user mentions the kb, knowledge base, vault, notes, ideas or decisions to record, asks "what did I decide about X", or asks to add / import / backfill a project (or several) into the knowledge base.
---

# Central knowledge base

Vault: `~/Projects/kb`. The schema is `~/Projects/kb/CLAUDE.md`; read it first, every time. It is the single
source for folders, file names, frontmatter and linking. This skill only adds how to use it from other projects.

Hard rules (from the vault setup):
- **Never run git in `~/Projects/kb`.** The server commits nightly; git from two machines corrupts the synced `.git`.
- **Never write to `inbox/`** (bot captures only) and never edit `papers/pdf/` or other raw sources.
- **Sync safety:** prefer creating new files. Edit shared files (`index.md`, `daily/<today>.md`, existing notes)
  once per session, at the end, in one write each.
- **No secrets.** Never copy tokens, keys, passwords, `.env` or config values into the vault (it is synced and
  committed). Describe them ("bot token in `.env`"), never quote them.
- **Link data, never copy it.** Paths as `<project>:<path relative to the hub's repo:>`. Mark each number as
  measured / simulated / from a paper, and give its source path.
- `okinawa/` keeps its own vault (`~/Projects/okinawa/kb/`) until it migrates (~2026-12-23). Don't backfill it.

## Upkeep (working in any project)
- Find the project's hub: `grep -l "repo: ~/Projects/<path>" ~/Projects/kb/projects/*.md`. No hub and the work
  produced a decision, result or idea worth keeping → run the backfill below first.
- Decision made → `decisions/`; idea or open question → `ideas/` (`status: open`); result → `experiments/`.
  Link each to the hub (`[[P-<name>]]`) and set `projects: [<name>]`.
- End of session: one entry in `daily/<today>.md` tagged with the project.

## Backfill an old project (the routine)
Input: one or more repo paths under `~/Projects`. Do one project at a time, fully.

Layout: `~/Projects/<topic>/<repo>`. **One repo = one project = one hub** `P-<repo>`. The topic folder
(`DIY`, `climbing`, `PhD`, `smtb`, `bots`, `fun`, ...) is a cluster: put it as the first tag (lowercase) and list
the hub under that topic's heading in `index.md`. Cross-cluster concepts still go to `topics/`.
Exceptions: `BDT/` is one project (a course; `2025/`, `2026/`, `2026_Q4/` are its runs), and `climbot` lives in
both `bots/` and `climbing/` (one hub, both paths noted). `DIY/totem_case` + `DIY/zmk-config` = one project,
`P-totem-keyboard`; `climbing/kilter-gpt` + `kilter-gpt-android` = `P-kilter-gpt`;
`climbing/pfalz_guidebook` + `BoulderFinder` = `P-pfalz-bouldering`.
`PhD/rindti` + `pliers` + `rindti-paper` = `P-pliers`; `PhD/ProtPreTrain` = `P-STEP`. A hub spanning several repos has `repo: [<path>, <path>]` and prefixes paths with the repo
folder name. Not projects, skip: `okinawa/` (see above), `DIY/graphite-coach`, `DIY/freecad-mcp` (third-party clone),
`climbing/instareels`, `climbing/chalkbag_buckle`, `climbing/BoltSorter`, `climbing/climbest*`, `climbing/lattice`,
`climbing/climbot` (stale copy of `bots/climbot`), `PhD/structbioinf2021`. The user decides merges and skips; ask before merging others.

1. **Skip check:** if a hub with that `repo:` already exists, only add what is missing; never duplicate notes.
2. **Read the project, not just the code:** README, CLAUDE.md, docs/, notes, `*.md`, report/paper PDFs or
   figures by name, `git log --oneline | head -50` and first/last commit dates (git is fine in the *project* repo).
   Skim code only to answer "what does it do and what came out of it".
3. **Write the hub** `projects/P-<name>.md`:
   ```
   ---
   type: project
   id: P-<name>
   status: active|paused|done|abandoned
   date: <today>
   tags: [...]
   projects: [<name>]
   repo: ~/Projects/<path>
   ---
   # <Name>
   <2-4 sentences: what it is, why, when it ran (first–last commit), where it ended up.>
   ## Outcome
   <results, each with a source path and measured/simulated/paper label>
   ## Key files
   <entry points and results, as <name>:<path>>
   ## Notes
   <links to the notes below>
   ```
4. **Extract only the non-obvious** into separate notes (usually 0–5 per project, file `YYYY-MM-DD-slug.md`
   with today's date; the project's own era goes in the body):
   - `decisions/`: choices with a reason that someone would otherwise re-litigate.
   - `ideas/`: unfinished directions, TODOs worth keeping, "would be nice" (`status: open`, or `dropped` with why).
   - `experiments/`: a result with numbers.
   Don't create notes that restate the README.
5. **Cross-link:** search `topics/` and other hubs for overlap. When a second project touches the same
   concept, create or extend `topics/<concept>.md` and link both.
6. **Once at the end:** add the hub to `index.md` under Projects → `### <Topic folder>` (and any new topic under Topics); append one
   `daily/<today>.md` entry: `- [<name>] backfilled: hub + N notes`.
7. **Check before reporting:** every new file has the frontmatter; every `[[link]]` in the new files resolves
   to an existing file; every cited `<project>:<path>` exists under the hub's `repo:` (docs move; this
   catches stale paths); no file was written outside the typed folders; `grep -riE "token|secret|password|api[_-]?key"`
   over the new files is clean or only descriptive.
8. **Report:** files created, anything uncertain (status guessed, results unverified), questions for the user.

Batch of projects: run the pilot on one, let the user approve the result, then continue; report per project.
