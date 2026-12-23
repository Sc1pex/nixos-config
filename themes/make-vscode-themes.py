"""Builds a VS Code extension with every theme and accent ready made, from the official themes.

Catppuccin's own extension changes the accent by rewriting its files and asking for a reload. With one theme per
accent, VS Code switches at once. Tokyo Night has no Moon for VS Code: that one is Storm with Moon's official colours.
usage: make-vscode-themes.py CATPPUCCIN_EXTENSION TOKYO_NIGHT_EXTENSION TOKYONIGHT_NVIM DUX_CATPPUCCIN_JSON OUT
"""
import json, os, re, sys

catppuccin, tokyo, nvim, dux, out = sys.argv[1:]
os.makedirs(out + "/themes")
listed = []


def save(name, theme, kind):
    file = "themes/" + re.sub(r"\W+", "-", name.lower()) + ".json"
    theme["name"] = name
    json.dump(theme, open(f"{out}/{file}", "w"))
    listed.append({"id": name, "label": name, "uiTheme": kind, "path": "./" + file})


def loads(text):
    """JSON with comments and trailing commas, as VS Code allows"""
    text = re.sub(r'("(?:\\.|[^"\\])*")|//[^\n]*|/\*.*?\*/', lambda m: m[1] or "", text, flags=re.S)
    return json.loads(re.sub(r'("(?:\\.|[^"\\])*")|,(?=\s*[}\]])', lambda m: m[1] or "", text))


# Places where the colour has a meaning of its own, so it must not become the accent
MEANING = re.compile(r"^(debugTokenExpression|symbolIcon|charts|issues|pullRequests|gitlens|scmGraph|gitDecoration|editorBracketHighlight|terminal\.ansi)")
accents = json.load(open(dux))["variants"]["accents"]
for flavor in ("mocha", "macchiato", "frappe", "latte"):
    official = open(f"{catppuccin}/themes/{flavor}.json").read()
    mauve = next(a for a in accents if a["id"] == "mauve")[flavor]["primary"].lower()
    for accent in accents:
        theme = json.loads(official)
        colour = accent[flavor]["primary"].lower()
        swapped = 0
        for key, value in theme["colors"].items():
            if isinstance(value, str) and value.lower().startswith(mauve) and not MEANING.match(key):
                theme["colors"][key] = colour + value[7:]
                swapped += 1
        assert swapped > 30, f"{flavor}: the accent moved to other keys"
        save(f"Catppuccin {flavor.title()} {accent['name']}", theme, "vs" if flavor == "latte" else "vs-dark")

for name, file in (("Tokyo Night", "tokyo-night"), ("Tokyo Night Storm", "tokyo-night-storm")):
    save(name, loads(open(f"{tokyo}/themes/{file}-color-theme.json").read()), "vs-dark")


def palette(variant):
    text = open(f"{nvim}/lua/tokyonight/colors/{variant}.lua").read().split("git = {")[0]
    return dict(re.findall(r'^\s*(\w+) = "(#\w{6})"', text, re.M))


storm, moon = palette("storm"), palette("moon")
swap = {storm[k].lower(): moon[k].lower() for k in storm if k in moon}
text = open(f"{tokyo}/themes/tokyo-night-storm-color-theme.json").read()
save("Tokyo Night Moon", loads(re.sub(r"#[0-9a-fA-F]{6}", lambda m: swap.get(m[0].lower(), m[0]), text)), "vs-dark")

json.dump({
    "name": "dux-themes", "publisher": "laptop", "version": "1.0.0", "displayName": "Themes that follow Dux",
    "engines": {"vscode": "^1.60.0"}, "categories": ["Themes"], "contributes": {"themes": listed},
}, open(out + "/package.json", "w"), indent=2)
print(len(listed), "themes")
