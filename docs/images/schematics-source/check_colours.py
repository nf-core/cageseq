#!/usr/bin/env python3
"""Check that the line colours of the schematics stay distinct.

Reads the line colours from colours.yaml (the same file build_schematics.py
uses) and, for every pair of colours, prints the perceptual distance between
them in four conditions:

  normal      ordinary colour vision
  protan      protanopia  (no L cones), full severity
  deutan      deuteranopia (no M cones), full severity
  tritan      tritanopia  (no S cones), full severity

and their lightness difference in greyscale.

Distances are Delta E in CAM02-UCS (Luo et al. 2006), the colour-difference
space of colorspacious. The colour-blindness simulation is that of Machado,
Oliveira and Fernandes (2009), as implemented in colorspacious. Greyscale is
judged by the difference in CIE L* (0 black, 100 white).

Thresholds used for the verdict (printed at the end):
  Delta E >= 20 in every condition: the two lines are easy to tell apart.
  L* difference >= 10: the two lines also differ in greyscale.
These are rules of thumb, not standards; the report quotes the numbers.

Usage:
  python3 check_colours.py [colours.yaml] [--theme light|dark]

Needs: colorspacious, numpy, pyyaml.
"""

import itertools
import sys
from pathlib import Path

import numpy as np
import yaml
from colorspacious import cspace_convert, deltaE

# --- Read the palette -------------------------------------------------------
# colours.yaml holds one entry per functional part: a name for the legend and
# a hex colour per theme. Only the line colours are checked here.
args = [a for a in sys.argv[1:] if not a.startswith("--")]
theme = "dark" if "--theme" in sys.argv and sys.argv[sys.argv.index("--theme") + 1] == "dark" else "light"
palette_file = Path(args[0]) if args else Path(__file__).with_name("colours.yaml")
palette = yaml.safe_load(palette_file.read_text())
lines = {key: entry[theme] for key, entry in palette["lines"].items()}


def hex_to_rgb1(hex_colour):
    """'#AA3377' -> array of sRGB values in 0..1."""
    h = hex_colour.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


# --- Simulate each condition -------------------------------------------------
# For each condition, convert every colour to how it appears in that
# condition (still sRGB 0..1). "normal" is the colour itself.
conditions = {
    "normal": None,
    "protan": {"name": "sRGB1+CVD", "cvd_type": "protanomaly", "severity": 100},
    "deutan": {"name": "sRGB1+CVD", "cvd_type": "deuteranomaly", "severity": 100},
    "tritan": {"name": "sRGB1+CVD", "cvd_type": "tritanomaly", "severity": 100},
}
seen = {}
for cond, space in conditions.items():
    seen[cond] = {}
    for key, hex_colour in lines.items():
        rgb = hex_to_rgb1(hex_colour)
        if space is not None:
            rgb = np.clip(cspace_convert(rgb, space, "sRGB1"), 0, 1)
        seen[cond][key] = rgb


def lightness(rgb):
    """CIE L* of an sRGB colour: what it becomes in greyscale."""
    return cspace_convert(rgb, "sRGB1", "CIELab")[0]


# --- Compare every pair -------------------------------------------------------
# One row per pair: Delta E in each condition, the smallest of them, and the
# greyscale L* difference.
print(f"palette: {palette_file}  theme: {theme}")
print(f"{'pair':<34}" + "".join(f"{c:>8}" for c in conditions) + f"{'min':>8}{'dL*':>8}")
worst_de, worst_dl = (None, 1e9), (None, 1e9)
for a, b in itertools.combinations(lines, 2):
    des = [deltaE(seen[c][a], seen[c][b], input_space="sRGB1") for c in conditions]
    dl = abs(lightness(hex_to_rgb1(lines[a])) - lightness(hex_to_rgb1(lines[b])))
    print(f"{a + ' / ' + b:<34}" + "".join(f"{d:8.1f}" for d in des) + f"{min(des):8.1f}{dl:8.1f}")
    if min(des) < worst_de[1]:
        worst_de = (f"{a} / {b}", min(des))
    if dl < worst_dl[1]:
        worst_dl = (f"{a} / {b}", dl)

# --- Lightness of each colour, and verdict -------------------------------------
print()
for key, hex_colour in lines.items():
    print(f"{key:<16} {hex_colour}  L* = {lightness(hex_to_rgb1(hex_colour)):5.1f}")
print()
print(f"smallest Delta E over all conditions: {worst_de[1]:.1f} ({worst_de[0]})"
      f" -> {'pass' if worst_de[1] >= 20 else 'BELOW 20'}")
print(f"smallest greyscale L* difference:     {worst_dl[1]:.1f} ({worst_dl[0]})"
      f" -> {'pass' if worst_dl[1] >= 10 else 'below 10'}")
