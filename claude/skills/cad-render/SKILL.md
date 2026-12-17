---
name: cad-render
description: Render STEP or STL parts to PNG images headlessly (no FreeCAD, no display), including assembled views and cross-sections. Use this whenever someone wants to see a 3D model, get images of a part, check how parts fit together, or look inside a part with a section view, even if they only say "show me the part" or "what does it look like". For a full spec-to-print workflow, use print-part, which calls this. To open a live interactive viewer for the user, use the show skill.
---

# CAD render

Renders parts with pyvista, offscreen. Run it with the build123d venv; it needs nothing else:

```bash
~/.venvs/build123d/bin/python ~/.claude/skills/cad-render/scripts/render.py --out out/render --part out/part.step
```

| Option | Use |
|---|---|
| `--part PATH[@X,Y,Z][#RRGGBB]` | Add a STEP or STL part, optionally moved and coloured. Repeat it for assemblies. |
| `--views iso,top,front,right,bottom` | Choose views. The default is iso, top, front, right and bottom. |
| `--section x=12` | Add a capped cut view at that plane on x, y or z. The kept side is the lower one (x<12), seen from +x. |
| `--name assembly` | Set the file prefix. The default is the first part's name. |
| `--size 1400x1000` | Set the image size. |

It prints the overall size in mm. Compare it with the dimensions the script reported. STEP is tessellated first, so edges are not outlined; STL and STEP look the same.

An assembly example, with the second part moved into its fitted position:

```bash
~/.venvs/build123d/bin/python ~/.claude/skills/cad-render/scripts/render.py --out out/render --name assembled \
  --part out/housing.step --part "out/tongue.step@-15.3,0,1.75#e8590c" --section x=12
```

## Look at every image

Read `<name>_sheet.png` first: it holds every view in one image. Open a single view when a detail needs a closer look. The script rejects blank images, but it can't tell whether the model is right:

- **Scale:** the printed size must match the known dimensions. A section is the best place to catch parts in the wrong position.
- **Fit:** in sections, clearances should look even and nothing should overlap.
- **Features:** holes, slits and chamfers should appear where the design puts them.

## Sharing images

Say what each image shows. `SendUserFile` can fail outside a project thread. If it does, put the images in an Artifact page, as print-part does, and give the local paths too.
