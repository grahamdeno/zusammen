# Zusammen design direction: pine, cream and gold (0.2.0)

Decided November 30, 2026, when Graham mixed the two plans: 1.0 uses Claude's pine / cream / gold palette (with ember and hearth red accents) and the three nested bowls icon, both as recorded in PR #1's `docs/design-system/README.md`. This file keeps the page kinds, components and contrast rules from the Grok exploration, re-derived onto those exact brand colors.

The look: a warm family kitchen. Pine pages for browsing and cooking, cream pages when you're working through a list, gold for the one thing to tap on pine, hearth red for the one thing to tap on cream. Photos are everyday snapshots a family would actually take: a pot on a home stove, a hand holding a spoon, slightly imperfect light. Values live in [pine-cream-gold-tokens.json](pine-cream-gold-tokens.json). Reference concepts: [mockups/](mockups/) (AI-generated, not final; they were made in plum and copper and show layout only).

## Principles

1. **One job per page.** Every main screen is one composed full-screen page, not a stack of boxed cards. Group with
   space, type and a hairline divider before reaching for a container.
2. **Easy enough for a grandparent, appealing enough for a teenager.** Big type and few choices, but a modern,
   confident look with full-bleed photos and vertical video.
3. **Warm, not cute.** No mascots, cartoons, emoji decoration or bubbly shapes. Not stock Apple (no default grouped
   lists as the main design, no SF Symbols-only screens). **No Liquid Glass, blur or frosted materials** anywhere;
   surfaces are solid. **No black anywhere except behind full-screen video** (PR #1).
4. **Nothing keeps score.** No badges, counters, streaks, likes, hearts, follower numbers or red dots.
5. **Color is never the only signal.** Every state has words or a shape as well (checkmark plus strike-through,
   icon plus label, "Step 3 of 7" in words).

## Color

Brand tokens are the exact PR #1 values. Supporting surfaces and muted text are mixes of pine and cream only.

| Token | Hex | Source | Role |
|---|---|---|---|
| `pine` | `#23402F` | PR #1 | Brand ground, icon background, primary text on cream, label on gold buttons |
| `cream` / `onPine` | `#F5EFE4` | PR #1 | Light ground; main text on pine |
| `gold` | `#D9A441` | PR #1 | Accent and primary button fill on pine only. Never as text on cream |
| `goldDeep` | `#A8741F` | PR #1 (`gold-deep`) | Gold graphics on cream only, not body text |
| `ember` | `#E0664F` | PR #1 | Accent on pine (inner bowl, heat, error icon). Not body text |
| `hearth` | `#A3322A` | PR #1 | Primary action fill on cream; links and error text on cream |
| `white` / `onHearth` | `#FFFFFF` | PR #1 (hearth button label) | Text on hearth buttons only |
| `pineRaised` | `#344E3D` | pine + 8% cream | Raised pine surface. Gold text is not AA here; use cream |
| `creamRaised` | `#E4E1D6` | cream + 8% pine | Raised cream surface |
| `creamLine` | `#DCDACE` | cream + 12% pine | Dividers on cream; checked-row fill |
| `onPineMuted` | `#C3C5B9` | cream + 24% pine | Secondary text on pine and pineRaised |
| `onCreamMuted` | `#455C4C` | pine + 16% cream | Secondary text on cream |
| `onCreamQuiet` | `#4D6353` | pine + 20% cream | Tertiary text on cream (timestamps, sources) |
| `videoScrim` | `#23402F` at 80% | pine | Behind any text placed on video |

### Checked contrast pairs (WCAG 2.x, AA = 4.5:1 for body text, 3:1 for large text and UI shapes)

| Text | On | Ratio | AA |
|---|---|---|---|
| `onPine` | `pine` | 9.94 | Pass |
| `onPineMuted` | `pine` | 6.51 | Pass |
| `gold` | `pine` | 5.06 | Pass |
| `white` | `pine` | 11.38 | Pass |
| `onPine` / `onPineMuted` | `pineRaised` | 7.97 / 5.21 | Pass |
| **`pine`** | **`gold` (primary button on pine)** | **5.06** | **Pass** |
| **`white`** | **`hearth` (primary button on cream)** | **6.89** | **Pass** |
| `cream` | `hearth` | 6.02 | Pass |
| `pine` / `onCreamMuted` / `onCreamQuiet` | `cream` | 9.94 / 6.35 / 5.69 | Pass |
| `hearth` | `cream` | 6.02 | Pass |
| `pine` / `onCreamMuted` / `onCreamQuiet` | `creamRaised` | 8.69 / 5.55 / 4.97 | Pass |
| `hearth` | `creamRaised` | 5.26 | Pass |
| `pine` / `onCreamMuted` / `onCreamQuiet` | `creamLine` | 8.11 / 5.18 / 4.64 | Pass (`onCreamQuiet` barely: avoid for body) |
| `hearth` | `creamLine` | 4.91 | Pass |
| `cream` | `videoScrim` over pure white video | 5.43 | Pass (at 70% opacity it drops to 4.07, so keep 80%) |

### Pairs that fail. Never use them

| Text | On | Ratio | Why it matters |
|---|---|---|---|
| `gold` | `cream` | **1.97** | Gold text on light must be `hearth` (or `goldDeep` for graphics only) |
| `cream` or `white` | `gold` | **1.97 / 2.25** | Gold buttons get `pine` text, never light text |
| `gold` | `pineRaised` | 4.05 | Fails body text; gold text only on `pine` |
| `goldDeep` | `cream` | 3.54 | Large-text / graphics only, not body text |
| `ember` | `pine` | 3.35 | Accent and large UI only, not body text |
| `ember` or `cream` | `cream` / `ember` | **2.97** | Never ember text on cream; never text on ember |
| `pine` | `hearth` | **1.65** | Hearth buttons get `white` text, never pine |

The unit test target should include a small contrast test that recomputes every pair the app uses from the Swift
color constants, so a token change can't quietly break AA.

### Appearance

v1 ships one appearance: pine pages are already dark and cream pages are light. If the system is in Dark Mode, cream
list pages may switch to `pineRaised` with `onPine` text (same contrast table applies). Increase Contrast: use `onPine`
instead of `onPineMuted`, `pine` instead of `onCreamMuted`/`onCreamQuiet`, and add a 1 pt `pine`/`cream` outline to
buttons and checkboxes.

## Where each page kind is used

| Page kind | Background | Used for |
|---|---|---|
| Pine | `pine` | Home, Recipe, Cook, Follow along, Family cooking, Volley thread, Welcome |
| Cream | `cream` | Shopping list, Build list, Plan, Import screens, New/Edit recipe, Pick clips to keep, Settings, Family, Invite |
| Video | full-bleed video | Record, Review take, Watch; text sits on `videoScrim` |

## Typography

- **Display and headings:** **Bricolage Grotesque** (Google Fonts, SIL Open Font License; bundled, including `OFL.txt`, not loaded from the network). Weights 500, 700 and 800. Used for page titles, recipe names, lockups and the big step text on the Cook page. Don't reuse Fraunces (Held Dear) or Newsreader (Lineation), so the apps stay distinct.
- **Body and interface:** the system font (SF Pro) for everything else. It has the best Dynamic Type and legibility support.
- **Dynamic Type is mandatory.** Scale Bricolage Grotesque with custom font metrics (`UIFontMetrics` and
  `Font.custom(_:size:relativeTo:)`) so every heading style tracks its Dynamic Type style. Use text styles for SF Pro.
  Every screen must work from xSmall to AX5 (accessibility extra-extra-extra large) without clipping or truncating
  step text, ingredient lines or button labels. At accessibility sizes, horizontal rows become vertical stacks
  (`ViewThatFits` or `dynamicTypeSize` checks), and buttons grow taller instead of shrinking text.
- Minimum default size 13 pt (captions), body 17 pt. Step text on the Cook page defaults to 30 pt.

| Style | Font | Default size | Scales with |
|---|---|---|---|
| pageTitle | Bricolage Grotesque 700 | 34 | largeTitle |
| stepText | Bricolage Grotesque 500 | 30 | title |
| title | Bricolage Grotesque 700 | 24 | title2 |
| headline | SF Pro semibold | 17 | headline |
| body | SF Pro regular | 17 | body |
| callout | SF Pro regular | 16 | callout |
| caption | SF Pro regular | 13 | footnote |
| videoCaption | SF Pro semibold | 20 | title3 |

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
| Primary button on pine | Full width, 56 pt min height (grows with type), `gold` fill, **`pine` label**, radius 14. One per screen |
| Primary button on cream | Same size, `hearth` fill, **`white` label** |
| Secondary button | Outline 1.5 pt `gold` on pine (label `onPine`) or `hearth` on cream (label `hearth`). Same size as primary |
| Text link | `gold` on pine, `hearth` on cream, underlined when inline |
| Back link | A word ("Back", or the previous page's name) with a chevron; never chevron only |
| Family row | Round snapshot portraits (64 pt) with names under them, on pine. Tap to open that person. No counts |
| Recipe page header | Full-bleed everyday photo or the original card image, title in Bricolage Grotesque over a pine gradient that meets AA |
| Step block | "Step 3 of 7" in `gold` words, step text in Bricolage Grotesque `stepText`, key amount or cue with an icon and words |
| Saved help strip | Step clips as large tappable stills with the person's name and a one-line label; play icon has a label |
| Checklist row | 44 pt+ square checkbox with a checkmark and the label struck through and dimmed to `onCreamQuiet` when checked. Unchecking is one tap |
| Step overlay (video) | Top of the frame on `videoScrim`: "Step 3 · " in `gold` + short step text in `onPine`. Stored as data with the clip, rendered live, never only burned into pixels |
| Captions | Bottom third on `videoScrim`, `videoCaption` style, max two lines, follow system caption preferences |
| Record control | 84 pt ring, label "Record" / "Stop", elapsed time in words for VoiceOver |
| Status note | For "Uncle Ray is cooking chili, step 3 of 6": photo, words, one button ("Follow along"). No timers |
| Empty state | One sentence of what to do next and one button. No illustrations of mascots |
| Confirm sheet | Plain question, the consequence in one line, two clearly worded buttons ("Remove from the family" / "Keep it") |
| Error | Always an icon and a sentence. On cream, `hearth` text. On pine, `onPine` text with an `ember` icon (ember is not AA as body text) |

## Logo and icon

The app icon is Claude's three nested bowls with fading heat, on pine, approved in PR #1. See [logo-and-icon.md](logo-and-icon.md).
