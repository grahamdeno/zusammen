# Zusammen accessibility

Accessibility is a release requirement, not polish. A grandparent with low vision and a teenager on a cracked phone
should both get through the core loop without help. Every PR that touches UI states which of the checks below it ran.

## Requirements

### Dynamic Type
- All text uses text styles or `Font.custom(_:size:relativeTo:)`. No fixed sizes. Bricolage Grotesque headings
  scale with Dynamic Type through custom font metrics (`UIFontMetrics`).
- Every screen works from xSmall to **AX5** without clipping, truncating step text, overlapping, or hiding a control.
- At accessibility sizes, rows turn into vertical stacks, the family portrait row wraps or scrolls with visible
  names, and buttons grow taller. Step text never truncates; the page scrolls.
- The video step overlay and captions scale too (up to a cap that still leaves the video visible; past the cap,
  offer "Show step text" as a sheet).

### VoiceOver
- Every control has a label that says what it does ("Record step 3", "Check off flour, 2 cups"), and a value or
  trait where it has state ("Checked", "Selected").
- Reading order follows the visual order: title, then step number, then step text, then actions.
- Images: recipe photos get a short label from the recipe ("Photo of Apple Kuchen"); original card images say
  "Handwritten card, page 1 of 2" with an action to read the typed text.
- Video: the step overlay is exposed as text, not pixels. Recording announces "Recording started" and "Recording
  stopped, 18 seconds". Playback exposes play/pause, captions on/off and "Next step" as actions.
- Custom gestures always have a button or an accessibility action as well (no swipe-only actions).
- Group related elements (a family member's portrait plus name is one element).

### Touch targets
- At least **44×44 pt** for every tappable element, including checkboxes, play icons, close buttons and links.
- Main actions are full-width 56 pt buttons at the bottom of the page, within thumb reach.
- No two targets closer than 8 pt.

### Contrast (WCAG AA)
- Body text 4.5:1, large text (24 pt+, or 19 pt+ bold) and UI shapes 3:1. The checked pairs are in
  [design/pine-cream-gold-direction.md](design/pine-cream-gold-direction.md).
- **No light text on gold buttons, and no pine text on hearth buttons.** Primary buttons use `pine` on `gold` (5.06:1)
  on pine pages, and `white` on `hearth` (6.89:1) on cream pages.
- Text over photos or video always sits on `videoScrim` (80%) or a gradient checked at its lightest point.
- Increase Contrast swaps muted text for the main text color and adds outlines to buttons and checkboxes.

### Captions on all video
- Every clip gets captions from on-device transcription when it's saved (see architecture.md). Captions are on by
  default and follow the system's caption style.
- The owner can correct the caption text. If transcription fails or the audio is unclear, the clip says "Captions
  aren't ready for this clip" and offers to type them; the clip still saves.
- Captions are stored as timed text with the clip, never burned in.

### Color is never the only signal
- Checked shopping items: checkmark, strike-through and dimming. Low-confidence OCR lines: a dotted underline plus
  the words "Check this line" (not only a color). Volley status: words ("Sent", "Seen", "Later", "Declined"). The
  current step: "Step 3 of 7" in words.
- Errors and success always include an icon and a sentence.

### Reduce Motion
- Movement is replaced by a short cross-fade. No parallax, zoom, springy or auto-advancing transitions.
- No autoplaying sequences of clips; the person taps to play the next one.
- The camera and the video itself still work normally.

### Other
- Bold Text, Smart Invert (mark photos and video `accessibilityIgnoresInvertColors`), Button Shapes and Voice Control
  (visible labels match accessibility labels) are supported.
- Plain language: short sentences, everyday words. No time pressure anywhere except the camera itself.
- Portrait only in v1. If the phone is sideways while recording, say "Turn your phone upright to record" in words.
- Haptics are confirmations only and always paired with a visible change.

## How to check

| Check | How | When |
|---|---|---|
| Largest text | Run each changed screen at AX5 in the simulator (Environment Overrides) and on device | Every UI PR |
| VoiceOver | Walk the changed flow with VoiceOver on device; note any unlabeled element | Every UI PR |
| Contrast | Unit test recomputes every token pair used; manual check of any text over photos | Every token or UI change |
| Accessibility audit | Xcode Accessibility Inspector audit plus `XCUIApplication().performAccessibilityAudit()` in UI tests for core screens | Before each TestFlight build |
| Reduce Motion | Toggle on, walk the changed flow | Every UI PR with motion |
| Captions | Record a clip with speech, confirm captions appear and are editable | Video PRs |

The playbook's UI/UX audit standard (standards/ux-audit.md) applies at Stage 5 on top of this list.
