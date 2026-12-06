#!/usr/bin/env bash
# Render the CAGEseq2 pipeline schematics from their sources.
#
# Usage (from any directory):
#   bash docs/images/schematics-source/render_schematics.sh [layout.yaml ...]
# With no argument it renders the two schematics the README shows:
# cageseq_mapping-half.yaml and cageseq_cager-half.yaml.
#
# Needs: python3 with pyyaml and pillow, and Inkscape 1.x on the PATH.
# Writes into docs/images/, for each layout NAME and each theme (light, dark):
#   NAME_THEME.svg   the schematic with the text turned into outlines, so that
#                    it looks the same without the Maven Pro font (README, GitHub)
# With PNG_DIR set (PNG_DIR=/some/dir bash render_schematics.sh), it also writes
#   PNG_DIR/NAME_THEME.png   the same at twice its size, for documents that take
#                            PNG; they are not kept in the repository.
# The intermediate NAME_THEME.src.svg (text kept as text) is deleted.

set -euo pipefail

# --- Where things are --------------------------------------------------------
# The sources sit in docs/images/schematics-source; the images go one level up.
src_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out_dir="$(dirname "${src_dir}")"
if [ "$#" -gt 0 ]; then
    layouts=("$@")
else
    layouts=("${src_dir}/cageseq_mapping-half.yaml" "${src_dir}/cageseq_cager-half.yaml")
fi

# --- Make Maven Pro visible to Inkscape ----------------------------------------
# A private fontconfig file adds fonts/ to the system fonts for this run only,
# so nothing has to be installed.
font_conf="$(mktemp --suffix=.conf)"
font_cache="$(mktemp -d)"
trap 'rm -rf "${font_conf}" "${font_cache}"' EXIT
cat > "${font_conf}" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <dir>${src_dir}/fonts</dir>
  <cachedir>${font_cache}</cachedir>
</fontconfig>
EOF
export FONTCONFIG_FILE="${font_conf}"

# --- Draw: layout -> SVG with text ------------------------------------------------
echo "[1/2] Drawing ${#layouts[@]} layout(s) (a few seconds)"
python3 "${src_dir}/build_schematics.py" "${layouts[@]}" --outdir "${out_dir}"

# --- Render: text to outlines, and PNG ------------------------------------------------
# Inkscape writes a plain SVG with the text converted to paths, and, with
# PNG_DIR set, a PNG at twice the size of the drawing.
echo "[2/2] Rendering with $(inkscape --version 2>/dev/null | head -1)${PNG_DIR:+; PNG into ${PNG_DIR}}"
for layout in "${layouts[@]}"; do
    name="$(basename "${layout}" .yaml)"
    for theme in light dark; do
        src="${out_dir}/${name}_${theme}.src.svg"
        echo "  ${name}_${theme}"
        inkscape "${src}" --export-text-to-path --export-plain-svg \
            --export-filename="${out_dir}/${name}_${theme}.svg" 2>/dev/null
        if [ -n "${PNG_DIR:-}" ]; then
            mkdir -p "${PNG_DIR}"
            width="$(python3 -c "import re,sys; print(2*int(re.search(r'width=\"(\d+)', open(sys.argv[1]).read()).group(1)))" "${src}")"
            inkscape "${src}" --export-type=png --export-width="${width}" \
                --export-filename="${PNG_DIR}/${name}_${theme}.png" 2>/dev/null
        fi
        rm -f "${src}"
    done
done
echo "Done. Images in ${out_dir}"
