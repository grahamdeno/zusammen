# Open questions for Graham

Product questions that change what gets built. Answers go into the decision log (docs/plan.md and docs/roadmap.md from PR #1) as refined decisions,
then the affected docs are updated. Numbers 1–12 come from the original spec; 13–16 came up while writing the
architecture. **2, 11 and 16 were answered November 30, 2026; 3 was answered December 1, 2026** (see [reconcile-with-stage0.md](reconcile-with-stage0.md)).

1. Is the name on the home screen **Zusammen**, or should people also see **Cook Zusammen**?
2. ~~Can one person belong to more than one family in the first release (both sides of the house), or is that later?~~
   **Resolved November 30, 2026:** one family per person in 1.0, with a single `CKShare`. Several groups and "Kept
   close" recipes come later. See [reconcile-with-stage0.md](reconcile-with-stage0.md).
3. ~~Who may edit a recipe: only the person who added it, or anyone in the family? If anyone can add a video, is the
   written text still owner-only?~~ **Resolved December 1, 2026:** only the person who added a recipe can edit its
   text. Anyone else who wants to change it first creates a copy, saved as an adaptation linked to the original, with
   attribution and a link back to that recipe and its adder. Others can still add a video, ask a question, or start a
   volley on the original. See [reconcile-with-stage0.md](reconcile-with-stage0.md).
4. Invites: a link, a short code, a Messages share, or all of these? What if a grandparent has never set up iCloud
   on their phone? (Codes would need a small server; see architecture.md.)
5. Teens on their own Apple Account: any extra family privacy rules beyond Apple's usual under-18 setup?
6. Is a volley **live**, like a FaceTime you can jump into, or **async**, where you leave a clip and they answer when
   they can? (The docs assume async.)
7. Is the shopping list shared with the whole family, or personal until you choose to share it?
8. Web import: Share Sheet from Safari, paste a link in the app, or both in 1.0? (The plan assumes both.)
9. English UI first, with a German name. Do you want German language in the first release?
10. How long should a "someone is cooking" note last if they never mark it done? (Proposal: 6 hours.)
11. ~~Any length or storage limits in mind for step videos?~~ **Resolved November 30, 2026:** 90 seconds per clip at
    1080p (HEVC, portrait 1080×1920). Clips count against the family owner's iCloud storage. See
    [reconcile-with-stage0.md](reconcile-with-stage0.md).
12. Still hold off on `cookzusammen.com` and every other domain until you say otherwise?
13. Identity: OK to drop a separate "Sign in with Apple" step and use the person's iCloud account (what CloudKit
    sharing uses anyway)?
14. Transcript to directions on iPhones without Apple Intelligence: hide it (recommended; no cloud AI in 1.0), or
    consider a server model later (which would send recipe text and transcripts off the phone, and needs a new go)?
15. Logo and app icon: the three-bowls icon is chosen. When should the canvas master replace the placeholder (before
    the first TestFlight build, or before release)?
16. ~~Which 1.0 scope wins, and plum and copper or pine with the bowls icon?~~ **Resolved November 30, 2026:** mix
    them. 1.0 has all seven features, plus Ask the Cook and report/block/delete; palette is pine, cream and gold;
    icon is Claude's three bowls; on-device AI is in 1.0 (no cloud AI). See [reconcile-with-stage0.md](reconcile-with-stage0.md).
