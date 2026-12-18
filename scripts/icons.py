#!/usr/bin/env python3
"""Writes the logo SVGs from the shapes drawn in design/icon-shapes.svg.

PNG and icns files are made by scripts/icons.swift.
"""
import re
from pathlib import Path

root = Path(__file__).resolve().parent.parent
source = (root / "design/icon-shapes.svg").read_text()
shapes = source[source.index(">") + 1 : source.rindex("</svg>")].strip()

# Inner shadows as (dx, dy, blur, colour, opacity); the tile's are listed top light first.
TILE_SHADOWS = [
    (0, -10, 6, "#a52312", 0.75),
    (-4, 0, 4.5, "#aa2814", 0.28),
    (5, 4, 5, "#ffb49e", 0.7),
    (0, 12, 7, "#ffc4b0", 0.95),
    (0, 3, 1.5, "#ffffff", 0.45),
]
BAR_SHADOWS = [(0, -1, 0.5, "#78a0ff", 0.55), (-2, 0, 2, "#000e60", 0.25), (2, 0, 2, "#000e60", 0.35), (0, 5, 3, "#000e60", 0.7)]


def inner_shadow(name, shadows):
    parts, merge = [], '<feMergeNode in="SourceGraphic"/>'
    for i, (dx, dy, blur, colour, opacity) in enumerate(shadows):
        parts.append(
            f'<feOffset in="SourceAlpha" dx="{dx}" dy="{dy}"/><feGaussianBlur stdDeviation="{blur}" result="b{i}"/>'
            f'<feFlood flood-color="{colour}" flood-opacity="{opacity}"/><feComposite in2="b{i}" operator="out"/>'
            f'<feComposite in2="SourceAlpha" operator="in" result="s{i}"/>'
        )
        merge += f'<feMergeNode in="s{i}"/>'
    return (
        f'<filter id="pb-{name}" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">'
        f'{"".join(parts)}<feMerge>{merge}</feMerge></filter>'
    )


def mark():
    bar = re.search(r"<rect [^>]*pb-bl[^>]*/>", shapes).group(0)
    body = shapes.replace(bar, bar.replace("/>", ' filter="url(#pb-bar)"/>'))
    defs = (
        '<defs><linearGradient id="pb-tile" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f86f51"/>'
        '<stop offset="0.5" stop-color="#f25a3e"/><stop offset="1" stop-color="#ea4c34"/></linearGradient>'
        + inner_shadow("edge", TILE_SHADOWS)
        + inner_shadow("bar", BAR_SHADOWS)
        + "</defs>"
    )
    return defs + '<rect width="302" height="302" rx="64" fill="url(#pb-tile)" filter="url(#pb-edge)"/>' + body


svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 302 302">{mark()}</svg>\n'
for name in ("logo.svg", "icon.svg", "icon-dark.svg", "favicon.svg"):
    (root / "apps/docs/public" / name).write_text(svg)

banner = root / ".github/assets/banner.svg"
text = banner.read_text()
start, end = text.index('<g transform="translate(20 22)'), text.index('<text class="word"')
text = text[:start] + f'<g transform="translate(20 22) scale({256 / 302:.6f})">{mark()}</g>' + text[end:]
banner.write_text(text)
(root / "apps/docs/public/banner.svg").write_text(text)
