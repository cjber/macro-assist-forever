#!/usr/bin/env python3
"""Generate the Retail recipes and class specialization slots from the build's DB2 tables.

Download ChrClassUIDisplay, ChrClasses, ChrSpecialization, SpellClassOptions, SpellName,
SkillLineAbility and TraitDefinition
from https://wago.tools/db2/<table>/csv?build=12.1.7.71586 into a directory named 12.1.7.71586.
Run python3 tools/gen_recipes.py --retail --extract DIR, then repeat without --extract to
generate Lua. --check regenerates offline from the compact, English DB2 selection.
"""

import argparse
import csv
import json
from pathlib import Path

from gen_commands import RETAIL, ROOT, lua_list, lua_string

SOURCE = ROOT / "tools/data/retail/recipes.json"
OUTPUT = ROOT / "Data/Retail/Recipes.lua"

# These are editorial choices, keyed by the English name. Spell IDs and class tokens come
# from the build. Only the class's own spell family can supply a match.
INTENTS = {
    "heal": ("Heal your mouseover", ["heal", "heal mouseover"], "mouseover,help,nodead"),
    "shield": ("Shield your mouseover", ["shield", "shield mouseover"], "mouseover,help,nodead"),
    "interrupt": ("Interrupt your mouseover", ["interrupt"], "mouseover,harm,nodead"),
    "sheep": ("Polymorph your mouseover", ["sheep", "polymorph mouseover"], "mouseover,harm,nodead"),
    "fear": ("Fear your mouseover", ["fear mouseover"], "mouseover,harm,nodead"),
    "sap": ("Sap your mouseover", ["sap mouseover"], "mouseover,harm,nodead"),
    "blind": ("Blind your mouseover", ["blind mouseover"], "mouseover,harm,nodead"),
    "mend": ("Heal the pet", ["pet", "heal pet", "pet heal"], "pet,nodead"),
    "revive": ("Revive the pet", ["pet", "pet revive"], "pet,dead"),
}
CHOICES = {
    "Warrior": {"Pummel": "interrupt"},
    "Paladin": {"Flash of Light": "heal", "Rebuke": "interrupt"},
    "Hunter": {"Mend Pet": "mend", "Revive Pet": "revive", "Counter Shot": "interrupt", "Muzzle": "interrupt"},
    "Rogue": {"Kick": "interrupt", "Sap": "sap", "Blind": "blind"},
    "Priest": {"Flash Heal": "heal", "Power Word: Shield": "shield"},
    "Death Knight": {"Mind Freeze": "interrupt"},
    "Shaman": {"Healing Surge": "heal", "Wind Shear": "interrupt"},
    "Mage": {"Polymorph": "sheep", "Counterspell": "interrupt"},
    "Warlock": {"Fear": "fear"},
    "Monk": {"Vivify": "heal", "Spear Hand Strike": "interrupt"},
    "Druid": {"Regrowth": "heal", "Skull Bash": "interrupt"},
    "Demon Hunter": {"Disrupt": "interrupt"},
    "Evoker": {"Living Flame": "heal", "Quell": "interrupt"},
}


def rows(directory, table):
    with (directory / f"{table}.csv").open(encoding="utf-8-sig", newline="") as handle:
        yield from csv.DictReader(handle)


def extract(directory):
    if directory.name != RETAIL:
        raise ValueError(f"Expected DB2 tables for {RETAIL}")
    playable = {row["ChrClassesID"] for row in rows(directory, "ChrClassUIDisplay")}
    classes = {row["Name_lang"]: row for row in rows(directory, "ChrClasses") if row["ID"] in playable}
    if classes.keys() != CHOICES.keys():
        raise ValueError(f"Missing or unknown class: {classes.keys() ^ CHOICES.keys()}")
    slots = list(rows(directory, "ChrSpecialization"))
    families = {row["SpellID"]: row["SpellClassSet"] for row in rows(directory, "SpellClassOptions")}
    abilities = {row["Spell"] for row in rows(directory, "SkillLineAbility")}
    abilities.update(row["SpellID"] for row in rows(directory, "TraitDefinition"))
    names = {spell for spells in CHOICES.values() for spell in spells}
    candidates = [row for row in rows(directory, "SpellName") if row["Name_lang"] in names and row["ID"] in abilities]
    result = {}
    for name, cls in classes.items():
        specs = {
            int(row["OrderIndex"]) + 1: row["Name_lang"]
            for row in slots
            if row["ClassID"] == cls["ID"] and row["Name_lang"] != "Initial"
        }
        if not specs or sorted(specs) != list(range(1, len(specs) + 1)):
            raise ValueError(f"Invalid specialization slots for {name}")
        spells = {}
        for spell in CHOICES[name]:
            matches = [
                int(row["ID"])
                for row in candidates
                if row["Name_lang"] == spell and families.get(row["ID"]) == cls["SpellClassSet"]
            ]
            # Polymorph has cosmetic variants. Fear also has a passive with the same name.
            # Select the base casts, still requiring the build, family and ability matches.
            base = {"Polymorph": 118, "Fear": 5782}.get(spell)
            if base is not None:
                matches = [spell_id for spell_id in matches if spell_id == base]
            if len(matches) != 1:
                raise ValueError(f"Expected one {name} spell for {spell}, found {matches}")
            spells[spell] = matches[0]
        result[name] = {"token": cls["Filename"], "specs": [specs[i] for i in sorted(specs)], "spells": spells}
    return {"build": RETAIL, "classes": result}


def render(data):
    classes = data["classes"]
    if data["build"] != RETAIL or classes.keys() != CHOICES.keys():
        raise ValueError(f"Re-extract the class and spell data for {RETAIL}")
    lines = [
        "local _, ns = ...",
        "",
        "if ns.broken then",
        "\treturn",
        "end",
        "",
        f"-- Generated by tools/gen_recipes.py from Retail {RETAIL}.",
        "-- spec:n uses the one-based specialization order within the player's class.",
        "ns.RetailSpecSlots = {",
    ]
    for cls in classes.values():
        slots = [str(i + 1) for i in range(len(cls["specs"]))]
        lines.append(f"\t{cls['token']} = {lua_list(slots)},")
    lines.extend(["}", "", "---@type MacroAssistRecipe[]", "ns.ClassRecipes = {"])
    for name, choices in CHOICES.items():
        cls = classes[name]
        for spell, intent in choices.items():
            title, words, target = INTENTS[intent]
            body = f"#showtooltip\n/cast [@{target}]" + ("[]" if target.startswith("mouseover") else "") + " %s"
            lines.extend(
                [
                    "\t{",
                    f"\t\twords = {lua_list(words)},",
                    f"\t\ttitle = {lua_string(title)},",
                    f'\t\tclass = "{cls["token"]}",',
                    f"\t\tbody = {lua_string(body)},",
                    f"\t\tspells = {{ {cls['spells'][spell]} }},",
                    "\t},",
                ]
            )
    return "\n".join([*lines, "}", ""])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--retail", action="store_true", required=True)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--extract", type=Path)
    mode.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.extract:
        data = extract(args.extract)
        SOURCE.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote {SOURCE}")
        return
    expected = render(json.loads(SOURCE.read_text(encoding="utf-8")))
    if args.check:
        if expected != OUTPUT.read_text(encoding="utf-8"):
            parser.error(f"{OUTPUT} is stale")
        print(f"{len(CHOICES)} classes and {sum(map(len, CHOICES.values()))} recipes match {RETAIL}")
    else:
        OUTPUT.write_text(expected, encoding="utf-8")


if __name__ == "__main__":
    main()
