"""Makes VS Code, Neovim and Ghostty use the theme chosen in Dux. Runs at login and whenever Dux saves a setting.

themes/apps.json says what each theme is called in each program. A theme that isn't listed there changes nothing.
In VS Code's settings only the value of workbench.colorTheme is touched.
"""
import json, os, re, signal, sys, tempfile

apps, palettes = json.load(open(sys.argv[1])), sys.argv[2]
home = os.path.expanduser("~")
config = os.environ.get("XDG_CONFIG_HOME") or home + "/.config"
state = os.environ.get("XDG_STATE_HOME") or home + "/.local/state"


def read(path):
    try:
        return open(path).read()
    except FileNotFoundError:
        return None


def write(path, text):
    """Replace a file in one step, only if it changes. Follows links, so a linked settings file stays linked."""
    path = os.path.realpath(path)
    if read(path) == text:
        return False
    os.makedirs(os.path.dirname(path), exist_ok=True)
    mode = os.stat(path).st_mode & 0o777 if os.path.exists(path) else 0o644
    fd, new = tempfile.mkstemp(dir=os.path.dirname(path))
    with os.fdopen(fd, "w") as f:
        f.write(text)
    os.chmod(new, mode)
    os.replace(new, path)
    return True


def chosen():
    """The theme, variant and accent selected in Dux, and the accent's colour if it isn't the theme's own"""
    dux = json.loads(read(config + "/dms/settings.json") or "{}")
    file = (dux.get("customThemeFile") or "").replace("~", home, 1)
    if dux.get("currentThemeName") != "custom" or not file or not read(file):
        return None
    theme = json.loads(read(file))
    name, variants = theme.get("id"), theme.get("variants") or {}
    picked = (dux.get("registryThemeVariants") or {}).get(name)
    if variants.get("type") == "multi":
        light = json.loads(read(state + "/dms/session.json") or "{}").get("isLightMode")
        mode = "light" if light else "dark"
        stored = picked if isinstance(picked, dict) else {}
        picked = {**variants["defaults"].get(mode, variants["defaults"]["dark"]), **(stored.get(mode) or {})}
        accent = next((a for a in variants["accents"] if a["id"] == picked.get("accent")), {})
        own = picked.get("accent") == variants["defaults"].get(mode, variants["defaults"]["dark"])["accent"]
        colour = None if own else accent.get(picked.get("flavor"), {}).get("primary")
        return name, picked.get("flavor"), picked.get("accent"), accent.get("name", ""), colour
    return name, picked if isinstance(picked, str) and picked else variants.get("default", "default"), None, "", None


def set_vscode(theme):
    path = config + "/Code/User/settings.json"
    text = read(path)
    entry = '"workbench.colorTheme": ' + json.dumps(theme)
    if text is None or not text.strip():
        return write(path, "{\n    " + entry + "\n}\n")
    # not the ones behind a //
    current = re.compile(r'^((?:(?!//).)*?)"workbench\.colorTheme"\s*:\s*"[^"]*"', re.M)
    if current.search(text):
        text = current.sub(lambda m: m[1] + entry, text, count=1)
    else:
        empty = re.fullmatch(r"\s*\{\s*\}\s*", text)
        text = text.replace("{", "{\n    " + entry + ("\n" if empty else ","), 1)
    return write(path, text)


def reload_ghostty():
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            if os.stat("/proc/" + pid).st_uid == os.getuid() and read(f"/proc/{pid}/comm").strip() in ("ghostty", ".ghostty-wrappe"):
                os.kill(int(pid), signal.SIGUSR2)
        except (OSError, AttributeError):
            pass


now = chosen()
names = apps.get(now[0], {}).get(now[1]) if now else None
if not names:
    print("Not one of the listed themes, leaving the programs as they are:", now)
    sys.exit()
theme, variant, accent, accent_name, colour = now
vscode = names["vscode"].replace("{accent}", accent_name)
if "{accent}" in names["vscode"]:
    colour = None  # this one has accents of its own everywhere
elif colour:
    vscode += " " + accent_name
if set_vscode(vscode):
    print("VS Code:", vscode)
if write(state + "/theme-sync/neovim.json", json.dumps({"colorscheme": names["neovim"], "accent": accent, "colour": colour}) + "\n"):
    print("Neovim:", names["neovim"], accent or "")
if write(config + "/ghostty/themes/theme-palette", read(f"{palettes}/{names['ghostty']}")):
    print("Ghostty:", names["ghostty"])
    reload_ghostty()
