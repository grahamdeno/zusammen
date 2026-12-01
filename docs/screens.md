# Zusammen screens

36 screens across 8 flows (the flow headings below group them; all of them, including Transcript review and Volley /
Ask the Cook, are in 1.0). Each screen is one full-screen iPhone page, designed at 390×844 and laid out to survive
the largest Dynamic Type size. One job per page. Controls are large (44×44 pt minimum), captions are available
wherever there's video, and step info is never communicated by color alone.

**Page kinds** (see [design/pine-cream-gold-direction.md](design/pine-cream-gold-direction.md)): **Pine** pages for browsing and cooking (Home, Recipe,
Cook, Watch, Volley thread, Follow along); **Cream** pages for lists and forms (Shopping list, Import review, New and
Edit recipe, Settings); **Video** pages are full-bleed camera or playback with a pine scrim behind any text.

**Common rules on every screen:** a visible way back (a word, not only a chevron); a VoiceOver label for every
control; no badges, counts or streaks; errors in plain words with a way forward; empty states that say what to do
next.

> **Identity note.** The original list has a "Sign in" screen for Sign in with Apple. With CloudKit, the person's
> iCloud account is the identity, so architecture.md recommends replacing it with an **iCloud check** screen ("You're
> signed in to iCloud as …" / "Turn on iCloud to share with your family"). Keep the screen slot; change its job.
> Graham to confirm (open question 13).

Each screen is one full-screen iPhone page (390×844). One job per page. Controls are large, captions are available wherever there's video, and step info is never communicated by color alone.

## Onboarding and family

| Screen | Purpose and key elements |
| --- | --- |
| Welcome | Name and a short promise: this is for your family, and it's private. One button to begin. |
| Sign in (iCloud check) | Confirms the iCloud account the family will share through. If iCloud is off, plain steps to turn it on. No separate password. |
| Create or join | Start a family, or enter a code / open an invite link. |
| Your name | What the family should call you. Optional snapshot photo, skippable. |
| Invite sent | Confirmation after creating a family, plus a simple way to invite the next person. |
| Notifications | Why we might notify you (a volley, someone started cooking). Easy to skip or allow. |

## Recipes

| Screen | Purpose and key elements |
| --- | --- |
| Home | The family's recipes as full-page cards with everyday photos — not a grid of boxes. A quiet "someone is cooking" if it applies, and "Questions for you" when a step is waiting. Add, search, and family always reachable. |
| Search | Find a recipe by name, ingredient, or person. Empty state in plain words. |
| Recipe | One recipe, full screen: photo or card, the note, ingredients, steps, and any videos. If this is an adaptation, a clear credit and link back to the original and who added it. Actions: cook this, add to the list, film a step, ask about a step / I'm stuck. The person who added it sees Edit; everyone else sees "Make my version" instead, not Edit. Report lives in the menu. |
| New recipe | Title, photo, ingredients, and steps, one focused section at a time. Save is obvious. |
| Edit recipe | Only for the person who added the recipe. Same as new, with a clear way to remove the recipe from the family. |
| Make my version | A copy of someone else's recipe, ready to review and save as your adaptation. The original title and adder stay visible, and the saved copy keeps a link back to that recipe. You become the owner of the new text. |
| Original card | The handwritten card, full screen, pinch to zoom, and a way back to the typed recipe. |

## Import

| Screen | Purpose and key elements |
| --- | --- |
| Import choice | Website or photograph a card. Also reachable from the iOS Share Sheet. |
| Paste link | A URL field, then a short wait with honest status. |
| Web preview | The cleaned recipe, ready to edit. Keep, edit, or discard. Source link shown quietly. |
| Photograph card | Full-screen camera, card-shaped guide, retake or use. Add another page if needed. |
| Card review | OCR text with the photo at hand. Fix, then save. Keep the photo even if the text changes. |

## Plan and shop

| Screen | Purpose and key elements |
| --- | --- |
| Plan | A light list of upcoming cooks (tonight, this week). Add a recipe to a day. |
| Build list | Choose which planned recipes (or a single recipe) go onto the shopping list. |
| Shopping list | Checkable lines, merged where it's safe. Checked items stay, dimmed. Add a one-off item. |
| Edit item | Fix the name, amount, or unit, or split a bad merge. |

## Cook and video

| Screen | Purpose and key elements |
| --- | --- |
| Cook | Step-by-step through the dish, large type, with the step's video if it has one. Mark where you are. Start a volley from a step. |
| Record | Full-screen vertical camera. Step info visible while filming. Flip camera, close, and a large record control (44pt+). |
| Review take | Play the clip with captions and step info. Keep, retake, or discard. Offer to draft better written directions on the device (hidden if Apple Intelligence isn't available). |
| Watch | Full-screen playback with captions, step info, and next-step. Reduce Motion: no decorative transitions. |

## Transcript review

| Screen | Purpose and key elements |
| --- | --- |
| Suggested directions | Current step text and the draft from the transcript. Edit, accept, or dismiss. Nothing saves until the owner confirms. |

## Cook along

| Screen | Purpose and key elements |
| --- | --- |
| Family cooking | Who in the family is cooking, what they're making, and which step — a short family list, not a feed. |
| Follow along | That person's cook: current step, their latest clip if they shared one, and a way to start a volley. |

## Volley

| Screen | Purpose and key elements |
| --- | --- |
| I'm stuck | Confirm the step, pick one family member (usually the cook), and send a short optional note. If the camera is refused, offer a short text question instead. |
| Waiting | Honest status: sent, seen, later, or declined. No nagging copy. |
| Volley thread | The back-and-forth clips for this step, full-screen and move-through, with record and "this helped." |
| Pick clips to keep | Choose which volley takes stay on the recipe step. The rest can go. |

## Family and settings

| Screen | Purpose and key elements |
| --- | --- |
| Family | Who's in the circle, a simple invite action, a way to leave, and a way to block or remove a member. |
| Invite | Share a link or show a short code. Expiry explained in one line. |
| Settings | Notifications, sign out, leave family, "Delete everything," and a short about page. Reduce Motion follows the system. No public profile to decorate. |

**Screen count: 36** across 8 flows (6 onboarding, 7 recipes, 5 import, 4 plan and shop, 4 cook and video, 1 transcript, 2 cook along, 4 volley, 3 family and settings).

---


## Mockup coverage

The concept mockups in [design/mockups/](design/mockups/) cover these screens (as concepts only):

| Mockup | Screens |
|---|---|
| 01-palette-plum-copper.jpg | Home, Cook (a recipe step), Shopping list (layout only; colors are the old plum and copper) |
| 02-home-import-shopping-list.jpg | Home, Import choice + Card review, Shopping list |
| 03-step-record-watch-transcript.jpg | Cook (a recipe step), Record, Watch with Suggested directions |
| 04-volley-keep-clips-cook-along.jpg | Volley thread, Pick clips to keep, sharing a finished dish (Cook along) |

The mockups were made in plum and copper and show layout only. Follow [design/pine-cream-gold-direction.md](design/pine-cream-gold-direction.md) for color. Everything else has no mockup yet; design it from these patterns and the design system.
