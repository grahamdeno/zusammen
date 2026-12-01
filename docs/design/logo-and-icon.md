# Logo and app icon

**Decided November 30, 2026:** use Claude's three nested bowls icon, as approved in PR #1 (`docs/design-system/README.md` on `docs/stage0-setup`). Don't design another one here. The 1024 PNG for the asset catalog is exported from the Claude canvas master ("Zusammen logo and app icon", boards "Zusammen icon, 1024 master" and "Zusammen lockups and colors") when the app target exists.

Until that export is in the asset catalog, a generated placeholder is fine (a flat pine square with a cream "Z"), named `AppIcon` so the swap is a file change only and marked `// Placeholder: final icon pending`. Replace it before the first TestFlight build if the master is ready; otherwise before release (open question 15).

## App icon (approved 2026-11-30 in PR #1)

Three bowls nested inside each other (grandparent, parent, child), with three lines of heat fading as they rise, on pine green.

- Canvas 1024 by 1024, full bleed, no rounded corners (iOS applies the mask).
- Background: Pine `#23402F`.
- Bowls: half circles centered at (512, 500) with radii 300, 205 and 110; stroke 66 with round caps. Outer Cream `#F5EFE4`, middle Gold `#D9A441`, inner Ember `#E0664F`.
- Heat: three lines at x 448, 512 and 576, rising from y 412; stroke 36 with round caps; Cream fading from full strength (bottom) through 85% (40% up) to transparent at y 200. The middle line is taller.
- Must stay legible at 29 by 29 points (Settings). Stroke weights were raised for that; don't thin them.

## Mark without background (for lockups)

| Version | Outer bowl | Middle bowl | Inner bowl | Heat | Use on |
|---|---|---|---|---|---|
| Dark | Cream `#F5EFE4` | Gold `#D9A441` | Ember `#E0664F` | Cream, fading | Pine or dark grounds |
| Light | Pine `#23402F` | Deep gold `#A8741F` | Hearth `#A3322A` | Pine, fading | Cream or white grounds |
| One color | Pine | Pine | Pine | Pine, fading | Small print, footers |

## Lockups

PR #1's lockup spec, now with the chosen display face (see [pine-cream-gold-direction.md](pine-cream-gold-direction.md)):

- **Horizontal:** mark at about 1.5 times the cap height, then "Zusammen" in Bricolage Grotesque Bold (800), tracking -2 at display sizes. Scale the type with custom font metrics when the lockup appears in the app.
- **Stacked:** mark above, name below, centered.
- Clear space around any lockup: at least the height of the inner bowl.
- Never stretch, recolor outside the table above, add effects, or place the light mark on pine.

Background on the name for any designer: *Zusammen* is German for "together." The app is about generations of one family passing down recipes and cooking each other's dishes side by side, even from far away.
