# Open questions for Graham

Product questions that change what gets built. Answers go into the decision log (docs/plan.md and docs/roadmap.md from PR #1) as refined decisions,
then the affected docs are updated. Numbers 1–12 come from the original spec; 13–16 came up while writing the
architecture.

1. Is the name on the home screen **Zusammen**, or should people also see **Cook Zusammen**?
2. Can one person belong to more than one family in the first release (both sides of the house), or is that later?
3. Who may edit a recipe: only the person who added it, or anyone in the family? If anyone can add a video, is the
   written text still owner-only?
4. Invites: a link, a short code, a Messages share, or all of these? What if a grandparent has never set up iCloud
   on their phone? (Codes would need a small server; see architecture.md.)
5. Teens on their own Apple Account: any extra family privacy rules beyond Apple's usual under-18 setup?
6. Is a volley **live**, like a FaceTime you can jump into, or **async**, where you leave a clip and they answer when
   they can? (The docs assume async.)
7. Is the shopping list shared with the whole family, or personal until you choose to share it?
8. Web import: Share Sheet from Safari, paste a link in the app, or both in MVP? (The plan assumes both.)
9. English UI first, with a German name. Do you want German language in the first release?
10. How long should a "someone is cooking" note last if they never mark it done? (Proposal: 6 hours.)
11. Any length or storage limits in mind for step videos? (Proposal: 90 seconds, 1080p. Clips count against the
    family owner's iCloud storage.)
12. Still hold off on `cookzusammen.com` and every other domain until you say otherwise?
13. Identity: OK to drop a separate "Sign in with Apple" step and use the person's iCloud account (what CloudKit
    sharing uses anyway)?
14. Transcript to directions on iPhones without Apple Intelligence: hide it, or consider a server model later (which
    would send recipe text and transcripts off the phone)?
15. Logo and app icon: who signs off, and when should the placeholder be replaced (before the first TestFlight
    build, or before release)?
16. Which 1.0 scope wins: the Stage 0 "Ask the Cook" plan (PR #1) or this package's seven-feature MVP? And plum
    and copper, or pine with the bowls icon? (See reconcile-with-stage0.md.)
