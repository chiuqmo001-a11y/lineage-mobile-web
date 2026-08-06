#!/usr/bin/env python3
"""Inline SVG assets as data-URIs in app.css."""

import base64
import re
import sys
from pathlib import Path

ASSETS = [
    ("/images/tiles/dirt.svg", "apps/l1j_live/priv/static/images/tiles/dirt.svg"),
    ("/images/ui/hp_mp_bar.svg", "apps/l1j_live/priv/static/images/ui/hp_mp_bar.svg"),
    ("/images/ui/level_orb.svg", "apps/l1j_live/priv/static/images/ui/level_orb.svg"),
    ("/images/ui/equipment_slot.svg", "apps/l1j_live/priv/static/images/ui/equipment_slot.svg"),
    ("/images/ui/minimap.svg", "apps/l1j_live/priv/static/images/ui/minimap.svg"),
    ("/images/ui/chat_tab.svg", "apps/l1j_live/priv/static/images/ui/chat_tab.svg"),
    ("/images/ui/chatbox_bg.svg", "apps/l1j_live/priv/static/images/ui/chatbox_bg.svg"),
]


def to_data_uri(path):
    svg = Path(path).read_text()
    b64 = base64.b64encode(svg.encode("utf-8")).decode("ascii")
    return f'url("data:image/svg+xml;base64,{b64}")'


def main():
    css_path = Path("apps/l1j_live/assets/app.css")
    css = css_path.read_text()
    # Strip any inline data URIs (so re-runs work).
    css = re.sub(r"data:image/svg\+xml;base64,[A-Za-z0-9+/=]+", "DATAURI", css)
    # Strip any 'background-image: background-image:' double-prefix.
    css = re.sub(r"background-image: background-image:", "background-image:", css)

    for url, path in ASSETS:
        if not Path(path).exists():
            print(f"⚠️  Missing: {path}", file=sys.stderr)
            continue
        uri = to_data_uri(path)
        # Replace url("...path...") one at a time, with a fallback that
        # handles accidental duplicate prefixes.
        target = f'url("{url}");'
        css = css.replace(f"background-image: {target}", f"background-image: {uri};")
        css = css.replace(target, uri + ";")
        print(f"  {path}: replaced")

    css_path.write_text(css)
    print(f"✓ Wrote {css_path}")


if __name__ == "__main__":
    main()
