"""Puts every theme in its own folder, with the preview pictures Dux shows in its theme settings.
usage: make-previews.py THEMES OUT
"""
import glob, json, os, sys

FONT = 'font-family="system-ui, sans-serif"'


def picture(title, c):
    def text(x, y, size, colour, words, more=""):
        return f'<text x="{x}" y="{y}" {FONT} font-size="{size}" fill="{colour}" {more}>{words}</text>'

    def dot(x, y, r, colour):
        return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{colour}"/>'

    accent, words, muted = c["primary"], c["surfaceText"], c["surfaceVariantText"]
    return "\n".join([
        '<svg xmlns="http://www.w3.org/2000/svg" width="280" height="240" viewBox="0 0 280 240">',
        f'<rect width="280" height="240" fill="{c["surfaceContainerLow"]}"/>',
        f'<rect x="12" y="9" width="20" height="8" rx="4" fill="{accent}"/>', dot(40, 13, 3, muted), dot(50, 13, 3, muted),
        text(140, 17, 10, accent, "9:41", 'text-anchor="middle"'),
        dot(238, 13, 4, c["info"]), dot(252, 13, 4, c["warning"]), dot(266, 13, 4, c["error"]),
        f'<rect x="14" y="38" width="252" height="190" rx="12" fill="{c["surfaceContainer"]}" stroke="{c["outline"]}" stroke-opacity="0.5"/>',
        text(28, 61, 12.5, words, title, 'font-weight="600"'), text(28, 77, 9.5, muted, "Secondary text"),
        f'<rect x="26" y="87" width="228" height="50" rx="8" fill="{c["surfaceContainerHigh"]}"/>',
        text(38, 105, 10, words, "Nested card"), text(38, 120, 9, muted, "Body text on an elevated surface"),
        f'<rect x="26" y="145" width="228" height="22" rx="6" fill="{c["surface"]}"/>', text(38, 160, 9, muted, "Search"),
        f'<rect x="26" y="175" width="78" height="22" rx="11" fill="{accent}"/>',
        text(65, 190, 9.5, c["primaryText"], "Button", 'font-weight="600" text-anchor="middle"'),
        f'<rect x="112" y="175" width="70" height="22" rx="11" fill="{c["surfaceContainerHighest"]}"/>',
        text(147, 190, 9.5, words, "Chip", 'text-anchor="middle"'),
        *(dot(34 + 20 * i, 212, 7, c[k]) for i, k in enumerate(("primary", "secondary", "error", "warning", "info"))),
        "</svg>",
    ])


for file in glob.glob(sys.argv[1] + "/*.json"):
    theme = json.load(open(file))
    folder = f"{sys.argv[2]}/{theme['id']}"
    os.makedirs(folder)
    json.dump(theme, open(folder + "/theme.json", "w"), indent=2, ensure_ascii=False)
    variants = theme.get("variants") or {}
    if variants.get("type") == "multi":
        for mode, d in variants["defaults"].items():
            flavor = next(f for f in variants["flavors"] if f["id"] == d["flavor"])
            accent = next(a for a in variants["accents"] if a["id"] == d["accent"])
            open(f"{folder}/preview-{mode}.svg", "w").write(picture(theme["name"], {**flavor[mode], **accent[d["flavor"]]}))
    elif variants.get("options"):
        for v in variants["options"]:
            open(f"{folder}/preview-{v['id']}-dark.svg", "w").write(picture(f"{theme['name']} {v['name']}", v["dark"]))
    else:
        open(f"{folder}/preview-dark.svg", "w").write(picture(theme["name"], theme["dark"]))
