#!/usr/bin/env python3
"""Draw the CAGEseq2 pipeline schematics from their layout files.

Each schematic is described by a layout file (YAML) in this directory:
stations, the lines that run through them, input and output files, and
free-text notes, all at fixed coordinates in pixels. This script turns a
layout into an SVG, in a light and a dark variant, drawn with the nf-core
metro map glyphs (station markers, line start and stop markers, file icons),
which it copies out of the nf-core component sheet kept beside it:

  nf-core-metromap-components_v1.1.0.svg
    "Metromap style pipeline workflow components" v1.1.0, by James A. Fellows
    Yates, Maxime Garcia, Louis Le Nezet and nf-core; CC0 (public domain).

Usage:
  python3 build_schematics.py LAYOUT.yaml [LAYOUT.yaml ...] [--outdir DIR]

For LAYOUT `name.yaml` it writes, in --outdir (default: this directory's
parent, docs/images):
  name_light.src.svg, name_dark.src.svg   SVG with the text kept as text
                                          (needs the Maven Pro font to show)
and prints the text sizes and a list of layout problems: labels that overlap
each other, a glyph or a line; file icons that overlap; anything that runs
off the canvas; line ends outside a station (gaps at joins); lines that bend
before the tip of a start triangle; slanted segments. render_schematics.sh
then converts the text to paths and writes the SVG and PNG files that the
README shows.

Needs: pyyaml, pillow (to measure text with the Maven Pro font).
"""

import argparse
import math
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import yaml
from PIL import ImageFont

HERE = Path(__file__).resolve().parent

# --- Units and the nf-core glyph geometry ----------------------------------
# The component sheet is drawn in millimetres; its notes give a line width of
# 10 px, which is its 2.64583 mm at 96 dpi. Everything here is in pixels, and
# glyph geometry from the sheet is scaled by PX_PER_MM.
PX_PER_MM = 96 / 25.4
LINE_WIDTH = 2.64583 * PX_PER_MM           # 10 px, the line and outline width of the set
STATION_R = 2.6458333 * PX_PER_MM          # 10 px, radius of the round station
SQUARE_SIDE = 5.2916679 * PX_PER_MM        # 20 px, side of the square (optional) station
SQUARE_RX = 0.79374874 * PX_PER_MM         # 3 px, corner radius of the square station
STACK_SHIFT = 2.6458333 * PX_PER_MM        # 10 px, shift of each back copy of a double/multiple file icon
STOP_LENGTH = 7.9375 * PX_PER_MM           # 30 px, length of the stop bar

# Geometry of the start marker in the sheet (label "start"): a short bar and a
# triangle pointing along the line; the line leaves from its centre line.
START_PATH = "m 60.85365,52.91615 v 7.9375 H 63.5 L 67.46875,56.885417 63.5,52.916667 v -5.17e-4 z"
START_ORIGIN = (60.85365, 56.885417)       # back edge, centre line: placed on the line's first point

# Maven Pro (SIL Open Font License, fonts/OFL.txt), kept beside the sources
FONT_FILE = HERE / "fonts" / "MavenPro-wght.ttf"

# --- Text sizes ---------------------------------------------------------------
# Text sizes are set as they appear to a reader. On github.com the README
# column is about DISPLAY_WIDTH px wide, and an image wider than that is scaled
# down to fit, so a font of `size` px in a map `width` px wide is shown at
# size * DISPLAY_WIDTH / width px. BASE_SIZES are the sizes of the 2026-12-06
# version (drawn on a REFERENCE_WIDTH canvas); each element is drawn so that it
# is shown `text_increase_pt` points larger than that (1 pt = 4/3 px), on
# whatever canvas width the layout has. A layout can lower the increase for
# single elements with `text_increase_pt_for: {element: points}`.
DISPLAY_WIDTH = 880
REFERENCE_WIDTH = 2700
BASE_SIZES = {
    "label": 32,          # station name
    "detail": 25,         # grey rows under a station name ("sublabels")
    "caption_title": 27,  # first row of a file caption
    "caption": 25,        # further rows of a file caption
    "note": 25,           # free text
    "title": 40,
    "subtitle": 24,
    "legend_title": 26,
    "legend": 26,         # legend rows
    "credit": 15,         # glyph credit, bottom right
    "band": 5.29167 * PX_PER_MM,  # format label in the band of a file icon (as in the nf-core sheet), before scaling
}


# --- Read the file icon out of the nf-core sheet -----------------------------
def read_file_icon(sheet_path):
    """Return the parts of the single file icon of the sheet ("Files" layer,
    group g18488): the white body, the black outline, the black band, and the
    centre of the band, where the format label is written.

    The double and multiple icons of the sheet are this icon repeated, each
    back copy shifted STACK_SHIFT up and to the right; Schematic.draw_file()
    does the same."""
    svg_ns = "{http://www.w3.org/2000/svg}"
    root = ET.parse(sheet_path).getroot()
    group = next(g for g in root.iter(svg_ns + "g") if g.get("id") == "g18488")
    paths = {p.get("id"): p.get("d") for p in group.iter(svg_ns + "path")}
    text = next(group.iter(svg_ns + "text"))
    return {
        "body": paths["path6276-4"],
        "outline": paths["path5862"],
        "band": paths["rect18347"],
        # the label of the sheet is centred at x = 140.339; the band's middle is at y = 105.72
        "label_x": float(text.get("x")),
        "band_mid_y": 101.8646 + (109.5736 - 101.8646) / 2,
        # the body runs from y = 92.6 to 116.4; this centre is where the icon is anchored
        "centre": (140.34, 104.5),
        "half_size": (11.0 * PX_PER_MM, 12.0 * PX_PER_MM),
    }


# --- Text measurement ------------------------------------------------------------
# Labels are set in Maven Pro, the font of the nf-core sheet. Their width is
# measured with the font itself, so that the overlap check below is exact.
_font_cache = {}


def text_width(text, size, weight):
    """Width in px of `text` in Maven Pro at `size` px and `weight` (a named style)."""
    key = (size, weight)
    if key not in _font_cache:
        font = ImageFont.truetype(str(FONT_FILE), size=size)
        font.set_variation_by_name(weight)
        _font_cache[key] = font
    return _font_cache[key].getlength(text)


def esc(text):
    """Escape text for SVG."""
    return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


# --- Geometry of lines ------------------------------------------------------------
def offset_polyline(points, offset):
    """Shift a polyline sideways by `offset` px (positive: to the left of the
    direction of travel, in screen coordinates), keeping corners mitred.
    Used to draw two or three lines side by side along the same track."""
    if offset == 0 or len(points) < 2:
        return [tuple(p) for p in points]
    normals = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        dx, dy = x1 - x0, y1 - y0
        length = math.hypot(dx, dy)
        normals.append((dy / length, -dx / length))
    shifted = []
    for i, (x, y) in enumerate(points):
        if i == 0:
            nx, ny = normals[0]
            shifted.append((x + offset * nx, y + offset * ny))
        elif i == len(points) - 1:
            nx, ny = normals[-1]
            shifted.append((x + offset * nx, y + offset * ny))
        else:
            (ax, ay), (bx, by) = normals[i - 1], normals[i]
            denom = 1 + ax * bx + ay * by
            shifted.append((x + offset * (ax + bx) / denom, y + offset * (ay + by) / denom))
    return shifted


def rounded_path(points, radius):
    """SVG path data for a polyline whose corners are rounded with quadratic
    curves, like the 45 and 90 degree bends of the nf-core line pieces."""
    pts = [tuple(p) for p in points]
    d = [f"M {pts[0][0]:.2f} {pts[0][1]:.2f}"]
    for i in range(1, len(pts) - 1):
        (x0, y0), (x1, y1), (x2, y2) = pts[i - 1], pts[i], pts[i + 1]
        len_in, len_out = math.hypot(x1 - x0, y1 - y0), math.hypot(x2 - x1, y2 - y1)
        cut = min(radius, len_in / 2, len_out / 2)
        ax, ay = x1 - (x1 - x0) / len_in * cut, y1 - (y1 - y0) / len_in * cut
        bx, by = x1 + (x2 - x1) / len_out * cut, y1 + (y2 - y1) / len_out * cut
        d.append(f"L {ax:.2f} {ay:.2f} Q {x1:.2f} {y1:.2f} {bx:.2f} {by:.2f}")
    d.append(f"L {pts[-1][0]:.2f} {pts[-1][1]:.2f}")
    return " ".join(d)


def segment_hits_box(p, q, box, pad=0):
    """True if the straight segment p-q passes through the box (x0, y0, x1, y1).
    Sampled every 4 px: exact enough for a layout check."""
    x0, y0, x1, y1 = box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad
    steps = max(1, int(math.hypot(q[0] - p[0], q[1] - p[1]) / 4))
    for k in range(steps + 1):
        x = p[0] + (q[0] - p[0]) * k / steps
        y = p[1] + (q[1] - p[1]) * k / steps
        if x0 <= x <= x1 and y0 <= y <= y1:
            return True
    return False


def boxes_overlap(a, b, pad=0):
    return not (a[2] + pad <= b[0] or b[2] + pad <= a[0] or a[3] + pad <= b[1] or b[3] + pad <= a[1])


# --- The drawing ----------------------------------------------------------------------
class Schematic:
    """Builds one SVG from a layout and a theme, and records the bounding box
    of everything it draws, for the layout check."""

    def __init__(self, layout, colours, theme_name, icon):
        self.layout = layout
        self.theme = colours["theme"][theme_name]
        self.line_colours = {k: v[theme_name] for k, v in colours["lines"].items()}
        self.line_names = {k: v["name"] for k, v in colours["lines"].items()}
        self.icon = icon
        self.style = layout.get("style", {})
        self.corner_radius = self.style.get("corner_radius", 40)
        # file icons are shown `file_scale` times the size they had in the 2026-12-06 version (which drew
        # them at the size of the nf-core sheet on a REFERENCE_WIDTH canvas), whatever the canvas width
        self.file_scale = self.style.get("file_scale", 1.0) * layout["canvas"]["width"] / REFERENCE_WIDTH
        self.sizes = self.text_sizes()
        self.label_size = self.sizes["label"]
        self.detail_size = self.sizes["detail"]
        self.layers = {name: [] for name in ("background", "lines", "markers", "stations", "files", "text")}
        self.label_boxes = []     # (box, description)
        self.glyph_boxes = []     # (box, description)
        self.segments = []        # (p, q, description) of every drawn line
        self.line_ends = []       # (point, description) of line ends without a start or stop marker
        self.start_runs = []      # (straight length after the start point, description)
        self.band_sizes = []      # (format label, font size) of every file icon
        self.stations = layout.get("stations", {})

    def text_sizes(self):
        """Font size in px of each kind of text, from BASE_SIZES and the
        increase in points the layout asks for (see "Text sizes" above)."""
        width = self.layout["canvas"]["width"]
        increase = self.style.get("text_increase_pt", 0)
        per_element = self.style.get("text_increase_pt_for", {}) or {}
        sizes = {}
        for name, base in BASE_SIZES.items():
            shown_before = base * DISPLAY_WIDTH / REFERENCE_WIDTH
            shown_now = shown_before + per_element.get(name, increase) * 4 / 3
            sizes[name] = round(shown_now * width / DISPLAY_WIDTH, 1)
        return sizes

    def size_report(self):
        """Rows of (element, px in the drawing, pt shown on github.com, pt more
        than the 2026-12-06 version), for the report."""
        width = self.layout["canvas"]["width"]
        rows = []
        for name, size in self.sizes.items():
            shown_pt = size * DISPLAY_WIDTH / width * 3 / 4
            before_pt = BASE_SIZES[name] * DISPLAY_WIDTH / REFERENCE_WIDTH * 3 / 4
            rows.append((name, size, shown_pt, shown_pt - before_pt))
        return rows

    # --- positions -------------------------------------------------------------------
    def point(self, ref):
        """A path point: a station id, a file id or an [x, y] pair."""
        if isinstance(ref, str):
            if ref in self.stations:
                s = self.stations[ref]
                return (s["x"], s["y"])
            for f in self.layout.get("files", []):
                if f.get("id") == ref:
                    return (f["x"], f["y"])
            raise KeyError(f"unknown point '{ref}'")
        return (float(ref[0]), float(ref[1]))

    # --- text -------------------------------------------------------------------------
    def text_block(self, x, y, rows, anchor, description, check=True):
        """Write rows of text (each a dict: text, size, weight, colour) with
        the first baseline at y, aligned by `anchor`; record the box.
        Maven Pro rises about 0.76 of the font size above the baseline and
        drops 0.22 below it; rows are 1.18 font sizes apart."""
        out, top, widths = [], None, []
        baseline = y
        for i, row in enumerate(rows):
            size = row["size"]
            if i > 0:
                baseline += size * 1.18
            weight = row.get("weight", "Regular")
            svg_weight = {"Regular": 400, "Medium": 500, "SemiBold": 600, "Bold": 700}[weight]
            colour = row.get("colour", self.theme["ink"])
            style = row.get("style", "")
            out.append(
                f'<text x="{x:.1f}" y="{baseline:.1f}" font-family="Maven Pro" font-size="{size}" '
                f'font-weight="{svg_weight}" fill="{colour}" text-anchor="{anchor}"{style}>{esc(row["text"])}</text>')
            widths.append(text_width(row["text"], size, weight))
            if top is None:
                top = baseline - size * 0.76
        bottom = baseline + rows[-1]["size"] * 0.22
        width = max(widths)
        left = {"start": x, "middle": x - width / 2, "end": x - width}[anchor]
        box = (left, top, left + width, bottom)
        self.layers["text"].extend(out)
        if check:
            self.label_boxes.append((box, description))
        return box

    def station_label(self, sid, s):
        """Name of the step (bold) and up to a few detail rows (smaller, grey),
        placed on the side of the station given by `pos`. Optional steps get
        brackets, as in the 2025 maps. A name given as a list is set in
        several rows."""
        names = s["label"] if isinstance(s["label"], list) else [s["label"]]
        if s.get("kind") == "optional" and not s.get("no_brackets"):
            names = [f"[{names[0]}"] + names[1:-1] + [f"{names[-1]}]"] if len(names) > 1 else [f"[{names[0]}]"]
        rows = [{"text": name, "size": self.label_size, "weight": "SemiBold"} for name in names]
        for line in s.get("detail", []) or []:
            rows.append({"text": line, "size": self.detail_size, "colour": self.theme["muted"]})
        pos = s.get("pos", "n")
        half = self.station_half_extent(s)
        gap = 18
        block_height = self.label_size * 0.76 + sum(r["size"] * 1.18 for r in rows[1:]) + rows[-1]["size"] * 0.22
        x, y = s["x"], s["y"]
        if pos == "n":
            lx, ly, anchor = x, y - half[1] - gap - block_height + self.label_size * 0.76, "middle"
        elif pos == "s":
            lx, ly, anchor = x, y + half[1] + gap + self.label_size * 0.76, "middle"
        elif pos == "e":
            lx, ly, anchor = x + half[0] + gap, y - block_height / 2 + self.label_size * 0.76, "start"
        elif pos == "w":
            lx, ly, anchor = x - half[0] - gap, y - block_height / 2 + self.label_size * 0.76, "end"
        elif pos in ("ne", "nw"):
            lx = x + (half[0] + 4) * (1 if pos == "ne" else -1)
            ly = y - half[1] - gap - block_height + self.label_size * 0.76
            anchor = "start" if pos == "ne" else "end"
        elif pos in ("se", "sw"):
            lx = x + (half[0] + 4) * (1 if pos == "se" else -1)
            ly = y + half[1] + gap + self.label_size * 0.76
            anchor = "start" if pos == "se" else "end"
        else:
            raise ValueError(f"station {sid}: unknown pos {pos}")
        lx += s.get("label_dx", 0)
        ly += s.get("label_dy", 0)
        self.text_block(lx, ly, rows, anchor, f"label of station {sid}")

    # --- stations -----------------------------------------------------------------------
    def station_half_extent(self, s):
        """Half width and half height of a station glyph, outline included."""
        span = s.get("span")
        outer = STATION_R + LINE_WIDTH / 2
        if not span:
            return (outer, outer)
        length_half = (span[1] - span[0]) / 2 + outer
        return (outer, length_half) if s.get("orient", "v") == "v" else (length_half, outer)

    def draw_station(self, sid, s):
        """A station from the nf-core set: round for a step, square for an
        optional step; stretched into a pill across the lines it serves when
        `span` gives the sideways extent of those lines. A step is filled with
        the background colour inside its outline; an optional step is solid,
        filled with the colour of the outline (black in the light theme, white
        in the dark one), so that the two differ in shape and in fill."""
        x, y = s["x"], s["y"]
        optional = s.get("kind") == "optional"
        fill = self.theme["ink"] if optional else self.theme["paper"]
        stroke = f'fill="{fill}" stroke="{self.theme["ink"]}" stroke-width="{LINE_WIDTH:.3f}"'
        span = s.get("span")
        if span:
            # pill: the long side covers the lines from span[0] to span[1] (px, sideways from the centre)
            lo, hi = span
            inner = SQUARE_SIDE
            if s.get("orient", "v") == "v":
                rx, ry, w, h = x - inner / 2, y + lo - inner / 2, inner, hi - lo + inner
            else:
                rx, ry, w, h = x + lo - inner / 2, y - inner / 2, hi - lo + inner, inner
            corner = SQUARE_RX if optional else inner / 2
            self.layers["stations"].append(
                f'<rect x="{rx:.2f}" y="{ry:.2f}" width="{w:.2f}" height="{h:.2f}" rx="{corner:.2f}" {stroke}/>')
        elif optional:
            half = SQUARE_SIDE / 2
            self.layers["stations"].append(
                f'<rect x="{x - half:.2f}" y="{y - half:.2f}" width="{SQUARE_SIDE:.2f}" height="{SQUARE_SIDE:.2f}" '
                f'rx="{SQUARE_RX:.2f}" {stroke}/>')
        else:
            self.layers["stations"].append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{STATION_R:.2f}" {stroke}/>')
        # the box for the layout check: the drawn rectangle (a pill need not be centred on x, y) plus the outline
        outer = LINE_WIDTH / 2
        if span:
            box = (rx - outer, ry - outer, rx + w + outer, ry + h + outer)
        else:
            hx, hy = self.station_half_extent(s)
            box = (x - hx, y - hy, x + hx, y + hy)
        self.glyph_boxes.append((box, f"station {sid}"))
        if s.get("label"):
            self.station_label(sid, s)

    # --- lines and their end markers ---------------------------------------------------------
    def draw_line(self, line):
        """One coloured line through its points, shifted sideways by `offset`
        when it shares a track, with the nf-core start marker and stop bar at
        its ends if asked for."""
        pts = offset_polyline([self.point(p) for p in line["path"]], line.get("offset", 0))
        # a functional part's colour, or a theme colour (the neutral grey "qc" of the MultiQC line)
        colour = self.line_colours.get(line["colour"]) or self.theme[line["colour"]]
        d = rounded_path(pts, line.get("radius", self.corner_radius))
        # `dash: true` draws a dashed connector (in the one-map layout: the sample list handed between halves)
        dash = ' stroke-dasharray="22 14"' if line.get("dash") else ""
        self.layers["lines"].append(
            f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{LINE_WIDTH:.3f}" stroke-linecap="butt" '
            f'stroke-linejoin="round"{dash}/>')
        name = f"line {line['colour']} ({line.get('note', line['path'][0])})"
        for p, q in zip(pts, pts[1:]):
            self.segments.append((p, q, name))
        # For the layout check: an end without a marker has to lie inside a
        # station glyph, or a gap shows where the line meets another one; and
        # the line has to run straight past the tip of a start triangle.
        if line.get("start"):
            self.start_marker(pts[0], pts[1])
            first = math.hypot(pts[1][0] - pts[0][0], pts[1][1] - pts[0][1])
            if len(pts) > 2:
                second = math.hypot(pts[2][0] - pts[1][0], pts[2][1] - pts[1][1])
                first -= min(line.get("radius", self.corner_radius), first / 2, second / 2)
            self.start_runs.append((first, name))
        else:
            self.line_ends.append((pts[0], f"start of {name}"))
        if line.get("stop"):
            self.stop_bar(pts[-1], pts[-2])
        else:
            self.line_ends.append((pts[-1], f"end of {name}"))

    def start_marker(self, p, toward):
        """The start glyph of the sheet, its back edge on p, pointing toward the next point."""
        angle = math.degrees(math.atan2(toward[1] - p[1], toward[0] - p[0]))
        ox, oy = START_ORIGIN
        self.layers["markers"].append(
            f'<path d="{START_PATH}" fill="{self.theme["ink"]}" transform="translate({p[0]:.2f} {p[1]:.2f}) '
            f'rotate({angle:.1f}) scale({PX_PER_MM:.5f}) translate({-ox} {-oy})"/>')
        self.glyph_boxes.append(((p[0] - 16, p[1] - 16, p[0] + 16, p[1] + 16), "start marker"))

    def stop_bar(self, p, came_from):
        """The stop bar of the sheet: a 30 px bar across the line's last point."""
        dx, dy = p[0] - came_from[0], p[1] - came_from[1]
        length = math.hypot(dx, dy)
        nx, ny = -dy / length * STOP_LENGTH / 2, dx / length * STOP_LENGTH / 2
        self.layers["markers"].append(
            f'<path d="M {p[0] + nx:.2f} {p[1] + ny:.2f} L {p[0] - nx:.2f} {p[1] - ny:.2f}" '
            f'stroke="{self.theme["ink"]}" stroke-width="{LINE_WIDTH:.3f}" fill="none"/>')

    # --- file icons ---------------------------------------------------------------------------------
    def draw_file(self, f):
        """A file icon of the sheet: single, double or multiple (copies stacked
        behind, shifted up and right), the format written in its band, and an
        optional caption beside it."""
        copies = {"single": 1, "double": 2, "multiple": 3}[f.get("kind", "single")]
        icon, k = self.icon, PX_PER_MM * self.file_scale
        shift = STACK_SHIFT * self.file_scale
        cx, cy = icon["centre"]
        x, y = f["x"], f["y"]
        # `stack_align: right` (for an input whose line leaves to the right): the stacked copies are moved left
        # by the depth of the stack, so that the right edge of the back copy lines up with a single icon at the
        # same x, and the input triangle keeps the same gap as at a single input
        if f.get("stack_align") == "right":
            x -= (copies - 1) * shift
        label = f["label"]
        # the label is shrunk if it would not fit in the band (16 mm of the sheet's 18.4 mm, at file_scale)
        size = self.sizes["band"]
        band_inner = 16.0 * k
        if text_width(label, size, "Bold") > band_inner:
            size = size * band_inner / text_width(label, size, "Bold")
        self.band_sizes.append((label, size))
        for i in reversed(range(copies)):
            sx, sy = x + i * shift, y - i * shift
            g = [f'<g transform="translate({sx:.2f} {sy:.2f}) scale({k:.5f}) translate({-cx} {-cy})">',
                 f'<path d="{icon["body"]}" fill="{self.theme["paper"]}"/>',
                 f'<path d="{icon["outline"]}" fill="{self.theme["ink"]}"/>',
                 f'<path d="{icon["band"]}" fill="{self.theme["ink"]}"/>', "</g>"]
            self.layers["files"].extend(g)
        # the format label, in the band of the front copy
        ty = y + (icon["band_mid_y"] - cy) * k + size * 0.36
        tx = x + (icon["label_x"] - cx) * k
        self.layers["files"].append(
            f'<text x="{tx:.2f}" y="{ty:.2f}" font-family="Maven Pro" font-size="{size:.2f}" font-weight="700" '
            f'fill="{self.theme["paper"]}" text-anchor="middle">{esc(label)}</text>')
        hw, hh = (v * self.file_scale for v in icon["half_size"])
        extra = (copies - 1) * shift
        box = (x - hw, y - hh - extra, x + hw + extra, y + hh)
        self.glyph_boxes.append((box, f"file {f.get('id', label)}"))
        if f.get("caption"):
            self.caption(f, box)

    def caption(self, f, box):
        """Caption of a file icon: what the file is (first row) and details
        (grey rows), on the side given by `caption_pos`."""
        rows = []
        for i, line in enumerate(f["caption"]):
            rows.append({"text": line, "size": self.sizes["caption"] if i else self.sizes["caption_title"],
                         "weight": "Medium" if i == 0 else "Regular",
                         "colour": self.theme["ink"] if i == 0 else self.theme["muted"]})
        pos = f.get("caption_pos", "s")
        # with `caption_align: end`, a caption above or below the icon is aligned with the icon's right edge
        # (used at the right edge of a map, where a centred caption would run off the canvas)
        gap = 12
        height = rows[0]["size"] * 0.76 + sum(r["size"] * 1.18 for r in rows[1:]) + rows[-1]["size"] * 0.22
        if pos == "s":
            x, y, anchor = (box[0] + box[2]) / 2, box[3] + gap + rows[0]["size"] * 0.76, "middle"
            if f.get("caption_align") == "end":
                x, anchor = box[2], "end"
        elif pos == "n":
            x, y, anchor = (box[0] + box[2]) / 2, box[1] - gap - height + rows[0]["size"] * 0.76, "middle"
            if f.get("caption_align") == "end":
                x, anchor = box[2], "end"
        elif pos == "e":
            x, y, anchor = box[2] + gap, (box[1] + box[3]) / 2 - height / 2 + rows[0]["size"] * 0.76, "start"
        else:
            x, y, anchor = box[0] - gap, (box[1] + box[3]) / 2 - height / 2 + rows[0]["size"] * 0.76, "end"
        self.text_block(x + f.get("caption_dx", 0), y + f.get("caption_dy", 0), rows, anchor,
                        f"caption of file {f.get('id', f['label'])}")

    # --- notes, title, legend -----------------------------------------------------------------------------
    def draw_note(self, note):
        """Free text, grey. With `dark: true` the first row is in ink, like the
        first row of a file caption; `weight` sets the weight of the first row.
        With `caption_style: true` the note is set exactly like a file caption
        (first row Medium at the caption_title size in ink, further rows grey at
        the caption size), for an input drawn without a file icon."""
        rows = []
        for i, line in enumerate(note["text"]):
            first = i == 0
            if note.get("caption_style"):
                rows.append({"text": line, "size": self.sizes["caption_title"] if first else self.sizes["caption"],
                             "weight": "Medium" if first else "Regular",
                             "colour": self.theme["ink"] if first else self.theme["muted"]})
                continue
            rows.append({"text": line, "size": note.get("size", self.sizes["note"]),
                         "weight": note.get("weight", "Regular") if first else "Regular",
                         "colour": self.theme["ink"] if (note.get("dark") and first) else self.theme["muted"]})
        self.text_block(note["x"], note["y"], rows, note.get("anchor", "start"), f"note {note['text'][0]}")

    def draw_title(self):
        t = self.layout["title"]
        rows = [{"text": t["text"], "size": self.sizes["title"], "weight": "Bold"}]
        if t.get("subtitle"):
            rows.append({"text": t["subtitle"], "size": self.sizes["subtitle"], "colour": self.theme["muted"]})
        self.text_block(t.get("x", 40), t.get("y", 64), rows, "start", "title")

    def draw_legend(self):
        """Legend: the colour of each functional part shown on this map, then
        the meaning of the glyphs. Row heights follow the legend text size."""
        lg = self.layout["legend"]
        x, y = lg["x"], lg["y"]
        size = self.sizes["legend"]
        row_h = size * 1.55
        self.text_block(x, y, [{"text": "Legend", "size": self.sizes["legend_title"], "weight": "Bold"}], "start",
                        "legend title")
        y += self.sizes["legend_title"] * 0.5 + row_h
        for key in lg["lines"]:
            colour = self.line_colours[key]
            mid = y - size * 0.3
            self.layers["lines"].append(
                f'<path d="M {x} {mid:.1f} L {x + 70} {mid:.1f}" stroke="{colour}" stroke-width="{LINE_WIDTH:.3f}"/>')
            self.text_block(x + 88, y, [{"text": self.line_names[key], "size": size}], "start", f"legend {key}")
            y += row_h
        # Glyph meanings, below the colours or where glyph_x/glyph_y put them.
        # Each entry gets a slot: the glyph is centred in it and its text beside it.
        gx, top = lg.get("glyph_x", x), lg.get("glyph_y", y) - row_h * 0.75
        # A glyph legend placed apart from the colours (glyph_title set) gets
        # its own title, in the style of "Legend" and as far above the first
        # glyph row as "Legend" is above the first colour row.
        if lg.get("glyph_title"):
            title_y = lg.get("glyph_y", y) - self.sizes["legend_title"] * 0.5 - row_h
            self.text_block(gx, title_y, [{"text": lg["glyph_title"], "size": self.sizes["legend_title"],
                                           "weight": "Bold"}], "start", "glyph legend title")
        ink, paper = self.theme["ink"], self.theme["paper"]
        stroke_on = f'stroke="{ink}" stroke-width="{LINE_WIDTH:.3f}"'
        file_h = 2 * self.icon["half_size"][1] * self.file_scale + 3 * STACK_SHIFT * self.file_scale
        entries = [("circle", "Step", row_h * 1.1),
                   ("square", "[Optional step]", row_h * 1.1),
                   ("start", "Input", row_h * 1.1),
                   ("file", "Output file|(stacked: one per sample)", max(file_h, row_h * 2) + 10)]
        for kind, text, height in entries:
            cx, cy = gx + 35, top + height / 2
            if kind == "circle":
                self.layers["stations"].append(f'<circle cx="{cx}" cy="{cy}" r="{STATION_R:.2f}" fill="{paper}" {stroke_on}/>')
            elif kind == "square":
                # solid, as on the map
                h = SQUARE_SIDE / 2
                self.layers["stations"].append(
                    f'<rect x="{cx - h:.2f}" y="{cy - h:.2f}" width="{SQUARE_SIDE:.2f}" height="{SQUARE_SIDE:.2f}" '
                    f'rx="{SQUARE_RX:.2f}" fill="{ink}" {stroke_on}/>')
            elif kind == "start":
                # the start marker on a short grey line
                ox, oy = START_ORIGIN
                self.layers["lines"].append(
                    f'<path d="M {cx - 30} {cy} L {cx + 34} {cy}" stroke="{self.theme["qc"]}" '
                    f'stroke-width="{LINE_WIDTH:.3f}"/>')
                self.layers["markers"].append(
                    f'<path d="{START_PATH}" fill="{ink}" transform="translate({cx - 30} {cy}) '
                    f'scale({PX_PER_MM:.5f}) translate({-ox} {-oy})"/>')
            elif kind == "file":
                # a short grey line with the stop bar, then a stacked file icon
                self.layers["lines"].append(
                    f'<path d="M {cx - 35} {cy} L {cx - 10} {cy}" stroke="{self.theme["qc"]}" '
                    f'stroke-width="{LINE_WIDTH:.3f}"/>')
                self.layers["markers"].append(
                    f'<path d="M {cx - 10} {cy - STOP_LENGTH / 2:.2f} L {cx - 10} {cy + STOP_LENGTH / 2:.2f}" '
                    f'stroke="{ink}" stroke-width="{LINE_WIDTH:.3f}"/>')
                hw = self.icon["half_size"][0] * self.file_scale
                self.draw_file({"x": cx + hw + 4, "y": cy + 6 * self.file_scale, "label": "bam", "kind": "multiple",
                                "id": "legend"})
            text_x = gx + (cx - gx + 2 * self.icon["half_size"][0] * self.file_scale + 50 if kind == "file" else 92)
            # "|" splits an entry's text into rows, centred on the glyph
            rows = [{"text": part, "size": size} for part in text.split("|")]
            baseline = cy + size * 0.36 - (len(rows) - 1) * size * 1.18 / 2
            self.text_block(text_x, baseline, rows, "start", f"legend {kind}")
            top += height

    # --- assembling the drawing -------------------------------------------------------------------------
    def build(self):
        c = self.layout["canvas"]
        self.layers["background"].append(
            f'<rect x="0" y="0" width="{c["width"]}" height="{c["height"]}" fill="{self.theme["background"]}"/>')
        for line in self.layout.get("lines", []):
            self.draw_line(line)
        for sid, s in self.stations.items():
            self.draw_station(sid, s)
        for f in self.layout.get("files", []):
            self.draw_file(f)
        for note in self.layout.get("notes", []):
            self.draw_note(note)
        if "title" in self.layout:
            self.draw_title()
        if "legend" in self.layout:
            self.draw_legend()
        credit = self.layout.get("credit")
        if credit:
            self.text_block(c["width"] - 24, c["height"] - 20,
                            [{"text": credit, "size": self.sizes["credit"], "colour": self.theme["muted"]}], "end",
                            "credit")
        body = []
        for name in ("background", "lines", "markers", "stations", "files", "text"):
            body.append(f'<g id="{name}">')
            body.extend(self.layers[name])
            body.append("</g>")
        title = esc(self.layout.get("title", {}).get("text", "pipeline schematic"))
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{c["width"]}" height="{c["height"]}" '
                f'viewBox="0 0 {c["width"]} {c["height"]}">\n<title>{title}</title>\n' + "\n".join(body) + "\n</svg>\n")

    # --- the layout check ------------------------------------------------------------------------------------
    def problems(self):
        """Everything the layout check reports: see the comment above each block."""
        found = []
        c = self.layout["canvas"]
        labels = self.label_boxes
        for i, (a, da) in enumerate(labels):
            if a[0] < 4 or a[1] < 4 or a[2] > c["width"] - 4 or a[3] > c["height"] - 4:
                found.append(f"off canvas: {da} {tuple(round(v) for v in a)}")
            for b, db in labels[i + 1:]:
                if boxes_overlap(a, b, pad=2):
                    found.append(f"overlap: {da} / {db}")
            for b, db in self.glyph_boxes:
                if boxes_overlap(a, b, pad=2):
                    found.append(f"overlap: {da} / {db}")
            for p, q, dl in self.segments:
                if segment_hits_box(p, q, a, pad=LINE_WIDTH / 2):
                    found.append(f"line through text: {da} / {dl}")
        for b, db in self.glyph_boxes:
            if b[0] < 0 or b[1] < 0 or b[2] > c["width"] or b[3] > c["height"]:
                found.append(f"off canvas: {db}")
        # file icons must not overlap each other or a station (lines may run under a station)
        glyphs = [(b, db) for b, db in self.glyph_boxes if db.startswith(("file ", "station "))]
        for i, (a, da) in enumerate(glyphs):
            for b, db in glyphs[i + 1:]:
                if (da.startswith("file ") or db.startswith("file ")) and boxes_overlap(a, b, pad=4):
                    found.append(f"overlap: {da} / {db}")
        # a line end without a marker must sit inside a station glyph (otherwise a gap shows at the join)
        station_boxes = [b for b, db in self.glyph_boxes if db.startswith("station ")]
        for (px, py), dl in self.line_ends:
            if not any(b[0] <= px <= b[2] and b[1] <= py <= b[3] for b in station_boxes):
                found.append(f"line end outside a station (gap at the join): {dl} at ({px:.0f}, {py:.0f})")
        # a segment a few degrees off horizontal, vertical or 45 degrees is a slip (for example a path through a
        # station id where it should keep to its side-by-side track), and shows as a slanted line
        for p, q, dl in self.segments:
            angle = math.degrees(math.atan2(q[1] - p[1], q[0] - p[0])) % 45
            off = min(angle, 45 - angle)
            if 0.05 < off < 10 and math.hypot(q[0] - p[0], q[1] - p[1]) > 15:
                found.append(f"slanted segment ({off:.1f} degrees off): {dl} from {tuple(round(v) for v in p)}")
        # the line must leave a start triangle at its tip: straight for at least the triangle's length
        triangle = (67.46875 - START_ORIGIN[0]) * PX_PER_MM
        for run, dl in self.start_runs:
            if run < triangle + 2:
                found.append(f"line bends before the tip of its start triangle: {dl} ({run:.0f} px straight)")
        return sorted(set(found))


# --- One map from several layouts -------------------------------------------------------------
def merge_parts(layout, base_dir):
    """A layout with `parts` is assembled from other layout files, each moved
    by (dx, dy): stations, lines, files and notes are copied,
    and ids get the part's prefix so that the parts cannot clash. Title,
    legend and credit come from the combined layout itself; its own lines,
    files and notes are added on top, in absolute coordinates, and may refer
    to the moved ids (prefix_id)."""
    if "parts" not in layout:
        return layout
    merged = {k: v for k, v in layout.items() if k != "parts"}
    for key in ("stations",):
        merged[key] = dict(layout.get(key, {}) or {})
    for key in ("lines", "files", "notes"):
        merged[key] = []
    own = {key: list(layout.get(key, []) or []) for key in ("lines", "files", "notes")}
    for part in layout["parts"]:
        sub = yaml.safe_load((base_dir / part["layout"]).read_text())
        dx, dy, prefix = part.get("dx", 0), part.get("dy", 0), part["prefix"]

        def move_point(ref):
            if isinstance(ref, str):
                return f"{prefix}_{ref}"
            return [ref[0] + dx, ref[1] + dy]

        for sid, s in (sub.get("stations") or {}).items():
            merged["stations"][f"{prefix}_{sid}"] = {**s, "x": s["x"] + dx, "y": s["y"] + dy}
        for line in sub.get("lines", []):
            merged["lines"].append({**line, "path": [move_point(p) for p in line["path"]]})
        for f in sub.get("files", []):
            merged["files"].append({**f, "id": f"{prefix}_{f.get('id', f['label'])}", "x": f["x"] + dx, "y": f["y"] + dy})
        for note in sub.get("notes", []):
            merged["notes"].append({**note, "x": note["x"] + dx, "y": note["y"] + dy})
    for key, items in own.items():
        merged[key].extend(items)
    return merged


# --- Command line ----------------------------------------------------------------------------------------
def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("layouts", nargs="+", type=Path)
    parser.add_argument("--outdir", type=Path, default=HERE.parent)
    parser.add_argument("--font", type=Path, default=None, help="Maven Pro TTF (variable font) for text measurement")
    args = parser.parse_args()
    global FONT_FILE
    if args.font:
        FONT_FILE = args.font
    if not FONT_FILE.exists():
        sys.exit(f"Maven Pro font not found at {FONT_FILE}; give it with --font")

    colours = yaml.safe_load((HERE / "colours.yaml").read_text())
    icon = read_file_icon(HERE / "nf-core-metromap-components_v1.1.0.svg")
    print(f"Drawing {len(args.layouts)} layout(s), light and dark; output in {args.outdir}")
    total_problems = 0
    for layout_path in args.layouts:
        layout = merge_parts(yaml.safe_load(layout_path.read_text()), layout_path.parent)
        for theme in ("light", "dark"):
            schematic = Schematic(layout, colours, theme, icon)
            svg = schematic.build()
            out = args.outdir / f"{layout_path.stem}_{theme}.src.svg"
            out.write_text(svg)
            print(f"  wrote {out}")
            if theme == "light":
                print(f"  text sizes of {layout_path.name} (px in the drawing; pt shown at {DISPLAY_WIDTH} px; "
                      f"pt more than the 2026-12-06 version):")
                for name, size, shown_pt, more_pt in schematic.size_report():
                    print(f"    {name:<14} {size:6.1f} px  {shown_pt:5.2f} pt  +{more_pt:.2f} pt")
                for label, size in sorted(set(schematic.band_sizes)):
                    if size < schematic.sizes["band"] - 0.05:
                        print(f"    band '{label}' shrunk to fit: {size:.1f} px")
                problems = schematic.problems()
                total_problems += len(problems)
                print(f"  layout check of {layout_path.name}: {len(problems)} problem(s)")
                for p in problems:
                    print(f"    - {p}")
    print(f"Done; {total_problems} layout problem(s) in total.")


if __name__ == "__main__":
    main()
