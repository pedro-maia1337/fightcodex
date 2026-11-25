---
name: FightCodex
description: The game's own pixel art and HUD grammar, worn as a web page.
colors:
  noite: "#031c3a"
  noite-2: "#0c2844"
  tinta: "#07020d"
  ouro: "#ffd54f"
  ouro-claro: "#ffe27a"
  ouro-escuro: "#b88a12"
  runa: "#35e0f0"
  runa-clara: "#9cf6ff"
  por-do-sol: "#fbb363"
  pedra: "#ab95b6"
  papel: "#e6eef8"
  papel-2: "#a9b8cf"
  branco: "#ffffff"
typography:
  display:
    fontFamily: "FightCodex Pixel, ui-monospace, monospace"
    fontSize: "clamp(2.4rem, 6.6vw, 6rem)"
    fontWeight: 400
    lineHeight: 1.12
    letterSpacing: "0em"
  headline:
    fontFamily: "FightCodex Pixel, ui-monospace, monospace"
    fontSize: "clamp(1.5rem, 4.2vw, 3.5rem)"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0em"
  title:
    fontFamily: "FightCodex Pixel, ui-monospace, monospace"
    fontSize: "clamp(1rem, 2.2vw, 1.6rem)"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0em"
  body:
    fontFamily: "Atkinson Hyperlegible Next, ui-sans-serif, system-ui, sans-serif"
    fontSize: "1.125rem"
    fontWeight: 400
    lineHeight: 1.6
  label:
    fontFamily: "FightCodex Pixel, ui-monospace, monospace"
    fontSize: "0.75rem"
    fontWeight: 400
    lineHeight: 1.35
    letterSpacing: "0em"
  code:
    fontFamily: "Atkinson Hyperlegible Mono, ui-monospace, monospace"
    fontSize: "clamp(0.95rem, 1.3vw, 1.1rem)"
    fontWeight: 400
    lineHeight: 1.65
rounded:
  none: "0px"
spacing:
  gutter: "clamp(1.25rem, 5vw, 5rem)"
  section-y: "clamp(5rem, 11vw, 8rem)"
  stack: "1.5rem"
  content-max: "88rem"
  prose-max: "62ch"
components:
  button-primary:
    backgroundColor: "{colors.ouro}"
    textColor: "{colors.tinta}"
    typography: "{typography.label}"
    rounded: "{rounded.none}"
    padding: "1.15em 1.6em 1.05em 1.3em"
  button-primary-hover:
    backgroundColor: "{colors.ouro-claro}"
    textColor: "{colors.tinta}"
  keycap:
    backgroundColor: "{colors.noite-2}"
    textColor: "{colors.papel}"
    rounded: "{rounded.none}"
    height: "2.6em"
    padding: "0 0.7em"
  tab-option:
    backgroundColor: "transparent"
    textColor: "{colors.papel-2}"
    rounded: "{rounded.none}"
    padding: "0.8rem 0.6rem"
  tab-option-selected:
    textColor: "{colors.branco}"
  sound-toggle:
    backgroundColor: "{colors.tinta}"
    textColor: "{colors.papel}"
    rounded: "{rounded.none}"
    padding: "0.75rem 0.9rem"
  sound-toggle-on:
    textColor: "{colors.ouro}"
---

# Design System: FightCodex

## Overview

**Creative North Star: "The Game Booting Up"**

The page is not about the game; it is dressed in the game. Every surface borrows from FightCodex's own interface: the night sky of the main menu as ground, the gold of the HUD as the one thing to press, the cyan of the code runes for anything that is a program, the game's 9-slice panel as the frame for text that the game itself would put in a panel, and the menu's blinking "›" as the selection mark. Imagery is real game art or frames rendered by the game's own engine, shown pixelated at full bleed; type sits over it the way a boss-intro title card sits over a fight.

Density is cinematic rather than informational: scenes take a full viewport, a pixel headline and one or two paragraphs of plain prose ride on a scrim at the edge, and the art carries the rest. Motion speaks the game's dialect: stepped reveals, typewriter text, sprite-sheet loops, parallax layers and a pinned horizontal walk through the biomes. Everything has a still, visible default and works with reduced motion.

The system rejects rounded, soft, product-UI chrome. Corners are square, chamfered or pixel-stepped; depth is stepped and hard-edged; no generic icon set or stock imagery stands in for game art.

**Key Characteristics:**
- Night-navy and near-black ground; gold reserved for the single action; cyan for code and selection.
- FightCodex Pixel for display and labels, Atkinson Hyperlegible Next for every sentence, Atkinson Hyperlegible Mono only for real program text.
- The game's 9-slice panel and avatar frames as the only decorative containers.
- Square geometry everywhere; the primary action alone is chamfered.
- Stepped, game-native motion with still defaults.

## Colors

A dark game-night palette: two navies and an ink black for ground, one warm gold for action, one cool cyan for code, and the biome hues kept as accents that echo the art.

### Primary
- **HUD Gold** (ouro): the primary action and nothing else that competes with it: the "› Baixar a demo" fill, the hero's title-card rule, the text-selection highlight, the sound toggle when on, the achievement toast's label, and the action cursor's fill.
- **Bright HUD Gold** (ouro-claro): hover and focus fill of the primary action only.
- **Burnished Gold** (ouro-escuro): the bottom bevel under gold fills (the action's inset lip, the title-card rule's stepped shadow).

### Secondary
- **Code Rune Cyan** (runa): anything that is code or selection: focus outlines, selected tab and hero-option borders, the "›" on a selected item, keycap borders, the biome progress segments, the scrollbar thumb, small pixel labels naming a subject, portrait borders, the dashed and dotted connector lines.
- **Pale Rune** (runa-clara): program text itself, in the Terminal panel and the console, and the Memória readout; also the subject line under each teacher.

### Tertiary
- **Sunset Amber** (por-do-sol): a biome accent; the place label tone for the warm-lit phases (Lista Encadeada, Grafos).
- **Temple Stone** (pedra): a biome accent; the place label tone for the temple-city phase (Lógica de Programação). Árvore Binária uses Panel Paper Dim (papel-2); cyan never labels a place (Rune Rule).

### Neutral
- **Menu Night** (noite): the main-menu sky; ground for the campus scenes, the Terminal video's backdrop, the midpoint of section gradients.
- **Raised Night** (noite-2): the one surface step above the ground: keycap fill, quiet 2px borders on tabs and toggles, the HUD bar's empty segments, floor lines and the footer rule.
- **HUD Ink** (tinta): the deepest ground (html, body, most sections), all scrims (as `rgb(7 2 13 / 0.45 to 0.92)`), stepped text shadows, and the text color on gold.
- **Panel Paper** (papel): default body text, the text color the game uses inside its panels.
- **Dim Paper** (papel-2): secondary prose, intros, footers, platform lines, inactive tabs.
- **White** (branco): headlines, names and emphasized `strong` runs in prose; the top text tier.

### Named Rules
**The One Gold Rule.** Gold fills belong to the download action. Anything else gold is a small HUD signal (selection, on-state, toast label), never a second button or a decorative fill.

**The Rune Rule.** Cyan means code or "this is selected / focused". Program text is Pale Rune; frames, borders and focus rings are Code Rune Cyan. Cyan is not a general accent.

**The Art-Owns-Warmth Rule.** Sunset, ember and stone hues appear as surfaces only inside the game art. In the interface they shrink to a label tone that ties text to the biome it describes.

## Typography

**Display Font:** FightCodex Pixel (with ui-monospace, monospace)
**Body Font:** Atkinson Hyperlegible Next (with ui-sans-serif, system-ui, sans-serif)
**Label/Mono Font:** FightCodex Pixel for labels; Atkinson Hyperlegible Mono (with ui-monospace, monospace) for program text only

**Character:** The game's own bitmap face, always uppercase and weight 400, speaks every headline, name and label as if it were on the game's screen; a hyperlegible humanist sans carries every sentence a student actually reads. FightCodex Pixel is a renamed OFL derivative of Press Start 2P with recomposed accented capitals so pt-BR headings render correctly.

### Hierarchy
- **Display** (400, clamp(2.4rem, 6.6vw, 6rem), 1.12, uppercase): the FIGHT/CODEX wordmark only, stacked on two lines; the largest type on the page.
- **Headline** (400, clamp(1.5rem, 4.2vw, 3.5rem), 1.5, uppercase, balanced): section titles; the biome names and the closing call scale this up to about 4.5 to 4.6rem at the top end.
- **Title** (400, clamp(1rem, 2.2vw, 1.6rem), 1.5, uppercase): boss names and hero names in the selection stage (up to 2.6rem there).
- **Body** (400, 1.125rem, 1.6): all prose, capped at 62ch with pretty wrapping; lead paragraphs step up to clamp(1.1rem, 1.8vw, 1.35rem). Bold runs are 700 and White.
- **Label** (400, 0.75rem fixed, 1.35, uppercase): subject lines under names, Terminal headers, tab captions, keycaps, platform lines, the "Aula", "Chefe" and "Vencer vale" captions, the achievement label. 0.75rem (12px) is the floor: smaller pixel text fails legibility. Labels follow the thing they name; they are not placed above headings.
- **Code** (400, clamp(0.95rem, 1.3vw, 1.1rem), 1.65, pre-wrap): real program text in Pale Rune.

### Named Rules
**The Bitmap-for-Names Rule.** FightCodex Pixel never sets a sentence. Headlines, names, labels and keys only; any running text is Atkinson.

**The Real-Code Rule.** The mono face appears only where the text is a program the game actually runs (Terminal, console). It never decorates.

**The Stepped Shadow Rule.** Pixel headlines laid over art carry the menu's two-step hard shadow (0.06em and 0.12em offsets in HUD Ink), never a blur.

## Layout

Full-bleed scenes alternate with padded content bands. Scenes (hero, campus, each biome, the download close) take `100svh`, put the art behind with `object-fit: cover` and a tuned focal point, and pin the copy to one edge over a directional HUD Ink scrim that leaves the art's subject clear. Content bands use the section rhythm (`section-y` vertical, `gutter` horizontal) and cap at `content-max`, with prose at `prose-max`.

Compositions are asymmetric two-column grids (roughly 1.2 to 1.6fr against 1fr) with art allowed to bleed past the gutter by a negative margin, and text panels allowed to overlap art. Stacks inside a block use 1 to 1.5rem gaps. On desktop the biomes become a pinned horizontal walk with a segmented boss-bar progress indicator; elsewhere they stack vertically.

Responsive behavior collapses two-column grids to one column at about 900 to 960px. The hero becomes a 16:9 gameplay band with the title card below under 1100px, and 4:3 under 600px. Hover-only hints are hidden on touch (`hover: none`).

## Elevation & Depth

Depth is pixel depth: stepped, hard-edged, never blurred on interface elements. Surfaces lift by a bottom bevel (an inset shadow with no blur) or a hard offset in the darker tone, the way the game's own UI sprites are shaded. Scrims and gradients in HUD Ink separate text from art. The one soft shadow is a large drop-shadow under free-standing cut-out art (the boss sprites, the achievement medals), which seats the sprite on the page like an object, not a card.

### Shadow Vocabulary
- **Gold bevel** (`box-shadow: inset 0 -4px 0 #b88a12`): bottom lip of the primary action; compresses to 1px on press.
- **Rune bevel** (`box-shadow: inset 0 -4px 0 color-mix(in srgb, #35e0f0 30%, #07020d)`): bottom lip of keycaps; 3px variant on filled progress segments.
- **Stepped text shadow** (`text-shadow: 0.06em 0.06em 0 #07020d, 0.12em 0.12em 0 color-mix(in srgb, #07020d 55%, transparent)`): pixel headlines over art.
- **Hard offset rule** (`box-shadow: 0 4px 0 #b88a12` or `0 6px 0 #07020d`): stepped under-line for the title-card rule and the teachers' floor.
- **Sprite drop** (`filter: drop-shadow(0 12px 18px rgb(0 0 0 / 0.6))`): free-standing cut-out art only.

### Named Rules
**The No-Blur Chrome Rule.** Interface elements never cast a blurred shadow. Lift is a hard bevel or a stepped offset; blur is reserved for seating cut-out art.

## Shapes

Square by default (0px radius everywhere). The primary action is the one silhouette exception: an octagon chamfered 10px at each corner via `clip-path`, matching the game's selected-menu-item plate. Borders are flat 2px lines (3px around the gameplay screen) in Raised Night at rest and Code Rune Cyan when active. Connectors are pixel-dashed lines (12px dash, 8px gap). Framing ornament comes from game rasters only: the 9-slice panel (28px slices, drawn at 28px or a thin 18px) and the avatar frame and its selected variant. Sprites and art render with `image-rendering: pixelated`. The cursor is a 24px pixel arrow on the game's 2px grid, cyan normally and gold over actions.

## Components

### Buttons
Tactile and singular: the download action is the selected item in the game's main menu.
- **Shape:** chamfered octagon (10px corners), no radius.
- **Primary:** HUD Gold fill, HUD Ink text in FightCodex Pixel uppercase at clamp(0.8rem, 1.4vw, 1rem), padding 1.15em 1.6em 1.05em 1.3em, led by a "›" that blinks on a 1s stepped cycle. A large variant (clamp(0.95rem, 1.8vw, 1.25rem), padding 1.4em 2em 1.3em 1.6em) closes the page.
- **Hover / Focus:** fill brightens to Bright HUD Gold and the plate rises 2px over 160ms on the out-expo curve. Because the clip-path cuts outlines, focus is an inset double ring (3px HUD Ink, then 3px white) inside the bevel.
- **Active:** drops 1px and the bevel shrinks to 1px.
- **Secondary:** none. There is no second button style; secondary controls are tabs and toggles.

### Tabs / Selection (act cards, hero select)
- **Style:** transparent fill, 2px Raised Night border (or transparent for hero options), Dim Paper text.
- **Hover:** border turns cyan (hero options also slide 4px right).
- **Selected:** cyan border, a 10 to 14% cyan wash, White text and a cyan "›" prefixed to the name. Hero options swap the avatar frame raster for its selected variant.

### Keycaps
- **Style:** Raised Night fill, 2px Code Rune Cyan border, rune bevel, Panel Paper pixel glyph at 0.75rem, min 2.6em square. Used for controls in the download section and the hero's hint.

### Panels (game 9-slice)
- **Corner Style:** whatever the raster draws; no CSS radius.
- **Background:** the 9-slice fill itself.
- **Border:** 28px border-image of the game's panel (`painel-fino` at 18px for small floating notices).
- **Use:** text the game would show in a panel: the teacher dialogue, the Terminal with its Memória readout, the boss console, the achievement toast.

### Terminal
The signature component. A 9-slice panel headed by a pixel "Terminal" label with the Memória value at its right in Pale Rune; below it, the act's program in Atkinson Hyperlegible Mono, Pale Rune, typed in two characters at a time like the game's dialogue typewriter, with the full text exposed to assistive tech while typing. Beside it sits the gameplay screen: a 16:9 frame with a 3px Raised Night border and an inset 2px cyan outline, sticky on desktop.

### Navigation
There is no navigation bar. The only persistent chrome is the fixed control pair and the segmented phase progress bar. The pair is "Pausar movimento" and "Som": HUD Ink at 82%, 2px Raised Night border, cyan on hover, gold text and border when pressed, min 44px tall. It sits bottom-right on desktop and top-left on phones, where only the first word shows and the state lives in `aria-pressed`. Pausing freezes every self-running motion (videos, the Terminal re-roll, CSS sprite loops) and disables the J/C shortcuts; it starts on when the OS asks for reduced motion.

## Do's and Don'ts

### Do:
- **Do** use real game art or engine-rendered frames for every image, pixelated, and let a HUD Ink scrim (not a box) separate text from it.
- **Do** keep gold to the download action; use Code Rune Cyan for selection, focus and code.
- **Do** set headlines, names and labels in FightCodex Pixel uppercase at weight 400, with the stepped text shadow when over art.
- **Do** frame game-voiced text in the 9-slice panel and mark selection with the "›" prefix.
- **Do** give every motion a visible still default and a reduced-motion path; prefer stepped easing, typewriter text and sprite-sheet loops.

### Don't:
- **Don't** round corners; use square edges, the 10px chamfer for the action, or the game's frame rasters.
- **Don't** set sentences in the pixel face or decorate with the mono face.
- **Don't** add a second button style or a second gold fill.
- **Don't** put blurred shadows on interface elements; lift with hard bevels and stepped offsets.
- **Don't** stand in generic icons, stock or generated imagery for game art; write platform names in type until real icons exist.
