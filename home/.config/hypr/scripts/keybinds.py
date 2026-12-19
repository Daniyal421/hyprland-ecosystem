#!/usr/bin/env python3
"""Every Hyprland keybind and what it does, read straight from binds.lua.

  keybinds.py            searchable popup (wofi), bound to SUPER + /
  keybinds.py --print    plain list in the terminal
  keybinds.py --markdown table (the ecosystem repo's KEYBINDS.md)

Descriptions come from a bind's own trailing "-- comment" when it has one, otherwise
they're worked out from the command, so the list stays right when binds change.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

BINDS = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "hypr/modules/binds.lua"

KEY_NAMES = {
    "return": "Enter", "space": "Space", "tab": "Tab", "left": "←", "right": "→", "up": "↑", "down": "↓",
    "slash": "/", "home": "Home", "print": "Print", "mouse_down": "Scroll down", "mouse_up": "Scroll up",
    "mouse:272": "Left-drag", "mouse:273": "Right-drag", "escape": "Esc",
    "xf86audioraisevolume": "Volume-up key", "xf86audiolowervolume": "Volume-down key", "xf86audiomute": "Mute key",
    "xf86audiomicmute": "Mic-mute key", "xf86monbrightnessup": "Brightness-up key",
    "xf86monbrightnessdown": "Brightness-down key", "xf86audionext": "Next-track key", "xf86audioprev": "Previous-track key",
    "xf86audioplay": "Play key", "xf86audiopause": "Pause key",
}
MEDIA = [
    (r"set-volume .*\+", "Volume up"), (r"set-volume .*-", "Volume down"),
    (r"set-mute @DEFAULT_AUDIO_SINK@", "Mute / unmute"), (r"set-mute @DEFAULT_AUDIO_SOURCE@", "Mute / unmute microphone"),
    (r"brightnessctl .*\+", "Brightness up"), (r"brightnessctl .*-", "Brightness down"),
    (r"playerctl next", "Next track"), (r"playerctl previous", "Previous track"), (r"playerctl play-pause", "Play / pause"),
    (r"hyprshot -m region", "Screenshot a region"), (r"hyprshot -m window", "Screenshot a window"),
    (r"hyprshot -m output", "Screenshot the screen"), (r"hyprlock", "Lock the screen"),
    (r"keybinds\.py", "Show all keybinds (this list)"),
]
NEXUS = {"toggle": "NEXUS: open / close the sidebar", "talk": "NEXUS: talk now", "explain": "NEXUS: explain the selected text"}


def words(camel: str) -> str:
    """toggleControlCenter -> 'control center'."""
    camel = re.sub(r"^(toggle|show)", "", camel)
    return re.sub(r"(?<!^)(?=[A-Z])", " ", camel).lower().strip() or "show / hide"


def code_and_comment(line: str) -> tuple[str, str]:
    """Split a Lua line at its "--" comment, ignoring "--" inside strings."""
    quote = ""
    for j, ch in enumerate(line):
        if quote:
            if ch == quote and line[j - 1] != "\\":
                quote = ""
        elif ch in "\"'":
            quote = ch
        elif line.startswith("--", j):
            return line[:j].rstrip(), line[j:].lstrip("- ").strip()
    return line.rstrip(), ""


def strings(src: str) -> dict[str, str]:
    """`local name = "value"` (and simple concatenations of earlier ones)."""
    env: dict[str, str] = {}
    for line in src.splitlines():
        code, _ = code_and_comment(line)
        m = re.match(r"\s*local\s+(\w+)\s*=\s*(.+)$", code)
        if not m:
            continue
        name, expr = m.groups()
        value = concat(expr, env)
        if value is not None:
            env[name] = value
    return env


def concat(expr: str, env: dict[str, str]) -> str | None:
    out = ""
    for part in re.split(r"\s*\.\.\s*", expr.strip()):
        if m := re.fullmatch(r'"([^"]*)"|\'([^\']*)\'', part):
            out += m.group(1) if m.group(1) is not None else m.group(2)
        elif part in env:
            out += env[part]
        else:
            return None
    return out


def pretty_keys(combo: str) -> str:
    parts = [p.strip() for p in combo.replace("+", " + ").split("+") if p.strip()]
    return " + ".join(KEY_NAMES.get(p.lower(), p.upper() if len(p) == 1 else p) for p in parts)


def describe(action: str, env: dict[str, str], above: str) -> str:
    a = action.strip()
    if m := re.match(r"hl\.dsp\.exec_cmd\((.*)\)\s*$", a, re.S):
        arg = m.group(1).strip()
        cmd = concat(arg, env)
        if cmd is None:
            cmd = arg
        if re.fullmatch(r"\w+", arg) and arg in env:  # exec_cmd(terminal)
            return f"Open {arg_name(arg)} ({os.path.basename(env[arg].split()[0])})"
        if m2 := re.search(r"ui/shell call nexus (\w+)", cmd):
            return NEXUS.get(m2.group(1), f"NEXUS: {m2.group(1)}")
        if m2 := re.search(r"call (tide|island|overview) (\w+)", cmd):
            what, verb = m2.groups()
            if what == "overview":
                return "Tide Island: workspace overview"
            if what == "island":
                return "Tide Island: show / hide the island"
            return {"swipeRight": "Tide Island: swipe right", "swipeLeft": "Tide Island: swipe left"}.get(
                verb, f"Tide Island: {words(verb)}")
        for pattern, label in MEDIA:
            if re.search(pattern, cmd):
                return label
        return f"Run: {cmd}"
    if "window.close" in a:
        return "Close the window"
    if "window.float" in a:
        return "Float / tile the window"
    if "togglesplit" in a:
        return "Switch split direction"
    if "window.drag" in a:
        return "Move the window with the mouse"
    if "window.resize" in a:
        return "Resize the window with the mouse"
    if "fullscreen" in a:
        return "Fullscreen"
    if m := re.search(r'focus\(\{\s*direction\s*=\s*"(\w+)"', a):
        return f"Focus the window {m.group(1)}"
    if m := re.search(r'focus\(\{\s*workspace\s*=\s*"e([+-])1"', a):
        return "Next workspace" if m.group(1) == "+" else "Previous workspace"
    if m := re.search(r'toggle_special\("(\w+)"\)', a):
        return {"nexus": "Peek at NEXUS's hidden browser", "magic": "Show / hide the scratchpad"}.get(
            m.group(1), f"Show / hide special workspace '{m.group(1)}'")
    if m := re.search(r'window\.move\(\{\s*workspace\s*=\s*"special:(\w+)"', a):
        return "Send the window to the scratchpad" if m.group(1) == "magic" else f"Send the window to '{m.group(1)}'"
    if a.startswith("function") and above:
        return re.sub(r"\s+with\s+SUPER.*$", "", above, flags=re.I)
    return a.split("(")[0].replace("hl.dsp.", "")


def arg_name(var: str) -> str:
    return {"fileManager": "file manager", "menu": "app launcher"}.get(var, var)


def collect() -> list[tuple[str, str]]:
    src = BINDS.read_text()
    env = strings(src)
    lines = src.splitlines()
    out: list[tuple[str, str]] = []
    above = ""
    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()
        if stripped.startswith("--"):
            text = stripped.lstrip("- ").strip()
            if text and not set(text) <= set("-"):
                above = text
            i += 1
            continue
        if re.match(r"for\s+\w+\s*=\s*1\s*,\s*10\s+do", stripped):  # the workspace loop
            body = []
            i += 1
            while i < len(lines) and lines[i].strip() != "end":
                body.append(lines[i])
                i += 1
            mod = env.get("mainMod", "SUPER")
            for b in body:
                if "focus" in b and "workspace" in b:
                    out.append((pretty_keys(f"{mod} + 1…0"), "Go to workspace 1–10"))
                elif "move" in b and "workspace" in b:
                    out.append((pretty_keys(f"{mod} + SHIFT + 1…0"), "Move the window to workspace 1–10"))
            i += 1
            continue
        if "hl.bind(" in stripped and not stripped.startswith("--"):
            call = stripped
            depth = call.count("(") - call.count(")")
            while depth > 0 and i + 1 < len(lines):  # multi-line bind (Lua function)
                i += 1
                call += "\n" + lines[i].strip()
                depth += lines[i].count("(") - lines[i].count(")")
            comment = code_and_comment(call.splitlines()[0])[1]
            inner = call[call.index("hl.bind(") + len("hl.bind("):]
            key_expr, _, rest = inner.partition(",")
            combo = concat(key_expr, env)
            if combo is not None:
                action = split_action(rest)
                auto = describe(action, env, above)
                if comment and (auto.startswith("Run:") or "(" not in action):
                    auto = comment  # couldn't work it out: trust the note
                elif comment and len(comment.split()) <= 3:
                    auto += f" ({comment})"  # a short note, e.g. "dwindle only"
                out.append((pretty_keys(combo), auto))
        i += 1
    return out


def split_action(rest: str) -> str:
    depth = 0
    for j, ch in enumerate(rest):
        if ch in "({":
            depth += 1
        elif ch in ")}":
            if depth == 0:
                return rest[:j]
            depth -= 1
        elif ch == "," and depth == 0:
            return rest[:j]
    return rest


def main() -> None:
    binds = collect()
    seen: dict[str, int] = {}
    for k, _ in binds:
        seen[k] = seen.get(k, 0) + 1
    rows = [(k, d + ("  (also bound to something else)" if seen[k] > 1 else "")) for k, d in binds]
    width = max(len(k) for k, _ in rows)
    if "--markdown" in sys.argv:
        print("| Keys | What it does |\n|---|---|")
        for k, d in rows:
            print(f"| `{k}` | {d} |")
        return
    text = "\n".join(f"{k.ljust(width)}   {d}" for k, d in rows)
    if "--print" in sys.argv or not shutil.which("wofi"):
        print(text)
        return
    style = Path(__file__).with_name("keybinds.css")
    cmd = ["wofi", "--dmenu", "-i", "--prompt", "Search keybinds", "--width", "760", "--height", "620",
           "--cache-file", "/dev/null"]
    if style.exists():
        cmd += ["--style", str(style)]
    subprocess.run(cmd, input=text, text=True, stdout=subprocess.DEVNULL)


if __name__ == "__main__":
    main()
