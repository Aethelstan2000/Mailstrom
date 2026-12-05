#!/usr/bin/env python3
"""Build the runtime catalogue from the reviewed Forever item-ID matrix."""
import argparse
import csv
from pathlib import Path

root = Path(__file__).resolve().parent.parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--check", action="store_true")
args = parser.parse_args()

items = {}
with (root / "docs" / "materials.csv").open(encoding="utf-8", newline="") as source:
    for row in csv.DictReader(source):
        category = row["category"]
        if category not in {"cloth", "herbs", "cooking", "ore", "bars", "leather", "enchanting", "gems"}:
            raise ValueError(f"Unknown category {category}")
        item = int(row["item_id"])
        data = int(row["class_id"]), int(row["subclass_id"])
        old_class, old_subclass, categories = items.setdefault(item, (*data, set()))
        if data != (old_class, old_subclass) or category in categories:
            raise ValueError(f"Inconsistent or duplicate row for item {item}")
        categories.add(category)

lines = ["-- Generated from docs/materials.csv by tools/materials.py.",
         "local _, ns = ...", "ns.materialIDs = {"]
for item, (class_id, subclass_id, categories) in sorted(items.items()):
    entries = ", ".join(f"{category} = true" for category in sorted(categories))
    lines.append(f"    [{item}] = {{ {class_id}, {subclass_id}, {entries} }},")
lines += ["}", ""]
contents = "\n".join(lines)
output = root / "src" / "MaterialsData.lua"
if args.check:
    if not output.exists() or output.read_text(encoding="utf-8") != contents:
        parser.exit(1, "src/MaterialsData.lua is stale; run python3 tools/materials.py\n")
    print(f"Material matrix is current ({len(items)} distinct item IDs)")
else:
    output.write_bytes(contents.encode("utf-8"))
