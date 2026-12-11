#!/usr/bin/env python3
"""Check kb notes: dead [[links]], missing ![[embeds]], incomplete frontmatter.
Usage: check_notes.py [--since MIN] [FILE...]   (default: notes modified in the last 240 min)
Exit 1 on any problem."""
import re, sys, time
from pathlib import Path

VAULT = Path.home() / "Projects/kb"
REQUIRED = {"type", "id", "status", "date", "tags", "projects"}
FM_DIRS = {"ideas", "decisions", "experiments", "topics", "projects"}  # sources/daily/inbox/reviews have their own shapes

args = sys.argv[1:]
since = 240
if args[:1] == ["--since"]:
    since, args = int(args[1]), args[2:]
if args:
    files = [Path(a).expanduser().resolve() for a in args]
else:
    cut = time.time() - since * 60
    files = [p for p in VAULT.rglob("*.md")
             if ".obsidian" not in p.parts and "pdf" not in p.parts and p.stat().st_mtime > cut]

# every file in the vault, by stem and by relative path (Obsidian resolves both)
names, paths = set(), set()
for p in VAULT.rglob("*"):
    if p.is_file() and ".git" not in p.parts:
        rel = p.relative_to(VAULT).as_posix()
        paths.add(rel); paths.add(re.sub(r"\.md$", "", rel))
        names.add(p.name); names.add(p.stem)

errors = []
for f in files:
    if not f.is_file():
        errors.append(f"{f}: no such file"); continue
    rel = f.relative_to(VAULT).as_posix()
    text = f.read_text(errors="replace")
    fm = re.match(r"---\n(.*?)\n---\n", text, re.S)
    if f.parts[len(VAULT.parts)] in FM_DIRS:
        keys = set(re.findall(r"^([A-Za-z_]+):", fm.group(1), re.M)) if fm else set()
        if missing := REQUIRED - keys:
            errors.append(f"{rel}: frontmatter missing {sorted(missing)}")
    body = re.sub(r"```.*?```|`[^`\n]*`", "", text, flags=re.S)  # ignore code
    for m in re.finditer(r"(!?)\[\[([^\]]+)\]\]", body):
        target = re.split(r"\\?[|#]", m.group(2))[0].strip()
        if target and target not in names and target not in paths:
            errors.append(f"{rel}: {'embed' if m.group(1) else 'link'} [[{m.group(2)}]] not found")

print(f"checked {len(files)} notes")
for e in errors:
    print("FAIL", e)
sys.exit(1 if errors else 0)
