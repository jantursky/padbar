# Padbar design

A compact developer-tool look: white document-like surfaces, 1 px hairline
borders, pill controls, one saturated blue and almost no elevation.

## Colour
| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| canvas | `#ffffff` | `#05061b` | page and popover background |
| surface | `#ffffff` | `#0f1024` | cards |
| ink | `#141414` | `#f4f4f6` | headings and body text |
| muted | `#656565` | `#a5a6b5` | secondary text and icons |
| hairline | `#e5e7eb` | `#26283f` | borders and dividers |
| iris | `#0036ff` | `#2f5bff` | primary button fill, active indicator |
| cyan | `#0093ff` | `#41adff` | badges, links, short status labels. Never a button fill |
| wash | `#e1ecff` | `#16204a` | icon containers, highlight cards |

Dark values are derived; the light ones and the hero are the base.

The docs home has a dark hero: a gradient from white at the top through
`#80bfef`, `#1046e9` and `#061db6` to `#0f071d`. Never inverted, never mixed
with the light zone inside one section.

## Type
- Headings (24 px and up): Inter Tight 500, tracking -0.01em, -0.015em at 74 px.
- Body and controls: Inter 400, 500 for emphasis, 600 for buttons and nav. 18 px at most.
- Eyebrows and code: Geist Mono. Eyebrows are uppercase with +0.03em tracking.
- Web scale: 10, 12, 14, 16, 18, 24, 36, 48, 64, 74 px.
- The Mac app uses the system font.

Fonts come from `@fontsource/inter-tight`, `@fontsource/inter` and
`@fontsource/geist-mono`, all under the SIL Open Font License.

## Shape and space
- 4 px base unit, 8 px between elements, 24 px card padding, 64 px between sections.
- Radius: buttons and tags fully round, cards 14 to 24 px, inputs and small items 6 px.
- Card shadow: `0 0 0 1px rgba(0,0,0,.04)` at most. Borders do the work.
- Content width 1200 px.

## Buttons
- Primary: filled iris, white label, pill, padding 10 by 20.
- Secondary: transparent, 1 px ink border (hairline inside dense controls), pill.

## Mac app
The app follows macOS rather than the web pages: glass surfaces, system light
and dark appearance, system font.

- Controls are Liquid Glass on macOS 26 and later, a translucent material with a
  thin light edge before that. No raised gradients or heavy shadows.
- Iris tints the glass of the primary action only (OK, Send, Pair).
- App tiles are tinted glass with a monogram, a stable colour per name.
- The remote has two inputs: Buttons (round pad) and Touch (swipe surface).

## Do not
- Add a second saturated colour to the interface.
- Use weight 700 for headings, heavy drop shadows or square corners on controls.

## Logo
Colours come from the Swift ecosystem: `#f05138` (dark mode `#ff6a4d`). They
appear in the mark only; the interface accent stays iris.

The mark is a white D-pad on an orange rounded square. Three arms carry a
pressed-in arrow, the right arm carries an iris bar in a shallow groove. The
colour mark is three-dimensional; the menu bar glyph is the same cross in one
colour with the arrows and bar cut out.

`Support/AppIcon.png` is the approved artwork and the source of the app icon.
`design/icon-shapes.svg` holds its shapes; `scripts/icons.py` turns them into the
web SVGs and the banner mark, and `scripts/icons.swift` renders the icns.
