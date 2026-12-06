# Sources of the pipeline schematics

The two schematics in the main README, `docs/images/cageseq_mapping-half_{light,dark}.svg` and
`docs/images/cageseq_cager-half_{light,dark}.svg`, are drawn from the files in this directory.

| File                                     | What it is                                                                                         |
| ---------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `cageseq_mapping-half.yaml`              | Layout of the mapping half: stations, lines, files and notes, at fixed coordinates in pixels       |
| `cageseq_cager-half.yaml`                | Layout of the CAGEr half                                                                           |
| `colours.yaml`                           | One colour per functional part of the pipeline (legend text, light and dark theme)                 |
| `build_schematics.py`                    | Draws a layout as SVG with the nf-core glyphs and reports overlapping labels                       |
| `render_schematics.sh`                   | Runs `build_schematics.py`, then Inkscape, to write the SVG files the README shows                 |
| `check_colours.py`                       | Colour difference of every pair of line colours under colour blindness simulation and in greyscale |
| `nf-core-metromap-components_v1.1.0.svg` | The nf-core metro map component sheet that the glyphs are copied from                              |
| `fonts/`                                 | Maven Pro, the font of the nf-core sheet                                                           |

## Regenerating the images

Edit a layout (or `colours.yaml`), then, from the repository root:

```bash
bash docs/images/schematics-source/render_schematics.sh
```

It needs Python 3 with `pyyaml` and `pillow`, and Inkscape 1.x. The script prints the layout problems it finds (labels
that overlap a label, a glyph or a line, or run off the canvas); fix them in the layout and run it again. Set `PNG_DIR`
to a directory outside the repository to get PNG copies as well. After a colour change, run
`python3 docs/images/schematics-source/check_colours.py` (needs `colorspacious`).

## Credits and licences

- Glyphs: "Metromap style pipeline workflow components" v1.1.0, designed by James A. Fellows Yates and nf-core, updated
  by Maxime Garcia and Louis Le Nézet; CC0 1.0 (public domain). From the
  [nf-core workflow schematics guidelines](https://nf-co.re/docs/community/brand/workflow-schematics).
- Font: Maven Pro, copyright 2011 The Maven Pro Project Authors; SIL Open Font License 1.1 (`fonts/OFL.txt`).
