# Logo and app icon: not decided

The Zusammen logo and app icon are being designed separately. Three rounds of concept sketches were rejected, so
there is no direction to follow yet. **Don't design or commit a final icon or logo** in this repo until Graham picks
one.

## Placeholder until then

- **App icon:** a flat `plum900` (#2B1828) square with a single serif "Z" in `copper300` (#E6AE7E), centered, about
  55% of the icon height. Generate it with a small script (as grahamdeno/lineation does with `scripts/make_icon.py`)
  so it's easy to replace. Name the asset `AppIcon` so swapping in the real icon is a file change only.
- **Wordmark in the app:** the word "Zusammen" set in the display serif (`pageTitle` style), `onPlum` on plum pages.
  No custom lettering.
- Keep both clearly marked as placeholders in code comments (`// Placeholder: final icon pending`).

## Background for whoever designs it

*Zusammen* is German for "together." The app is about generations of one family (grandparents, parents, kids, aunts
and uncles) passing down recipes and cooking each other's dishes side by side, even from far away. The palette is
deep plum and copper with cream. Avoid copying any other company's branding or marks.

## When the real one arrives

Add the 1024×1024 master to `App/Zusammen/Assets.xcassets/AppIcon.appiconset/`, keep the source file outside the app
target (for example `design/icon/`), check it at 29, 40, 60 and 1024 pt, and update this file with the decision.
