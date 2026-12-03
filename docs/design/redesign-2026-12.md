# Redesign, December 2026

Why: on test build 0.1 (1003), Graham found the app plain, hard to read in places, and impossible to edit (not even
his own name). He asked to learn from Marco Polo and Volley for the video back-and-forth, and from the most premium
recipe apps for the recipe side. This records what was taken from each and what changed.

## What we took

**Marco Polo** (private family video messaging):
- One big tap-to-record button, always in the same place; tap to start, tap to stop.
- Faces, not lists: who's in the conversation is shown as people.
- Private by default, no likes or follower counts.
- Reply right from what you're watching.

**Volley** (threaded async video):
- Videos live in a thread with context (for us: the recipe step).
- Playback speed (1×, 1.5×, 2×) for longer explanations.
- Picks up where you left off: start from the first video you haven't seen.

**Premium recipe apps** (Mela, Pestle, Crouton, Paprika as the dated contrast):
- A large photo leads the recipe; type does the rest of the work.
- A focused cook mode with large type (we already had it; now with step timers).
- Ingredients you can tick off while gathering them.
- Import from a web page in one step.

## What changed in the app

| Area | Before | Now |
|---|---|---|
| Type | System font only | Bricolage Grotesque (bundled as Zusammen Display and Zusammen Heading, OFL) for titles; SF Pro body; all scale with Dynamic Type |
| Home | A plain list | Family name as a display headline, your avatar (opens your profile), a red "questions for you" card with faces, a row of the family's cooks to filter by, and a two-column grid of recipe cards with pictures and "new" tags |
| Recipe | Text list | Full-bleed picture (card photo, else a frame from its newest video, else the bowls on pine) with the title over it, the faces of everyone who has posted on it, ingredients to tick off, step cards with face piles and "new" and "waiting" tags, a floating "Cook this" |
| Video | System player in a vertical scroll | Full-screen player with progress segments, auto-advance, tap left to go back and right to go on, playback speed, starts at your first unwatched video, and a big record button to reply right there |
| Recording | System camera sheet | Zusammen's own recorder: front camera first, flip, big record button with a 90-second ring, watch it back, add a caption, send. Says who will see it before sending |
| Cook view | Dimmed steps | Same, plus a "Start N-minute timer" button when a step mentions a time, with a notification when it's done |
| Editing | None | Your name (updates everything you've shared), the family name (founder), recipes (cook only: text, steps, card photo), your own captions and notes, deleting your own videos, and "Make my version" for someone else's recipe |
| Colors | System colors mixed in | Light appearance only, cream ground, paper cards, pine, hearth for the main action, gold rings for the cook |

## Not changed (needs a schema change, so Graham's go)

- A separate dish photo per recipe (the card photo doubles as the picture for now).
- Reactions on videos, or replying to a moment inside a video.
- Watched state across devices (kept on each phone for now).
