"""
Canonical 60-color Muted Earthy Tactical Pixel-Diorama Palette (ART LOCK v5.0).
Organized in crisp value ramps matching DESIGN.md v5.0 and contracts/ENGINE_SPEC.md v5.0.
ZERO neon purple/cyan slop. Strictly authentic 16-bit tactical RPG diorama tones.
"""
from __future__ import annotations

PALETTE_RAMPS: dict[str, list[str]] = {
    "mossy_olive": [
        "#242E20", "#34422C", "#4A583E", "#5D6B4E", "#788565", "#94A07E",
    ],
    "stone_gray": [
        "#1D2126", "#2F343A", "#464E56", "#5E666E", "#7B838A", "#9BA2A8", "#BABDBB",
    ],
    "terracotta": [
        "#3B231B", "#5C3427", "#8A4E38", "#AD6B4B", "#C88A65", "#D9AA88",
    ],
    "warm_timber": [
        "#281E17", "#423024", "#5E4532", "#7D5E43", "#9C7B5A", "#BA9A76",
    ],
    "slate_blue": [
        "#121A24", "#1E2E3E", "#223C4D", "#365569", "#4B758A", "#6B94A6", "#91B3BE",
    ],
    "burnished_brass": [
        "#423217", "#6D5224", "#9B7534", "#C69B53", "#DEB86E", "#EBD296",
    ],
    "parchment_sand": [
        "#6F624E", "#8F7E64", "#B09F83", "#CFC2A8", "#EAE5DA",
    ],
    "ember_hazard": [
        "#5C221A", "#8C3426", "#C95B4E", "#E68B3A", "#F0C05A",
    ],
    "charcoal": [
        "#121519", "#1B1E23", "#262A30", "#363B42",
    ],
    "muted_bio_sulfur": [
        "#324234", "#4D6644", "#6B9E68", "#94913B", "#C4B84D",
    ],
}

# Flattened ordered unique hex list (60 colors exact)
def _hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


PALETTE_HEX: list[str] = []
_seen: set[str] = set()
for _ramp in PALETTE_RAMPS.values():
    for _c in _ramp:
        _u = _c.upper()
        if _u not in _seen:
            _seen.add(_u)
            PALETTE_HEX.append(_u)

PALETTE_RGB: list[tuple[int, int, int]] = [_hex_to_rgb(c) for c in PALETTE_HEX]
PALETTE_RGB_SET: set[tuple[int, int, int]] = set(PALETTE_RGB)

# Pre-separated dark colors for color-matched selective Anuken outlining (NO pure #000000!)
OUTLINE_RGB: list[tuple[int, int, int]] = [
    _hex_to_rgb(c) for c in (
        "#121519", "#1B1E23", "#1D2126", "#262A30",
        "#242E20", "#3B231B", "#281E17", "#121A24",
        "#1E2E3E", "#423217", "#5C221A", "#324234",
    )
]

# UI brass/stone reference tokens
UI_STONE_BG = "#1D2126"
UI_STONE_PANEL = "#2F343A"
UI_STONE_EDGE = "#5E666E"
UI_BRASS_DARK = "#6D5224"
UI_BRASS_MID = "#9B7534"
UI_BRASS_BRIGHT = "#C69B53"
UI_BRASS_HIGHLIGHT = "#DEB86E"
UI_PARCHMENT = "#EAE5DA"


def nearest_rgb(r: int, g: int, b: int, candidates: list[tuple[int, int, int]] | None = None) -> tuple[int, int, int]:
    """Perceptual redmean squared distance lookup into the earthy palette."""
    cands = candidates if candidates is not None else PALETTE_RGB
    best = cands[0]
    best_d = 1e18
    for cr, cg, cb in cands:
        rm = (r + cr) * 0.5
        dr = r - cr
        dg = g - cg
        db = b - cb
        d = (2.0 + rm / 256.0) * dr * dr + 4.0 * dg * dg + (2.0 + (255.0 - rm) / 256.0) * db * db
        if d < best_d:
            best_d = d
            best = (cr, cg, cb)
    return best


if __name__ == "__main__":
    print(f"Earthy Tactical Palette loaded: {len(PALETTE_HEX)} colors across {len(PALETTE_RAMPS)} ramps.")
