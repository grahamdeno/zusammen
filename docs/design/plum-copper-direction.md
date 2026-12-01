# Zusammen design direction: plum and copper (Grok exploration, 0.1.0)

> **Not yet the chosen design system.** Graham picked plum and copper in the Heirloom/Zusammen Grok chat. PR #1
> (Stage 0, from Opus) records a different approved brand: a three-bowls icon on pine with pine, cream, gold, ember
> and hearth red, in `docs/design-system/README.md`. The plan there says Grok's exploration is compared with the first
> pass and Graham picks. If pine wins, keep the structure here (page kinds, components, contrast rules) and re-derive
> the colors. See [../reconcile-with-stage0.md](../reconcile-with-stage0.md).

The look: a warm family kitchen at night. Deep plum pages, copper for the one thing to tap, cream pages when you're
working through a list. Photos are everyday snapshots a family would actually take: a pot on a home stove, a hand
holding a spoon, slightly imperfect light. Values live in [plum-copper-tokens.json](plum-copper-tokens.json).
Reference concepts: [mockups/](mockups/) (AI-generated, not final, see the README there).

## Principles

1. **One job per page.** Every main screen is one composed full-screen page, not a stack of boxed cards. Group with
   space, type and a hairline divider before reaching for a container.
2. **Easy enough for a grandparent, appealing enough for a teenager.** Big type and few choices, but a modern,
   confident look with full-bleed photos and vertical video.
3. **Warm, not cute.** No mascots, cartoons, emoji decoration or bubbly shapes. Not stock Apple (no default grouped
   lists as the main design, no SF Symbols-only screens). **No Liquid Glass, blur or frosted materials** anywhere;
   surfaces are solid.
4. **Nothing keeps score.** No badges, counters, streaks, likes, hearts, follower numbers or red dots.
5. **Color is never the only signal.** Every state has words or a shape as well (checkmark plus strike-through,
   icon plus label, "Step 3 of 7" in words).

## Color

| Token | Hex | Role |
|---|---|---|
| `plum900` | `#2B1828` | Main plum page background |
| `plum800` | `#3D2139` | Raised plum surface (sheets, rows on plum) |
| `plum700` | `#552E4F` | Dividers on plum; plum text or fills on cream |
| `plum500` | `#7A4A70` | Secondary plum fill on cream |
| `plum300` | `#C9A9C0` | Quiet text and icons on plum |
| `copper600` | `#9A5524` | Copper text and links on cream |
| `copper500` | `#B8693A` | Decorative copper only (rules, outlines, large icons). Never behind text |
| `copper400` | `#D2884F` | **Primary button fill**, with `plum900` text; copper text on plum |
| `copper300` | `#E6AE7E` | Highlight text on plum ("Step 3 of 7"); pressed button fill |
| `cream50` | `#FBF6EE` | Cream page background; main text on plum (`onPlum`) |
| `cream100` | `#F4EADB` | Raised cream surface |
| `cream200` | `#E9DAC4` | Dividers on cream; checked-row fill |
| `ink900` | `#24161F` | Main text on cream |
| `ink700` | `#4E3D48` | Secondary text on cream |
| `ink500` | `#6E5C67` | Tertiary text on cream (timestamps, sources) |
| `onPlumMuted` | `#D8C4D1` | Secondary text on plum |
| `error` / `errorOnPlum` | `#A3262A` / `#FF9E97` | Error text on cream / on plum, always with an icon and words |
| `success` | `#2F6B3F` | Success text on cream, always with an icon and words |
| `videoScrim` | `#2B1828` at 80% | Behind any text placed on video |

### Checked contrast pairs (WCAG 2.x, AA = 4.5:1 for body text, 3:1 for large text and UI shapes)

| Text | On | Ratio | AA |
|---|---|---|---|
| `onPlum` | `plum900` | 15.44 | Pass |
| `onPlumMuted` | `plum900` | 10.08 | Pass |
| `onPlum` / `onPlumMuted` | `plum800` | 13.23 / 8.63 | Pass |
| `plum300` | `plum900` | 7.85 | Pass |
| `copper300` | `plum900` | 8.48 | Pass |
| `copper400` | `plum900` / `plum800` | 5.83 / 5.00 | Pass |
| **`plum900`** | **`copper400` (primary button)** | **5.83** | **Pass** |
| `plum900` | `copper300` (pressed button) | 8.48 | Pass |
| `cream50` | `copper600` | 5.28 | Pass |
| `ink900` / `ink700` / `ink500` | `cream50` | 16.14 / 9.36 / 5.76 | Pass |
| `ink900` / `ink700` / `ink500` | `cream100` | 14.58 / 8.46 / 5.20 | Pass |
| `ink500` | `cream200` | 4.51 | Pass, barely: avoid for body |
| `copper600` | `cream50` / `cream100` | 5.28 / 4.77 | Pass |
| `plum700` ↔ `cream50` | either way | 10.33 | Pass |
| `cream50` | `plum500` | 6.42 | Pass |
| `error` | `cream50` | 6.81 | Pass |
| `errorOnPlum` | `plum900` | 8.38 | Pass |
| `success` | `cream50` | 5.92 | Pass |
| `cream50` | `videoScrim` over pure white video | 8.15 | Pass (at 60% opacity it drops to 4.12, so keep 80%) |

### Pairs that fail. Never use them

| Text | On | Ratio | Why it matters |
|---|---|---|---|
| `cream50` (light text) | `copper400` | **2.65** | **The known slip in the mockups.** Copper buttons get dark plum text |
| `cream50` | `copper500` | 3.81 | Fails body text; don't put text on `copper500` at all |
| `copper400` | `cream50` | 2.65 | Copper text on cream must use `copper600` |

The unit test target should include a small contrast test that recomputes every pair the app uses from the Swift
color constants, so a token change can't quietly break AA.

### Appearance

v1 ships one appearance: plum pages are already dark and cream pages are light. If the system is in Dark Mode, cream
list pages may switch to `plum800` with `onPlum` text (same contrast table applies). Increase Contrast: use `onPlum`
instead of `onPlumMuted`, `ink900` instead of `ink700`/`ink500`, and add a 1 pt `plum700`/`ink700` outline to
buttons and checkboxes.

## Where each page kind is used

| Page kind | Background | Used for |
|---|---|---|
| Plum | `plum900` | Home, Recipe, Cook, Follow along, Family cooking, Volley thread, Welcome |
| Cream | `cream50` | Shopping list, Build list, Plan, Import screens, New/Edit recipe, Pick clips to keep, Settings, Family, Invite |
| Video | full-bleed video | Record, Review take, Watch; text sits on `videoScrim` |

## Typography

- **Display serif:** proposal **Source Serif 4** (SIL Open Font License, bundled, include `OFL.txt`). Used for page
  titles, recipe names and the big step text on the Cook page. Final choice is open; any OFL serif with a warm,
  slightly old-world feel works. Don't reuse Fraunces (Held Dear) or Newsreader (Lineation), so the apps stay
  distinct.
- **Text sans:** the system font (SF Pro) for everything else. It has the best Dynamic Type and legibility support.
- **Dynamic Type is mandatory.** Use `Font.custom(_:size:relativeTo:)` for the serif and text styles for the sans.
  Every screen must work from xSmall to AX5 (accessibility extra-extra-extra large) without clipping or truncating
  step text, ingredient lines or button labels. At accessibility sizes, horizontal rows become vertical stacks
  (`ViewThatFits` or `dynamicTypeSize` checks), and buttons grow taller instead of shrinking text.
- Minimum default size 13 pt (captions), body 17 pt. Step text on the Cook page defaults to 30 pt.

| Style | Font | Default size | Scales with |
|---|---|---|---|
| pageTitle | Serif semibold | 34 | largeTitle |
| stepText | Serif regular | 30 | title |
| title | Serif semibold | 24 | title2 |
| headline | Sans semibold | 17 | headline |
| body | Sans regular | 17 | body |
| callout | Sans regular | 16 | callout |
| caption | Sans regular | 13 | footnote |
| videoCaption | Sans semibold | 20 | title3 |

## Spacing, shape and size

- 4 pt base grid: 4, 8, 12, 16, 24, 32, 48. Page side margin 20.
- Radii: button 14, photo 16, card 20, sheet 28.
- Touch targets at least 44×44 pt everywhere; main buttons 56 pt tall and full width; the record button 84 pt.
- Photos run edge to edge or nearly so; avoid small thumbnails in boxes as the main content.

## Motion

- Standard transitions 0.28 s ease-in-out; quick feedback 0.18 s.
- Motion explains, never decorates: a checked item settles into place, a saved clip slides into its step.
- **Reduce Motion:** replace every movement with a 0.2 s cross-fade. No parallax, zoom, spring or auto-advancing
  carousel. Videos still play when the person taps play; never autoplay a second video on its own when Reduce Motion
  is on. Video pages don't autoplay with sound.
- Haptics: light, and only for confirmations (item checked, clip saved, recording started/stopped).

## Components

| Component | Spec |
|---|---|
| Primary button | Full width, 56 pt min height (grows with type), `copper400` fill, **`plum900` label**, radius 14. One per screen. Pressed: `copper300` |
| Secondary button | Outline 1.5 pt `copper400` on plum (label `onPlum`) or `copper600` on cream (label `copper600`). Same size as primary |
| Text link | `copper300` on plum, `copper600` on cream, underlined when inline |
| Back link | A word ("Back", or the previous page's name) with a chevron; never chevron only |
| Family row | Round snapshot portraits (64 pt) with names under them, on plum. Tap to open that person. No counts |
| Recipe page header | Full-bleed everyday photo or the original card image, title in serif over a plum gradient that meets AA |
| Step block | "Step 3 of 7" in `copper300` words, step text in serif `stepText`, key amount or cue with an icon and words |
| Saved help strip | Step clips as large tappable stills with the person's name and a one-line label; play icon has a label |
| Checklist row | 44 pt+ square checkbox with a checkmark and the label struck through and dimmed to `ink500` when checked. Unchecking is one tap |
| Step overlay (video) | Top of the frame on `videoScrim`: "Step 3 · " in `copper300` + short step text in `onPlum`. Stored as data with the clip, rendered live, never only burned into pixels |
| Captions | Bottom third on `videoScrim`, `videoCaption` style, max two lines, follow system caption preferences |
| Record control | 84 pt ring, label "Record" / "Stop", elapsed time in words for VoiceOver |
| Status note | For "Uncle Ray is cooking chili, step 3 of 6": photo, words, one button ("Follow along"). No timers |
| Empty state | One sentence of what to do next and one button. No illustrations of mascots |
| Confirm sheet | Plain question, the consequence in one line, two clearly worded buttons ("Remove from the family" / "Keep it") |

## Logo and icon

Not decided. PR #1 records an approved icon (three nested bowls on pine). See [logo-and-icon.md](logo-and-icon.md).
