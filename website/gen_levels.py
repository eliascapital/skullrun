"""Fills the website's level list from the level files.

Every levels/level_XX.txt (and levels/shadow/level_XX.txt, the Shadow Realm) becomes one entry, using its `name:` and `about:`
lines, so new levels show up on the website automatically.
Usage: python3 website/gen_levels.py build/index.html
"""
import glob
import html
import os
import sys

# Accent colour per theme (the theme's tile_top colour in scripts/config.gd).
THEME_COLORS = {
    "crypt": "#6d5f8f", "graveyard": "#3f7a4a", "bonecaves": "#d8c9a8", "forge": "#ff7b2e",
    "tower": "#e63946", "frost": "#8fd8f0", "wells": "#6bd49a", "ossuary": "#efe4cc",
    "throne": "#ffd166", "abyss": "#4ff0d0", "keep": "#59ff8a", "bog": "#a3d94a",
    "cauldron": "#b07cff", "circus": "#ffd166",
    "serpent": "#c8a040", "olive": "#8fa032",
    "cave": "#6ad8e8", "hollow": "#ffb23e", "plains": "#c9a35a", "castle": "#a898e0",
    "dungeon": "#8fc46a", "sewer": "#5ad8b0", "nest": "#d9d4e8",
    "clockwork": "#e0a050", "void": "#c38cff", "shadow": "#a855ff", "deadwood": "#d2552a", "blackice": "#bfe8ff", "glitch": "#5ff2ff",
    "stage": "#ff4fd8",
    "lunar": "#c3c7d4",
    "space": "#8ff3ff",
}


def level_number(path):
    """level_100.txt sorts after level_99.txt (the game sorts by number too)."""
    digits = "".join(ch for ch in os.path.basename(path) if ch.isdigit())
    return int(digits or 0)


def read_level(path):
    info = {"name": os.path.basename(path)[:-4], "theme": "crypt", "about": ""}
    is_boss = False
    in_map = False
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if line == "---":
            in_map = True
            continue
        if in_map:
            if not line.startswith(";") and any(b in line for b in "KLAOunjp(_`\\$☾☠❄"):  # the bosses
                is_boss = True
        elif ":" in line and not line.startswith(";"):
            key, value = line.split(":", 1)
            if key.strip().lower() in info:
                info[key.strip().lower()] = value.strip()
    info["boss"] = is_boss
    return info


def main():
    page = sys.argv[1]
    root = os.path.join(os.path.dirname(__file__), "..")
    text = open(page, encoding="utf-8").read()
    total = 0
    for folder, mark in (("", "<!-- LEVEL_LIST -->"), ("shadow", "<!-- SHADOW_LIST -->")):
        items = level_items(sorted(glob.glob(os.path.join(root, "levels", folder, "level_*.txt")), key=level_number))
        text = text.replace(mark, "\n".join(items))
        total += len(items)
    text = text.replace("{{LEVEL_COUNT}}", str(total))
    open(page, "w", encoding="utf-8").write(text)
    print("Website level list: %d levels" % total)


def level_items(paths):
    items = []
    for p in paths:
        lv = read_level(p)
        color = THEME_COLORS.get(lv["theme"], "#e63946")
        cls = ' class="boss"' if lv["boss"] else ""
        items.append('    <li style="--c:%s"%s><b>%s</b><span>%s</span></li>'
                     % (color, cls, html.escape(lv["name"]), html.escape(lv["about"])))
    return items


main()
