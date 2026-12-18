# Zusammen 1.0: App Store listing (draft for Graham's review)

Status: draft, revised 2026-12-18 for builds 1034 and 1035. Nothing here is entered in App Store Connect until Graham approves the text and says
"Ship 1.0 at [commit]". Grok enters it; Graham presses Submit for Review.

## Listing

- **Name:** Zusammen: Family Recipes (registered)
- **Subtitle (30 max):** Recipes from the family cook
- **Category:** Food & Drink. Secondary: Lifestyle.
- **Price:** Free. No purchases in 1.0.
- **Keywords (100 max, 97 used):** family,recipes,grandma,cookbook,heritage,cooking,video,kitchen,heirloom,private,shopping list,oma

**Promotional text (170 max):**
Keep the family's recipes with the people who cook them. Ask Grandma about step 3 on video, and her answer stays
with the recipe for everyone.

**Description:**

Zusammen keeps your family's recipes in one private place, with the people who make them.

Every recipe has its cook. Stuck on a step? Record a short video question right on that step. The cook answers on
video, and the answer stays with the recipe, so the next person never has to ask.

FOR THE WHOLE FAMILY
• Start a family and invite people with a private link. Only people you invite can see anything.
• Belong to more than one family, like your side and your in-laws, and switch between them.
• Only the person who added a recipe can change it. Anyone else can make their own version, linked to the original.

FROM CARD TO KITCHEN
• Scan Grandma's handwritten card, all the pages. Lines that were hard to read are highlighted for you to check.
• Import a recipe from a website.
• A camera that helps with the dish photo: it tells you when it's too dark or the phone is moving, and keeps the
  sharpest shot.

WHILE YOU COOK
• Get ready with a checklist of everything to set out.
• One step at a time, with that step's amounts.
• Timers from the step itself. Run several at once; they keep going on your Lock Screen.
• Hands-free in English: say "next", "back", "read" or "timer".
• Halve, double or triple a recipe.
• A shared family shopping list, sorted by aisle.

AFTER YOU COOK
• Show the cook how it turned out with a photo or video. They can answer you.
• Say thanks for an answer with one tap.
• Keep a private note for next time.

PRIVATE BY DESIGN
Your family's recipes and videos are stored in your own iCloud and shared only with the people you invite. There are
no ads, no tracking and no accounts with us. Reading cards, captions and voice commands all happen on your iPhone.

Make a printed cookbook of your family's recipes whenever you like.

Zusammen is in English, Spanish and German.

## Required links (open: need Graham's choice, then Grok)

- **Privacy policy URL:** `https://zusammen.tangomike.app/privacy` (page written: `site/privacy.html`).
- **Support URL:** `https://zusammen.tangomike.app` (page written: `site/index.html`), support address
  support@tangomike.app.
- One subdomain per app, like scales.tangomike.app. Going live is a deploy: Graham's go, then Grok (Vercel project
  from `site/`, Cloudflare CNAME).

## App Privacy answers (proposed; Graham approves the exact answers)

- **Data collection:** "No, we do not collect data from this app."
  Reason: family content goes only to the user's own iCloud through CloudKit and is shared only with people they
  invite; the developer can't read it. No analytics, no third-party SDKs, no servers (requirement R1, enforced by
  `scripts/privacy_guard.py`). Recipe import fetches only the page the person pasted and sends nothing about them.

## Age rating (proposed)

- No objectionable content categories. User-generated content is shared only within private, invite-only family
  groups; the app has Report and Block. Expected rating: 4+. Grok answers the questionnaire with these facts.

## Export compliance

- Uses only Apple's standard encryption (HTTPS, iCloud). `ITSAppUsesNonExemptEncryption` is NO in the app.

## Review notes (for Apple)

Zusammen uses iCloud (CloudKit) for everything; there is no sign-in with us. To review:
1. Sign in to iCloud on the device. Open the app, enter a name and tap Start a family.
2. Add a recipe (or import one from any recipe website), then open a step and record a short question.
3. Sharing: tap the family's name at the top of home, then Manage, then Invite someone, to send a private iCloud
   share link to a second Apple ID.
Report and Block are in each recipe's and video's More menu.

## Screenshots (open)

Six screens at 6.9-inch: home, a recipe, a step with a video answer, cook mode, the card scan, the family switcher.
Sample recipes use public photos that Grok finds, free for commercial use with no attribution required, each license
recorded in `docs/screenshots/photos/LICENSES.md` (Graham, 2026-12-18). No real family recipes or people in screenshots.

## Entered in App Store Connect (Grok, 2026-12-18; nothing submitted, no build attached)

- Listing text, subtitle, keywords, promotional text, URLs, copyright, review notes, categories.
- App Privacy: Data Not Collected (published). Age rating 4+.
- Price Free. 174 countries and regions, China mainland excluded; EU on (DSA status: not a trader, active since
  2026-11-25); new countries automatically.
- Content rights: yes, with the necessary rights (recipe import). Release: manual. Review contact: Graham DeNoyer,
  support@tangomike.app.

## Before the ship go (checklist)

- [ ] Invites work in Production (`cloudkit.share` deployed; see roadmap).
- [ ] Test build of 1.0 passed on Graham's phone.
- [x] Graham approved the listing text as written, the App Privacy answer ("Data Not Collected") and the 4+ age rating (2026-12-18).
- [x] Privacy and support pages live at zusammen.tangomike.app and /privacy (Grok, 2026-12-18).
- [ ] Screenshots made.
- [ ] Fable go-live assessment (Zusammen Review).
- [ ] Graham: "Ship 1.0 at [commit]". Grok fills in App Store Connect and stops. Graham presses Submit for Review.
