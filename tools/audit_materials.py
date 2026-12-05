#!/usr/bin/env python3
"""Audit the reviewed catalogue against CSV exports of the pinned Forever build.

This annotates existing choices, never adds inferred categories. See docs/IMPLEMENTATION.md.
"""
import argparse
import csv
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOGUE = ROOT / "docs" / "materials.csv"
CATEGORY_EVIDENCE = {
    "bars": "Smelted or recipe-grade metal", "cloth": "Raw textile or textile intermediate",
    "cooking": "Cooking recipe input; not a Cooking output",
    "enchanting": "Dust, essence, shard, crystal or specific enchanting reagent",
    "gems": "Natural non-socketable gem, pearl or crystal", "herbs": "Herb, not cultivation seed",
    "leather": "Leather, hide, scale or carapace material", "ore": "Raw mined ore or mineral",
}


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def index(rows):
    return {int(row["ID"]): row for row in rows}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("exports", type=Path, help="Forever 1.60.1.71139 CSV directory")
    p.add_argument("--refresh-evidence", action="store_true",
                   help="rewrite the recipe evidence column only; never changes eligibility")
    args = p.parse_args()

    def read(name):
        return read_csv(args.exports / (name + ".csv"))

    items = index(read("Item"))
    sparse = index(read("ItemSparse"))
    names = index(read("SpellName"))
    lines = read("SkillLine")
    abilities = read("SkillLineAbility")

    def profession_spells(root_skill):
        skill_lines = {root_skill}
        while True:
            more = {int(r["ID"]) for r in lines if int(r["ParentSkillLineID"] or 0) in skill_lines}
            if more <= skill_lines:
                break
            skill_lines.update(more)
        return {int(r["Spell"]) for r in abilities if int(r["SkillLine"]) in skill_lines}

    cooking_spells = profession_spells(185)
    enchanting_spells = profession_spells(333)

    users, outputs = defaultdict(set), defaultdict(set)
    for record in read("SpellReagents"):
        spell = int(record["SpellID"])
        for n in range(8):
            reagent = int(record[f"Reagent_{n}"] or 0)
            if reagent > 0 and int(record[f"ReagentCount_{n}"] or 0) > 0:
                users[reagent].add(spell)
    for record in read("SpellEffect"):
        item = int(record["EffectItemType"] or 0)
        if item > 0 and record["Effect"] in {"24", "157"}:
            outputs[item].add(int(record["SpellID"]))

    def recipes(spell_ids):
        return " / ".join(f"{names.get(s, {}).get('Name_lang') or 'Unnamed spell'} [{s}]"
                          for s in sorted(spell_ids)[:2])

    rows = read_csv(CATALOGUE)
    problems = []
    cooking_picks = {int(r["item_id"]) for r in rows if r["category"] == "cooking"}
    cooking_inputs = {item for item, spells in users.items() if spells & cooking_spells}
    holdouts = read_csv(ROOT / "docs" / "Cooking-holdouts.csv")
    excluded = {int(r["item_id"]) for r in holdouts if r["reason"].strip()}
    if len(excluded) != len(holdouts) or cooking_picks & excluded:
        problems.append("Cooking holdouts have duplicate, unexplained or included rows")
    if cooking_inputs - cooking_picks != excluded:
        problems.append("Review unaccounted or stale Cooking holdouts: "
                        + repr(sorted((cooking_inputs - cooking_picks) ^ excluded)))
    for row in rows:
        category, n = row["category"], int(row["item_id"])
        item, detail = items.get(n, {}), sparse.get(n, {})
        observed = (item.get("ClassID"), item.get("SubclassID"),
                    detail.get("Display_lang"), detail.get("Bonding"))
        expected = (row["class_id"], row["subclass_id"], row["name_en"], "0")
        if observed != expected:
            problems.append(f"{category}/{n}: expected {expected}, observed {observed}")
            continue
        used = users[n]
        if category == "cooking":
            used = used & cooking_spells
            if row["class_id"] not in {"0", "7", "15"}:
                problems.append(f"cooking/{n}: unsupported ingredient class")
            if not used or outputs[n] & cooking_spells:
                problems.append(f"cooking/{n}: not a positive Cooking input or also a Cooking output")
        if category == "enchanting":
            # Miscellaneous essences must actually have an enchanting use,
            # rather than merely carrying the word Essence in their title.
            enchanting_use = used & enchanting_spells
            if row["subclass_id"] != "12" and not enchanting_use:
                problems.append(f"enchanting/{n}: no enchanting recipe evidence outside subclass 12")
            used = enchanting_use or used
        if category == "gems" and (
            (row["class_id"], row["subclass_id"]) != ("7", "11")
            or detail.get("Gem_properties") != "0" or detail.get("Socket_match_enchantment_ID") != "0"
        ):
            problems.append(f"gems/{n}: socket metadata is present")
        if not used and not outputs[n]:
            problems.append(f"{category}/{n}: no recipe evidence")
        evidence = CATEGORY_EVIDENCE[category]
        if used:
            evidence += "; input: " + recipes(used)
        if outputs[n] and (not used or category == "bars"):
            evidence += "; output: " + recipes(outputs[n])
        if args.refresh_evidence:
            row["evidence"] = evidence
        elif row["evidence"] != evidence:
            problems.append(f"{category}/{n}: review changed recipe evidence: {evidence}")

    if problems:
        p.exit(1, "\n".join(problems) + "\n")
    if args.refresh_evidence:
        with CATALOGUE.open("w", encoding="utf-8", newline="") as handle:
            writer = csv.DictWriter(handle, rows[0].keys(), lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)
    print(f"Audited {len(rows)} rows for {len({r['item_id'] for r in rows})} IDs; "
          "exact metadata, binding and recipe evidence match.")
    print(f"All {len(cooking_inputs)} Cooking inputs accounted for: "
          f"{len(cooking_picks)} included, {len(excluded)} individually held out.")


if __name__ == "__main__":
    main()
