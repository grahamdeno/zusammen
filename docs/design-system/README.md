# Zusammen design system (version 0.1, 2026-11-30; type decided 2026-11-30)

First version, written at the end of Stage 0. It records the brand Graham approved (the app icon and palette) and the display type he confirmed later the same day (Bricolage Grotesque). Spacing and components below are still proposals. Screen layout and checked contrast pairs live in [docs/design/pine-cream-gold-direction.md](../design/pine-cream-gold-direction.md) and [docs/design/pine-cream-gold-tokens.json](../design/pine-cream-gold-tokens.json) (build package); use those for colors in the app, not a second palette. Anything still marked **proposed** changes only with Graham's approval.

Source of the brand: the Claude design canvas "Zusammen logo and app icon" (boards "Zusammen icon, 1024 master" and "Zusammen lockups and colors").

## Revision, 2026-12-03 (Graham chose plum)

The earth palette (pine, cream, gold, ember, hearth) is retired. The app is now **white, near-black and one accent: plum**. Every screen has one accent color; nothing else is colored.

| Token | Light | Dark (plum) | Dark (charcoal) | Role |
|---|---|---|---|---|
| ground | `#FFFFFF` | `#1C1320` | `#121214` | Screen background |
| card | `#F7F5F8` | `#2A1D30` | `#1E1E21` | Cards |
| field | `#F1EEF2` | `#35263C` | `#2A2A2E` | Text fields, the current step |
| line | `#E6E1E8` | `#45344C` | `#38383D` | Hairlines |
| text | `#1A1220` | `#F5EEF3` | `#F5EEF3` | Main text |
| secondary | `#5F5566` | `#BFB2C4` | `#BFB2C4` | Secondary text |
| plum | `#6B2E6F` | `#D7A6DB` as text | same | The accent: buttons (white text), links, selection |
| warning | `#B4351F` | `#F29482` | same | Destructive actions and problems only |

- Corners: 12 for small cards, fields and controls; 14 for large cards; 16 at most. Buttons stay capsules.
- Dark mode: Match iPhone, Light or Dark in settings; the dark color is Plum (default) or Charcoal.
- App icon (Graham, 2026-12-03): the same nested bowls and heat with one gold inner bowl (`#D9A441`). Light: plum bowls on lilac `#F3E8F4`. Dark (iOS dark icon): white bowls on deep plum `#4E1F52`. `scripts/make_icon.py out.png light|dark`.
- Gold appears only in the icon and the in-app mark, never in the interface.
- No per-recipe tints on cards for now (the "color from the photo" idea made screens feel scattered).

The sections below describe the retired earth palette and are kept for history.

## Brand (approved 2026-11-30, palette retired 2026-12-03)

### App icon

Three bowls nested inside each other (grandparent, parent, child), with three lines of heat fading as they rise, on pine green.

- Canvas 1024 by 1024, full bleed, no rounded corners (iOS applies the mask).
- Background: Pine `#23402F`.
- Bowls: half circles centered at (512, 500) with radii 300, 205 and 110; stroke 66 with round caps. Outer Cream `#F5EFE4`, middle Gold `#D9A441`, inner Ember `#E0664F`.
- Heat: three lines at x 448, 512 and 576, rising from y 412; stroke 36 with round caps; Cream fading from full strength (bottom) through 85% (40% up) to transparent at y 200. The middle line is taller.
- Must stay legible at 29 by 29 points (Settings). Stroke weights were raised for that; don't thin them.
- The 1024 PNG for the asset catalog is exported from the canvas master when the app target exists (Sonnet).

### Mark without background (for lockups)

| Version | Outer bowl | Middle bowl | Inner bowl | Heat | Use on |
|---|---|---|---|---|---|
| Dark | Cream `#F5EFE4` | Gold `#D9A441` | Ember `#E0664F` | Cream, fading | Pine or dark grounds |
| Light | Pine `#23402F` | Deep gold `#A8741F` | Hearth `#A3322A` | Pine, fading | Cream or white grounds |
| One color | Pine | Pine | Pine | Pine, fading | Small print, footers |

### Lockups

- **Horizontal:** mark at about 1.5 times the cap height, then "Zusammen" in Bricolage Grotesque Bold, tracking -2 at display sizes.
- **Stacked:** mark above, name below, centered.
- Clear space around any lockup: at least the height of the inner bowl.
- Never stretch, recolor outside the table above, add effects, or place the light mark on pine.

### Palette

| Token | Hex | Role |
|---|---|---|
| `pine` | `#23402F` | Brand ground, primary text on light, icon background |
| `cream` | `#F5EFE4` | Light ground, text on pine |
| `gold` | `#D9A441` | Accent on dark grounds only (fails contrast as text on light) |
| `gold-deep` | `#A8741F` | Gold on light grounds (graphics only, not body text) |
| `ember` | `#E0664F` | Accent on dark grounds |
| `hearth` | `#A3322A` | Primary action color on light grounds (white text passes AA) |

## Type (decided 2026-11-30)

- **Display and headings:** Bricolage Grotesque (Google Fonts, SIL Open Font License), weights 500, 700, 800. Bundled in the app, not loaded from the network (privacy guard). Scale with custom font metrics (`UIFontMetrics` and `Font.custom(_:size:relativeTo:)`) so headings track Dynamic Type.
- **Body and interface:** the system font (SF Pro) at Dynamic Type sizes, so text grows with the user's setting.
- Every text style maps to a Dynamic Type style; nothing is a fixed point size in the app. The type scale is in [docs/design/pine-cream-gold-direction.md](../design/pine-cream-gold-direction.md).

## Spacing, radius, motion (proposed)

- Spacing scale: 4, 8, 12, 16, 20, 24, 32, 48.
- Radius: 12 (fields, small buttons), 16 (cards), 20 (large cards), full for avatars.
- Touch targets: at least 44 by 44 points.
- Motion: 200 to 300 ms ease-out for screen changes; with Reduce Motion on, cross-fades only. Video swipes follow the system scroll physics.

## Appearance

Light and dark (2026-12-03). Grounds, cards, text and hairlines have dark versions (warm near-black ground, lighter text). Brand colors used as text (pine, hearth, deep gold) get lighter versions in the dark so they stay readable; the same colors used as fills behind white text (`pineFill`, `hearthFill`) never change. Gold buttons carry fixed pine text. Videos stay on black in both.

## Rules (one line each, for CLAUDE.md)

- Actions are words. Icon-only is allowed only for the standard system set (back, close, more, search, share, cart,
  switch camera, play, pause, previous, next), always with a VoiceOver label; main actions may pair a symbol with the
  word (Graham, 2026-12-11). Every gesture also has a button and a VoiceOver action.
- Record red (#D93A2B) is the one exception to "red only for warnings" (Graham, 2026-12-11).
- One dark mode, plum. No Simple mode; home stays calm by default (Graham, 2026-12-11).
- Color is never the only signal (answered, waiting, and later Kept close, each have a word or symbol).
- Videos always offer captions; recording screens say who will see the video.
- No streaks, guilt counters, likes or follower counts.
- No black anywhere except behind full-screen video.

## Components

None approved yet. Added here in the same PR that first uses each one, with states, sizes and VoiceOver label.
