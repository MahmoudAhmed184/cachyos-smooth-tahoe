#!/usr/bin/env python3
"""Generate the neutral charcoal monogram avatar at ~/.face.icon (+ ~/.face).

The ring uses the current accent: --accent, then the accent saved in
~/.config/smooth-theme/state.json, then WhiteSurDark.colors, then blue (#0091ff).
Initials are saved to ~/.config/smooth-theme/initials so smooth-recolor
keeps the ring in sync when the accent changes.
"""
import argparse
import json
import os
import re
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HOME = Path.home()
STATE_DIR = HOME / ".config/smooth-theme"
STATE_FILE = STATE_DIR / "state.json"
INITIALS_FILE = STATE_DIR / "initials"
SCHEME_FILE = HOME / ".local/share/color-schemes/WhiteSurDark.colors"
DEFAULT_ACCENT = "#0091ff"


def clean_initials(value: str) -> str:
    return "".join(ch for ch in value.upper() if ch.isalnum())[:2]


def initials_from_user(user: str) -> str:
    parts = [p for p in re.split(r"[-_.\s]+", user.strip()) if p]
    if len(parts) >= 2:
        letters = "".join(p[0] for p in parts[:2] if p[0].isalnum()).upper()
        if letters:
            return letters[:2]
    return clean_initials(user) or "U"


def normalize_hex(value: str) -> str | None:
    value = value.strip()
    if not value.startswith("#"):
        value = "#" + value
    if re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        return value.lower()
    return None


def saved_initials() -> str:
    if INITIALS_FILE.is_file():
        return clean_initials(INITIALS_FILE.read_text(encoding="utf-8").strip())
    return ""


def saved_accent() -> str | None:
    if STATE_FILE.is_file():
        try:
            data = json.loads(STATE_FILE.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            data = {}
        if isinstance(data, dict) and isinstance(data.get("accent"), str):
            accent = normalize_hex(data["accent"])
            if accent:
                return accent
    if SCHEME_FILE.is_file():
        try:
            text = SCHEME_FILE.read_text(encoding="utf-8")
        except OSError:
            text = ""
        m = re.search(r"(?ms)^\[Colors:Button\]\s*\n(.*?)(?=^\[|\Z)", text)
        if m:
            m2 = re.search(r"^DecorationFocus=(\d+),(\d+),(\d+)\s*$", m.group(1), re.M)
            if m2:
                r, g, b = (max(0, min(255, int(x))) for x in m2.groups())
                return f"#{r:02x}{g:02x}{b:02x}"
    return None


def load_inter_semibold(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    try:
        out = subprocess.run(
            ["fc-match", "-f", "%{file}\t%{index}", "Inter:weight=semibold"],
            capture_output=True, text=True, timeout=5,
        ).stdout.strip()
        if "\t" in out:
            font_path, idx_s = out.split("\t", 1)
            idx = int(idx_s) if idx_s.isdigit() else 0
            if os.path.exists(font_path):
                return ImageFont.truetype(font_path, size, index=idx)
    except Exception:
        pass
    return ImageFont.load_default()


def render_avatar(accent: str, initials: str, home: Path | None = None) -> Path:
    target_home = HOME if home is None else home
    initials = clean_initials(initials) or "U"
    accent = normalize_hex(accent) or DEFAULT_ACCENT
    r, g, b = (int(accent[i:i + 2], 16) for i in (1, 3, 5))

    w = 512
    # Start fully transparent, composite each layer cleanly with alpha_composite
    # (PIL ImageDraw overwrites alpha in RGBA mode, which caused transparent rings).
    base = Image.new("RGBA", (w, w), (0, 0, 0, 0))

    # Solid #1e1e1e inner disc covering seamlessly to the outer accent bezel
    disc = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    ImageDraw.Draw(disc).ellipse((14, 14, w - 14, w - 14), fill=(30, 30, 30, 255))
    base = Image.alpha_composite(base, disc)

    # Solid #1e1e1e inner disc + crisp opaque accent ring
    ring_layer = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring_layer)
    rd.ellipse((14, 14, w - 14, w - 14), outline=(r, g, b, 255), width=18)
    base = Image.alpha_composite(base, ring_layer)

    # Inner subtle glass divider rim: rgba(255, 255, 255, 0.07) -> alpha 18
    rim_layer = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    ImageDraw.Draw(rim_layer).ellipse((32, 32, w - 32, w - 32), outline=(255, 255, 255, 18), width=3)
    base = Image.alpha_composite(base, rim_layer)

    # Monogram text (#F2F2F2) rendered with Inter SemiBold (proper TTC index)
    txt_layer = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    td = ImageDraw.Draw(txt_layer)
    font = load_inter_semibold(198)
    bbox = td.textbbox((0, 0), initials, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    td.text(((w - tw) / 2 - bbox[0], (w - th) / 2 - bbox[1]), initials, font=font, fill=(242, 242, 242, 255))
    base = Image.alpha_composite(base, txt_layer)

    face_icon = target_home / ".face.icon"
    tmp = face_icon.with_name(f".face.icon.smooth-tmp-{os.getpid()}")
    base.resize((256, 256), Image.Resampling.LANCZOS).save(tmp, format="PNG")
    os.replace(tmp, face_icon)
    face_link = target_home / ".face"
    if os.path.lexists(face_link):
        face_link.unlink()
    os.symlink(".face.icon", face_link)
    return face_icon


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Generate the neutral charcoal monogram avatar at ~/.face.icon using the current accent color."
    )
    parser.add_argument("initials_pos", nargs="?", metavar="INITIALS", help=argparse.SUPPRESS)
    parser.add_argument("--initials", metavar="AA", help="monogram initials (1-2 letters); saved for later recolors")
    parser.add_argument("--accent", metavar="COLOR", help="ring accent as #rrggbb (default: saved accent, else blue #0091ff)")
    args = parser.parse_args()

    user_initials = initials_from_user(os.environ.get("USER", "U"))
    pos_initials = clean_initials(args.initials_pos or "")
    cli_initials = clean_initials(args.initials) if args.initials is not None else pos_initials
    initials = cli_initials or saved_initials() or user_initials

    accent = None
    if args.accent:
        accent = normalize_hex(args.accent)
        if not accent:
            parser.error("--accent must be a #rrggbb color")
    accent = accent or saved_accent() or DEFAULT_ACCENT

    face_icon = render_avatar(accent, initials)
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    INITIALS_FILE.write_text(initials + "\n", encoding="utf-8")
    print(f"Generated {face_icon} with initials '{initials}' and accent {accent}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
