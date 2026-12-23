---
name: project-kb
description: Maintain the central Obsidian vault (~/Projects/kb). Use to log an idea, result, experiment or decision, to sync the vault at the end of a session, add or fix figures, or for the weekly review ("log this", "update the kb", "add a figure to the kb", "weekly review"), or to add / import / backfill an old project into the vault. Add a figure or diagram when one explains the system or the results better than prose.
---

# project-kb

Motto: **why say 10 words when one image would suffice.**

Vault: `~/Projects/kb/`. Rules live in `~/Projects/kb/CLAUDE.md` (read it first; it wins over this file).
Never commit or push in the vault (reading git history is fine). Never edit `sources/pdf/`.
**No secrets.** Never copy tokens, keys, passwords, `.env` or config values into the vault (it is synced and
committed). Describe them ("bot token in `.env`"), never quote them.

Layout: `index.md` · `experiments/ decisions/ ideas/ sources/ topics/ projects/` · `daily/YYYY-MM-DD.md` ·
`assets/<project>/` (figures). Note file = `I<NN>|E<NN>|D<NN>-slug.md` for ideas/experiments/decisions (next free number per type; date goes in `date:`); frontmatter `type, id, status, date, tags, projects`.

## Log a result / decision / idea
1. Reuse an existing note on the topic if there is one; else create `<folder>/<I|E|D><NN>-slug.md` (next free number).
2. Experiments: Question · Setup · Result · Caveats · Next. Decisions: Decision · Overrides · Why · Consequences.
   Numbers get a source path `<project>:path` and a label: measured / simulated / from paper.
3. **Visualise when it helps (not required).** A figure is not mandatory for every note. Add one when there is a good figure that explains the system, or results that a figure explains better than words (comparisons, trends, distributions, pipelines). Skip it for notes that are plain text (a short decision, a small idea, a log entry); do not invent a filler figure. If you add one, put it right under the title or the Result heading, before the prose, and cut the sentences it makes redundant:
   1. Look for an existing figure in the repo (`repo:` of the hub, `results/`, `figures/`, `out/`). Newest first; check it matches the numbers you quote.
   2. Else plot from the results file (matplotlib, `dataviz` skill). Save the script beside the image. Do not re-run the experiment.
   3. Else a Mermaid diagram (pipeline, decision, timeline, relations), <=10 nodes.
   4. Else no figure; that is fine.
4. Copy and embed:
   ```bash
   mkdir -p ~/Projects/kb/assets/<project>
   magick SRC -resize '1600x1600>' -strip ~/Projects/kb/assets/<project>/<note-slug>-<what>.png   # PDF: pdftoppm -png -r 150 -singlefile
   ```
   ```
   ![[<note-slug>-<what>.png|600]]
   *What it shows. Source: `<project>:path`. measured|simulated|paper. YYYY-MM-DD.*
   ```
   Then open the copied image and confirm it shows what the caption says. Third-party art is allowed if captioned as such with its source; skip student names/faces and stale renders.
5. Append one line to today's `daily/` note (`- [project] ... [[note]]`); update the project hub; update `index.md` if a status changed.

Syntax help (embeds, callouts, Mermaid, properties): `obsidian:obsidian-markdown`.

## End-of-session sync
Goal: nothing from this session lives only in the chat. Run it before closing Claude Code.
1. Collect: scan the conversation, and the project repo's `git log --since=<session start>` plus `git status` (read-only), for results, decisions, ideas, failed attempts and open questions.
2. For each item: a note (reuse one if it exists; see "Log a result / decision / idea") and a line in today's `daily/` note. Add a figure where it explains something better than words. Update the project hub and `index.md` if a status changed.
3. Correct any older note this session's results contradict, and say so in the daily log.
4. Run `~/.claude/skills/project-kb/check_notes.py` (notes modified in the last 4 h; `--since MIN` or file args to change). It must exit 0: fix every FAIL (dead `[[link]]`, missing `![[embed]]`, incomplete frontmatter) and rerun. It does not check data-link paths (`okinawa:...`); check those by hand.
5. Report: files created/edited (paths), anything you could not log or verify, open questions for the user. Last line: "safe to close" or what is still missing.

## Backfill an old project
Input: one or more repo paths under `~/Projects`. One project at a time, fully.

Layout: `~/Projects/<folder>/<repo>`. One repo = one project = one hub `P-<repo>`. Exceptions:
`BDT/` is one project (a course; its year folders are runs). `DIY/totem_case` + `DIY/zmk-config` = `P-totem-keyboard`;
`climbing/kilter-gpt` + `kilter-gpt-android` = `P-kilter-gpt`; `climbing/pfalz_guidebook` + `BoulderFinder` = `P-pfalz-bouldering`;
`PhD/rindti` + `pliers` + `rindti-paper` = `P-pliers`; `PhD/ProtPreTrain` = `P-STEP`. A hub spanning several repos has
`repo: [<path>, <path>]` and prefixes data links with the repo folder name.
Skip: `DIY/graphite-coach`, `DIY/freecad-mcp` (third-party clone), `climbing/instareels`, `climbing/chalkbag_buckle`,
`climbing/BoltSorter`, `climbing/climbest*`, `climbing/lattice`, `PhD/structbioinf2021`. Ask before other merges or skips.

1. **Skip check:** if a hub with that `repo:` exists, only add what is missing; never duplicate notes.
2. **Read the project, not just the code:** README, CLAUDE.md, docs/, `*.md`, report/paper PDFs and figures,
   `git log --oneline | head -50` and first/last commit dates (git is fine in the *project* repo).
3. **Hub** `projects/P-<name>.md`: frontmatter as in the vault `CLAUDE.md`, plus `area:` and `repo:`
   (status `active|paused|done|abandoned`). Body: 2-4 sentences (what, why, first-last commit, where it ended up),
   `## Outcome` (results with source path and measured/simulated/paper label), `## Key files`, `## Notes`.
4. **Only the non-obvious** gets its own note (usually 0-5 per project; names and frontmatter as in "Log" above;
   the project's own era goes in the body): choices someone would otherwise re-litigate, unfinished directions
   (`open`, or `dropped` with why), results with numbers. No notes that restate the README.
5. **Cross-link** with `topics/` and other hubs. A shared concept is a tag or a section in the closest topic hub, not a new topic.
6. **Once at the end:** add the hub to `index.md` under its area; one `daily/` line: `- [<name>] backfilled: hub + N notes`.
7. **Check:** `check_notes.py` on every new file; every `<project>:<path>` exists under `repo:`;
   `grep -riE "token|secret|password|api[_-]?key"` over the new files is clean or only descriptive.
8. **Report:** files created, what is uncertain (guessed status, unverified results), questions.

In a batch, do one pilot, let the user approve it, then continue.

## Weekly review
Report, don't silently fix: ideas open >7 days; experiments `in-progress` with no daily mention >3 days;
data links whose target is missing; decisions nothing links to; notes contradicting newer ones;
`![[...]]` embeds with missing files
(`grep -rhoE '!\[\[[^]|]+' ~/Projects/kb --include='*.md'` then `find ~/Projects/kb/assets -name <file>`).
End with the decisions needed from the user.
