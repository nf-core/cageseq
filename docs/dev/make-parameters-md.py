#!/usr/bin/env python3
"""Write docs/parameters.md, the parameter reference of the pipeline, from nextflow_schema.json.

The page lists every parameter of the schema in the groups and order that `nextflow run ... --help` (with
`--show_hidden`) shows them, with its type, default, description and help text as the schema gives them, and
marks the hidden ones. Regenerate it whenever nextflow_schema.json changes, from the pipeline directory:

    python3 docs/dev/make-parameters-md.py > docs/parameters.md && prettier --write docs/parameters.md

`nf-core pipelines schema docs` writes a similar page as tables, but it prints the JSON defaults true and false as
True and False and has no place for the regeneration note; and prettier pads every table column to its widest cell,
which the long help texts make unreadable in the file. So this script writes one section per parameter instead.
"""
import json
import sys
from pathlib import Path

SCHEMA = Path(__file__).resolve().parents[2] / "nextflow_schema.json"
REGENERATE = "python3 docs/dev/make-parameters-md.py > docs/parameters.md && prettier --write docs/parameters.md"


def default_of(value):
    """The default as the schema gives it, in JSON notation (true, false, numbers, strings)."""
    return f"`{value if isinstance(value, str) else json.dumps(value)}`"


def type_of(prop):
    kinds = prop.get("type", "")
    return ", ".join(f"`{k}`" for k in (kinds if isinstance(kinds, list) else [kinds]) if k)


def parameter_block(name, prop, required):
    """One section per parameter: description, a line with type, default, required and hidden, the help text."""
    block = [f"### `--{name}`", "", prop.get("description", "").strip(), ""]
    facts = [f"Type: {type_of(prop)}."]
    facts.append(f"Default: {default_of(prop['default'])}." if "default" in prop else "No default.")
    if "enum" in prop:
        facts.append("Accepted values: " + ", ".join(f"`{v}`" for v in prop["enum"]) + ".")
    if required:
        facts.append("Required.")
    if prop.get("hidden"):
        facts.append("Hidden: shown by `--help` only with `--show_hidden`.")
    block += [" ".join(facts), ""]
    if prop.get("help_text"):
        block += ["<details><summary>Help</summary>", "", prop["help_text"].strip(), "", "</details>", ""]
    return block


schema = json.loads(SCHEMA.read_text())
out = [
    "<!--",
    "  Generated from nextflow_schema.json by docs/dev/make-parameters-md.py. Do not edit by hand.",
    "  Regenerate it whenever nextflow_schema.json changes, from the pipeline directory:",
    f"    {REGENERATE}",
    "-->",
    "",
    "# nf-core/cageseq: Parameters",
    "",
    "Every parameter of the pipeline, in the groups and order of `nextflow run nf-core/cageseq -r cageseq2 --help --show_hidden`,"
    " with its type, default, description and help text as `nextflow_schema.json` gives them. `--help` without"
    " `--show_hidden` leaves out the parameters marked as hidden here; `--help <parameter>` prints the help text of one"
    " parameter. A parameter with no default here is unset unless you set it (a boolean is then false). How to set parameters, and how they act"
    " together, is described in the [usage documentation](usage.md).",
    "",
]
for ref in schema["allOf"]:
    group = schema["$defs"][ref["$ref"].split("/")[-1]]
    required = set(group.get("required", []))
    out += [f"## {group['title']}", ""]
    if group.get("description"):
        out += [group["description"].strip(), ""]
    if group.get("help_text"):
        out += [group["help_text"].strip(), ""]
    for name, prop in group["properties"].items():
        out += parameter_block(name, prop, name in required)
sys.stdout.write("\n".join(out))
