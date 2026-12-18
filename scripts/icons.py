#!/usr/bin/env python3
"""Writes the logo SVGs. PNG and icns files are made by scripts/icons.swift."""
from pathlib import Path

ORANGE, ORANGE_DARK, WHITE, IRIS = "#f05138", "#ff6a4d", "#ffffff", "#0036ff"

CROSS = (
    "M27.5 8h9a4 4 0 014 4v9.5a2 2 0 002 2H52a4 4 0 014 4v9a4 4 0 01-4 4h-9.5a2 2 0 00-2 2V52"
    "a4 4 0 01-4 4h-9a4 4 0 01-4-4v-9.5a2 2 0 00-2-2H12a4 4 0 01-4-4v-9a4 4 0 014-4h9.5a2 2 0 002-2V12"
    "a4 4 0 014-4z"
)


def gradient(name, top, bottom):
    return f'<linearGradient id="pb-{name}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>'


def mark(tile, top="#fa6a50", bottom="#e8452c"):
    """The 3D mark, built from layered shapes so every renderer draws it alike."""
    arrows = "M32 11.8l4.6 4.9h-9.2zM32 52.2l-4.6-4.9h9.2zM11.3 32l4.9-4.6v9.2z"
    edge = 'stroke-width="1.2" stroke-linejoin="round"'
    return (
        "<defs>"
        + gradient("tile", top, bottom)
        + gradient("pad", "#ffffff", "#e9ebef")
        + gradient("well", "#c9341f", tile)
        + gradient("bar", "#0029c4", "#1f55ff")
        + "</defs>"
        # Tile: a darker rim below, the face above it.
        + f'<rect width="64" height="64" rx="15" fill="#c93a25"/>'
        + f'<rect width="64" height="62.6" rx="15" fill="url(#pb-tile)"/>'
        + f'<rect x="0.5" y="0.5" width="63" height="61.6" rx="14.5" fill="none" stroke="#ffffff" stroke-opacity="0.25"/>'
        # Cross: two soft shadows, its side wall, then the top face.
        + f'<path d="{CROSS}" fill="#7a1a0a" fill-opacity="0.14" transform="translate(0 4)"/>'
        + f'<path d="{CROSS}" fill="#7a1a0a" fill-opacity="0.2" transform="translate(0 2.6)"/>'
        + f'<path d="{CROSS}" fill="#c3c7d0" transform="translate(0 1.4)"/>'
        + f'<path d="{CROSS}" fill="url(#pb-pad)" stroke="#ffffff" stroke-width="0.5"/>'
        # Arrows and bar are pressed into the pad.
        + f'<path d="{arrows}" fill="url(#pb-well)" stroke="url(#pb-well)" {edge}/>'
        + f'<rect x="23.5" y="28" width="29" height="8.4" rx="4.2" fill="#c3c7d0"/>'
        + f'<rect x="24" y="28.6" width="28" height="7.4" rx="3.7" fill="url(#pb-bar)"/>'
        + f'<rect x="26.5" y="34" width="23" height="1" rx="0.5" fill="#ffffff" fill-opacity="0.35"/>'
    )


def svg(body, box="0 0 64 64", style=""):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">{style}{body}</svg>\n'


root = Path(__file__).resolve().parent.parent
dark = mark(ORANGE_DARK, "#ff7e66", "#f4533a")
files = {
    "apps/docs/public/logo.svg": svg(mark(ORANGE)),
    "apps/docs/public/icon.svg": svg(mark(ORANGE)),
    "apps/docs/public/icon-dark.svg": svg(dark),
    "apps/docs/public/favicon.svg": svg(mark(ORANGE)),
    # macOS icons keep a margin around the tile.
    "Support/AppIcon.svg": svg(mark(ORANGE), box="-7.7 -7.7 79.4 79.4"),
}
for name, content in files.items():
    (root / name).write_text(content)
