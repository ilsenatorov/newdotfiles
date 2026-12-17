---
name: show
description: Use when the user types /show or asks to see, open, view or inspect the whole build, assembly or model of a CAD/3D-printing/PCB repo in a live interactive 3D viewer (repos with build123d/CadQuery build scripts, .step, .stl or .kicad_pcb files).
---

# /show: the whole build in the OCP viewer

Viewer: `ocp_viewer` standalone server in the build123d venv, shown in a browser tab. No FreeCAD.
Each repo gets one committed loader, `show.py`, that puts every part in the viewer with colours.
`/show` = find or write that loader, (re)build if stale, start the viewer if needed, run the loader, look at it, report.

## 1. Find the loader
`git ls-files '*show.py'`. If one exists and still matches the repo's build, skip to step 3. Old FreeCAD loaders
(`import FreeCAD`) are legacy: rewrite them as below, don't run them.

## 2. Write the loader
Read the repo's AGENTS.md/CLAUDE.md/README for the build command and outputs first. The loader:
```python
from pathlib import Path
from build123d import Pos, import_step
from ocp_viewer import show

here = Path(__file__).resolve().parent
housing = import_step(here / "out/housing.step")
tongue = Pos(-15.3, 0, 1.75) * import_step(here / "out/tongue.step")   # fitted position
show(housing, tongue, names=["housing", "tongue"], colors=["#1c7ed6", "#e8590c"], port=3939)
```
- **Most detailed source wins:** the repo's assembly function (import it, don't copy it) > per-part STEP > STL.
- **Colours** by material: printed plastic, TPU black, steel silver, aluminium, battery black, PCB green.
- **Every `.kicad_pcb`:** `kicad-cli pcb export step -f --subst-models --include-tracks --include-pads --include-zones --include-silkscreen --include-soldermask --user-origin <the generator's board origin> -o out/…/board.step <pcb>`,
  then `import_step` it and move it to where the build puts the board (KiCad puts the board's bottom face at z=0).
- Paths from `__file__`. Mention the loader in the repo's AGENTS.md next to the build commands.

## 3. Build if stale
If the loader's inputs (`out/…`) are missing or older than the sources, run the repo's build first.

## 4. Run it
1. `curl -s -o /dev/null http://127.0.0.1:3939/` fails → start the server in the background:
   `~/.venvs/build123d/bin/python -m ocp_viewer --host 127.0.0.1 --port 3939` (`run_in_background`), then `xdg-open http://127.0.0.1:3939/`.
2. `~/.venvs/build123d/bin/python <abs path>/show.py`. It prints nothing on success; a connection error means the server isn't running.
3. Leave the server running; stop only the one you started.

## 5. Check it, then report
You can't see the browser. Check positions numerically (`BoundBox` of each part) and also run the cad-render skill
for a PNG you can open. Tell the user what's shown and what is still a placeholder.

## 6. When the user points at the model
The `ocp-viewer` MCP server reads this viewer. When the user says "this face", "here" or "that edge", call
`get_selection` rather than asking for coordinates. `render` shows what they see, `highlight` marks what you mean,
`measure` checks a distance. Call its `guide` tool once before the first use. Pass the port if several viewers are open.
No tools listed: `claude mcp add --scope user ocp-viewer -- ~/.venvs/build123d/bin/python -m ocp_viewer_core.mcp`
(needs `uv pip install --python ~/.venvs/build123d/bin/python 'ocp-viewer-core[mcp]==1.3.0'`), then restart the session.

| Symptom | Cause / fix |
|---|---|
| connection refused | server not running: step 4.1 |
| parts all at the origin | `Pos(...) *` missing on the moved parts |
| `Could not add 3D model … ${KICAD…_3DMODEL_DIR}` | footprint model missing: fetch STEP models (e.g. `easyeda2kicad --3d`) or keep the placeholder |
| old model still shown | the viewer keeps the camera but replaces objects: re-run show.py, or reload the tab |
