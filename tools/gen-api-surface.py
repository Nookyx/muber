#!/usr/bin/env python3
"""Generate the checked-in WoW Forever API surface snapshot.

The snapshot is the ground truth tools/check.lua validates method
calls against, so the addon is checked against the real client API
instead of a hand-maintained list of known-bad names. The source is
the Forever API index bundled with the hated-wow-mcp package
(data/api-forever.json, from Gethe/wow-ui-source@forever); this
script only extracts name -> systems, it does not edit the index.

Regenerate when the MCP package is updated:

    python3 tools/gen-api-surface.py \
        ~/.npm/_npx/*/node_modules/hated-wow-mcp/data/api-forever.json

The checked-in snapshot is the only input tools/check.lua reads, so
the gates stay offline and self-contained.
"""

import json
import sys

def main():
    if len(sys.argv) != 2:
        sys.exit("usage: gen-api-surface.py <path to api-forever.json>")
    with open(sys.argv[1], encoding="utf-8") as fh:
        index = json.load(fh)
    if index.get("flavor") != "forever":
        sys.exit("refusing to snapshot a non-forever index: %r" % index.get("flavor"))
    methods = {}
    for fn in index["functions"]:
        methods.setdefault(fn["name"], set()).add(fn["system"])
    snapshot = {
        "flavor": "forever",
        "generatedAt": index.get("generatedAt"),
        "upstream": index.get("upstream"),
        "methods": {name: sorted(systems) for name, systems in sorted(methods.items())},
    }
    with open("tools/api-surface-forever.json", "w", encoding="utf-8") as fh:
        json.dump(snapshot, fh, indent=1, sort_keys=False)
        fh.write("\n")
    print("wrote tools/api-surface-forever.json: %d methods" % len(methods))

if __name__ == "__main__":
    main()
