# Zusammen 1.0: go-live assessment

Standard: grahamdeno/playbook `standards/go-live.md` and `standards/security-review.md` (1.5.0).
Assessed by Fable on 2026-12-18, reading branch `app/next` at commit `06c207a` (test build 1037). Read only: no
workflow was run and no account was opened for this assessment.

**Verdict in one line:** ready after the named open items. Build 1037 at `06c207a` should not be the build that ships:
three items need code changes, so the ship commit will be a later one.

How to read the lists: `[x]` is done, with the evidence. `[ ]` is open, with who closes it. "n/a" means the line does
not apply to this app.

## Likely review problems

| # | Risk | Guideline | Severity | What clears it | Who |
|---|---|---|---|---|---|
| 1 | No link to the privacy policy inside the app. Settings has a "Private by design" paragraph (`App/Zusammen/Features/FamilyHomeView.swift:535`) but no link, and no way to reach support from the app. Apple requires the link in the listing and in the app. | 5.1.1(i) | 3, must fix | Add "Privacy policy" and "Help and contact" rows to Settings that open the two live pages in Safari. `scripts/privacy_guard.py:22` refuses any web address outside the importer, so this needs a narrow, reviewed exception for those two addresses only. | Opus (guard change, full review), Sonnet, Graham approves |
| 2 | No privacy manifest. There is no `PrivacyInfo.xcprivacy` in the app or the Live Activity extension. The app uses UserDefaults in 13 files (for example `Services/CloudStore.swift:60`, `Services/Safety.swift:13`), which is a required-reason API. | 5.1.1, upload rule ITMS-91053 | 3, must fix | Add `App/Zusammen/PrivacyInfo.xcprivacy`: no tracking, no collected data, UserDefaults with reason CA92.1. The extension uses no required-reason API (checked `App/ZusammenWidgets`, `App/Shared`); add an empty-reasons manifest there for tidiness. No file timestamp, disk space or boot time APIs were found. | Sonnet. Grok checks Graham's mail for an ITMS-91053 notice on builds 1036 and 1037 |
| 3 | Report and Block are missing on "I made it" photos and videos. They exist on recipes (`Features/RecipeView.swift:183`) and step videos (`Features/StepVolleyView.swift:397`), but the made-post viewer has only Answer and Remove (`Features/Finished.swift:331-398`). A person who only posts made photos can't be reported or blocked from their post. | 1.2 | 3, must fix | Add Report and Block to the made-post viewer for posts by others. | Sonnet, Opus reviews |
| 4 | A reviewer with one Apple ID can't see the core feature or the safety tools. On your own recipe the step button says "Show how you do this", not Ask; Report and Block are hidden on your own content; answers need a second person. The current notes tell the reviewer to "record a short question", which the app won't offer them. | 2.1 | 3, must fix (notes only, no code) | Rewrite the review notes: say exactly what one account sees, give two-account steps, and attach a short screen recording from two real phones showing invite, join, ask, answer, Report, Block, remove a person, and Delete everything. | Opus writes, Graham records the video on the test build, Grok attaches |
| 5 | Apple may ask how objectionable content is filtered and how reports are acted on, since reports are an email and the developer can't see or remove a family's content. | 1.2 | 2 | Say it plainly in the review notes: content is visible only to people invited by Apple ID; the cook can hide a video; the founder can remove a person (Apple's sharing sheet) or delete the family; each person can block; reports reach support@tangomike.app and are answered within 24 hours. Consider one line at Start a family and at joining: no objectionable content, and how to report. | Opus (wording), Graham decides on the extra line |
| 6 | Purpose strings name only one use each. Microphone says "records sound with the videos" but hands-free cooking also listens (`Services/HandsFree.swift:24`). Speech says captions only, but voice commands use it too. Camera says step videos only, but it also scans cards, takes dish photos and profile pictures. | 5.1.1(ii) | 2, fix in the same build | Reword the three strings in `project.yml:38-40` and all three languages in `App/Zusammen/InfoPlist.xcstrings`. `NSPhotoLibraryUsageDescription` (`project.yml:42`) is not needed (the app uses the system photo picker only) and can be removed. | Opus (wording), Sonnet, native speaker for es and de |
| 7 | Sample photo license not confirmed for one photo: `quesadilla.jpg` (Wikimedia Commons, CC0 per Grok). The page would not open again during this assessment. | 5.2.1 | 2 | Open the page in a browser and record the license line and date in `docs/screenshots/photos/LICENSES.md`, or swap in a Pexels or Unsplash photo. | Grok |
| 8 | Cooking screenshot from run 5 shows the system notification prompt over the app. Run 6 did not exist on GitHub when this was written. | 2.3.3 | 2 | Regenerate all six from the ship commit; check `04-cook.png` has no prompt. | Sonnet (runs `screenshots.yml`), Fable looks |
| 9 | "Zusammen is in English, Spanish and German" (listing). All 524 catalog strings are translated, but some text never reaches the catalog and stays English: iCloud messages (`Services/CloudStore.swift:1079-1105`), import errors (`Services/RecipeImporter.swift:22-25`), appearance names (`ZusammenApp.swift:105-107`), amount labels (`Services/ShoppingList.swift:232`), a dish camera hint (`Features/DishCamera.swift:98`). Hands-free listens in the iPhone's language but only knows English words. | 2.3 | 2 | Move those strings into the catalog. For hands-free, either hide it or say "English only" when the iPhone is not in English. | Sonnet, native speaker check |
| 10 | Age rating. The new questionnaire asks about user-generated content and messaging. Answer from what the app does (family members post videos, photos and notes to each other). 4+ can still come out; if Apple's answer is higher, accept it. | 2.3.6 | 1 | Answer honestly; report the rating Apple assigns. | Grok, Graham sees the result |
| 11 | EU storefronts need a trader or non-trader declaration. Not decided anywhere in the repo. | Digital Services Act | 2 | Decide storefronts. | Graham, then Grok |

Checked and not a risk: no purchases or outside payment (3.1), no web shell (4.2, 2.5.2), no cloud AI (5.1.2(i);
`Services/Transcriber.swift:20` and `Services/HandsFree.swift:72` require on-device recognition), no health claims,
no sign-in with us so no account deletion rule applies (5.1.1(v)); "Delete everything I've added" exists anyway
(`Features/FamilyHomeView.swift:569`, `Services/CloudStore.swift:1026`).

## The checklist

### Account and agreements
- [ ] Paid Apps agreement: n/a (free, nothing sold). Free Apps agreement must be active: implied by TestFlight uploads; Grok confirms in the read-only check.
- [ ] Small Business Program active. No revenue in 1.0, so this does not block. Grok reads the status.
- [x] Bundle ID and App Store Connect record match CLAUDE.md: `project.yml:30` is `com.grahamdeno.zusammen`; container `iCloud.com.grahamdeno.zusammen` (`App/Zusammen/Zusammen.entitlements:9`, `Services/CloudStore.swift:13`); extension `com.grahamdeno.zusammen.Widgets` (`project.yml:67`). Grok confirms the record (Apple ID 6841264968) in the read-only check.

### Listing (character counts checked)
- [x] Name (30): "Zusammen: Family Recipes" is 24. Subtitle (30): "Recipes from the family cook" is 28. `docs/app-store-1.0.md:8-9`.
- [x] Promotional text (170): 142. `docs/app-store-1.0.md:15-16`.
- [ ] Description promises only built features. 1,807 of 4,000 characters. Every bullet was checked against the code:

  | Claim | Built? | Evidence |
  |---|---|---|
  | Video question on a step, cook answers, answer stays | Yes | `Features/StepVolleyView.swift`, `Services/CloudStore.swift:557` |
  | Private invite link, only invited people see anything | Yes | `Services/CloudStore.swift:418`, `Features/FamilyHomeView.swift:734`; guard line `scripts/privacy_guard.py:27` |
  | More than one family, switch between them | Yes | `Services/CloudStore.swift:186`; screenshot 6 |
  | Only the adder can change a recipe; others make a version | Yes, in the app | `Services/CloudStore.swift:731`, `:767` |
  | Scan a handwritten card, all pages, hard lines highlighted | Yes | `Services/MediaTools.swift:32-70`, `:171`; `Features/LineRows.swift:17` |
  | Import from a website | Yes | `Services/RecipeImporter.swift` |
  | Dish camera: too dark, moving, keeps the sharpest | Yes | `Features/DishCamera.swift:95-96`, `:132-141` |
  | Get ready checklist; one step at a time with amounts | Yes | `Features/CookAlongView.swift:198`; screenshot 4 |
  | Timers from the step, several at once, on the Lock Screen | Yes | `Services/CookTimers.swift:47-63`, `Services/CookingLive.swift` |
  | Hands-free in English: next, back, read, timer | Yes | `Services/HandsFree.swift:86-99` |
  | Halve, double or triple | Yes | `Services/ShoppingList.swift:223`; screenshot 2 |
  | Shared family shopping list, sorted by aisle | Yes | `Services/CloudStore.swift:856`, `Model/Models.swift:104`; screenshot 5 |
  | Show the cook a photo or video; they can answer | Yes | `Services/CloudStore.swift:578`, `Features/Finished.swift:366` |
  | Thanks with one tap | Yes | `Services/CloudStore.swift:552`, `Features/StepVolleyView.swift:424` |
  | Private note for next time | Yes, kept on the phone | `Features/RecipeView.swift:197` |
  | No ads, tracking or accounts; cards, captions and voice on the iPhone | Yes | privacy guard passes; on-device flags above |
  | Printed cookbook | Yes (a PDF to print) | `Services/Cookbook.swift:12`, `Features/FamilySheets.swift:291` |
  | In English, Spanish and German | Mostly | Open: risk 9 |

  Open only for the last row (Sonnet). Nothing claimed is missing.
- [x] Keywords (100): 97, commas with no spaces after them. `docs/app-store-1.0.md:12`. "shopping list" holds one space inside the phrase, which is allowed.
- [x] What's New: n/a for a first version.
- [x] Category Food & Drink, secondary Lifestyle. `docs/app-store-1.0.md:10`; `project.yml:34`.
- [ ] Age rating questionnaire answered from what the app shows. Graham approved the facts and the expected 4+ (2026-12-18). Grok answers the new questions (risk 10) and reports the result.
- [ ] Copyright line and seller name: not in `docs/app-store-1.0.md`. Opus adds the line; Graham approves; Grok enters it.
- [x] Support URL and privacy policy URL live and correct: https://zusammen.tangomike.app and /privacy, verified in a browser by Grok on 2026-12-18. No marketing URL is planned.
- [ ] Listing text kept in the repo as the source: yes, `docs/app-store-1.0.md`, approved as written by Graham on 2026-12-18. Still open: the file's header and "Required links", "Screenshots" and checklist sections still read as a draft, and the review notes change (risk 4). Opus tidies; Grok enters from the file after the ship go.

### Price and purchases
- [x] Price tier: Free. `docs/app-store-1.0.md:11`.
- [x] In-app purchases: none in 1.0 (`docs/roadmap.md:187`). The remaining lines in this section are n/a.
- [x] R5 (cooks never pay to answer): nothing is paid, so nothing blocks answering.

### Availability
- [ ] Storefronts set; EU off unless a DSA declaration exists. Not decided. Graham decides (risk 11); Grok sets.
- [ ] Future countries setting decided. Graham.

### Privacy
- [x] App Privacy answer matches the code: "Data Not Collected". What leaves the phone, in full:
  1. Apple's CloudKit, private and shared databases of the family's own iCloud (`Services/CloudStore.swift`). Never the public database (`scripts/privacy_guard.py:26`). The developer can't read it.
  2. Recipe import: one HTTPS request for the page the person pasted, no cookies, no stored data, nothing about the family (`Services/RecipeImporter.swift:38-47`). It goes to that website, not to us.
  3. Report: an email draft the person chooses to send from their own mail (`Services/Safety.swift:42-68`).
  Notifications are written on the phone from a silent iCloud change notice (`Services/Notifier.swift`, `Services/CloudStore.swift:1061`). No analytics, SDKs or packages. Approved by Graham 2026-12-18.
- [ ] `PrivacyInfo.xcprivacy` matches the answers; required-reason APIs declared. Missing (risk 2). Sonnet.
- [x] `ITSAppUsesNonExemptEncryption` set to NO. `project.yml:35`.
- [ ] Privacy policy page says the same as the answers, and is linked from Settings. The page (`site/privacy.html`) matches the answer and covers where things are kept, what stays on the phone, import, notifications, deleting and children. Open:
  - Not linked from the app's Settings (risk 1). Sonnet after Opus and Graham.
  - Add three plain lines (Opus writes, Graham's go for the site change, Grok deploys): what we receive if you email support or send a report (your address and what you wrote, kept only to answer you); that people in your family see your name and picture, and that Apple's sharing sheet shows the family your Apple Account name and the email or phone number used to invite you; and that if you leave, copies already on other people's phones are theirs to remove.
  - "Leaving a family removes it from your iPhone" should match what the app does with downloaded copies (see Security).
  - EU and California rights: nothing is collected, so there is nothing to request from us. One sentence saying so is enough.
- [x] Privacy guard passes on `06c207a`: ran `scripts/privacy_guard.py check` and `selftest` locally, both passed. It also runs first in `testflight.yml:35`. It must pass again on the ship commit.

### Screenshots and previews
- [x] Required size: six PNGs at 1320 x 2868 (6.9-inch) on `screenshots/run-5`. iPhone only (`project.yml:16`), so no iPad set.
- [ ] Generated from the commit being shipped. Run 5 came from `e2040d0`, not the ship commit, and the code will change. Demo data is clean: an invented family (Hale; Sam, Oma, Aunt Lisa, Ben) and public photos. Sonnet regenerates at the ship commit.
- [ ] Each screenshot shows a built feature in the current UI. Five are good (home, recipe, video answer, shopping list, families). `04-cook.png` shows the notification prompt (risk 8). No captions are used, so the five-word rule is met. Screenshot 3 uses a still photo in place of a video, which is fine. Photo licenses: `docs/screenshots/photos/LICENSES.md`; one is unconfirmed (risk 7).
- [ ] Order agreed with Graham. The set is home, recipe, answer, cooking, shopping list, families. `docs/app-store-1.0.md:92` still lists a card scan instead of the shopping list. Graham agrees the set and order; Opus updates the file.

### Review notes and demo path
- [x] Login: none. iCloud only. `docs/app-store-1.0.md:83`.
- [ ] A numbered demo path to every feature. Not yet (risk 4). Also fix step 1: the app asks you to tap Start a family first, then enter names. Opus rewrites; Graham records the two-phone video.
- [ ] What runs on the device, what leaves it, and why. Not in the notes. Opus adds the three items from the Privacy section and the on-device list (card reading, captions, voice commands, suggested wording).
- [ ] How to delete data. Not in the notes. Add: Settings, Delete everything I've added; Family, Leave or Delete this family.
- [ ] Anything hard to find. Add: Report and Block show only on other people's content; suggested step wording needs Apple Intelligence and is hidden without it (`Services/Transcriber.swift:40`); the Live Activity appears after Start cooking; hands-free is under More while cooking.
- [ ] Safety notes. Add the plain account of moderation from risk 5.

### Security
- [ ] Security review done; no open finding of 3 or 4. Done as part of this assessment against all six sections of the standard. No finding of 4. Findings of 3 are risks 1, 2 and 3 above (compliance, not a data leak). Two findings of 2 and three of 1 describe behavior that isn't fixed yet; because this repo is public, they are in the Zusammen Review chat, not here. Summary of what holds:
  - What leaves the phone matches the privacy answer, the page and the code (list above). The guard enforces it with a self-test on PRs and in the release workflow.
  - No secrets in the repo or its history (searched for keys, certificates and profiles across recent commits). Workflows hand secrets only to the steps that need them and delete the key file (`.github/workflows/testflight.yml:50-56`, `:144-146`).
  - No dependencies, no servers, no tokens, no sign-in. Entitlements are iCloud and push only.
  - Invites are private, never a public link (`Services/CloudStore.swift:418`, `:443`; `Features/FamilyHomeView.swift:734`).
  - Recording screens say who will see the video (`Features/Recorder.swift:215`, `:311`). Web pages, card text and transcripts are handled as data (`Services/RecipeImporter.swift`, `Services/Transcriber.swift:54-62`).
  - Process gap: `docs/sonnet-log.md` has no entries, so the repo holds no record of Opus's full reviews of the sharing and deletion changes that CLAUDE.md requires. Opus records them, or reviews `CloudStore.swift` sharing and deletion once more, before the ship go.

### Build
- [ ] Built with a pinned, released Xcode. The workflows pick "the newest Xcode 26" on the runner (`.github/workflows/testflight.yml:38-42`), which is not pinned and could pick a beta. Sonnet reads the Xcode version from the upload log and pins it.
- [ ] Tests, guards and the UX audit passed on the same commit. No recorded result for `06c207a`: `build.yml` runs only on PRs and `main`, and `app/next` is 41 commits ahead of `main`. Sonnet runs `build.yml` and `walkthrough.yml` by hand on the ship commit (neither uploads anything) and records the results here.
- [x] Entitlements in the archive match what's needed: iCloud CloudKit with the Production environment and push set to production for the app; none for the extension (`.github/workflows/testflight.yml:82-108`). Live Activities are on (`project.yml:41`).
- [ ] No crash in a 24-hour window on the test build. Graham has not tested 1037. Graham uses the final test build for a day; Grok reads the crash reports.
- [ ] Tested on the oldest supported device class (iOS 18), and with and without Apple Intelligence. Graham, with the family's phones.
- [ ] Tested at the largest Dynamic Type size and with VoiceOver. The walkthrough covers largest text in a simulator; a person still needs to try VoiceOver on recording and playback. Graham.
- [x] Compiled-in dates and values: no dates. Clip limit 90 seconds (`Services/MediaTools.swift:13`), import limit 5 MB (`Services/RecipeImporter.swift:30`), report address support@tangomike.app (`Services/Safety.swift:40`).
- [ ] Native-speaker check of Spanish and German, after risks 6 and 9 are in. Graham's reader.

### Services
- [x] Servers and workers: none. CloudKit is Apple's.
- [x] Secrets: App Store Connect key and team ID are GitHub secrets, never printed.
- [x] CloudKit Production schema. Deployed, with Graham's go each time: first deploy 2026-12-01 (`docs/roadmap.md:186`); Member, CookSession and added Recipe and Clip fields 2026-12-03; dish photo, card pages and ShoppingItem 2026-12-03 about 9:31 PM ET; the invite type `cloudkit.share` 2026-12-08 (`docs/cloudkit-schema.md:35-72`). Every field the code writes was checked against that file and is in it. Nothing added since needs a schema change: thank-yous and made posts are Clip records told apart by record name (`Services/CloudStore.swift:552`, `:578`; `docs/cloudkit-schema.md:86-91`), and joined dates use the record's built-in creation date (`Services/CloudStore.swift:299`). **No further Production deploy is needed for 1.0.** Two small follow-ups, neither a deploy: Grok compares Production with the file once more, read only, before submit; Sonnet removes the stale paragraph at `docs/cloudkit-schema.md:77-78` that says Member still needs a deploy.
- [ ] What happens at 10,000 users. Not written down. The short answer: no cost to Graham, since each family's data counts against the founder's iCloud storage and the app tells the founder so (`Features/FamilySheets.swift:227`). Opus adds two lines to `docs/architecture.md`.

### Websites
- [ ] The app's site: home and support, privacy live (Grok, 2026-12-18); no terms needed (nothing sold). Open, small: `/favicon.ico` returns 404; the privacy additions above. Each site change needs Graham's go and a hand deploy by Grok.
- [ ] tangomike.app entry for Zusammen; App Store link after approval. Launch day. Grok.
- [ ] Support email reaches Graham, tested with a date. The address was confirmed 2026-12-03 (`docs/roadmap.md:91`); no dated test is recorded. Grok sends a test with "Zusammen" in the subject and Graham confirms it arrived.

### Launch day (held until approval)
- [ ] Website changes ready on a `launch-day` branch with placeholders. Sonnet.
- [ ] Campaign links. Optional for this release. Graham decides.
- [ ] Who presses Release, and when: Graham, manual release. Grok sets "Manually release this version" and stops.

## Read-only checks for Grok (after the next upload)

App Store Connect: version state, attached build number, Free Apps agreement, Small Business Program, six
screenshots in the agreed order, age rating result, storefronts, privacy answer "Data Not Collected", both URLs.
CloudKit Console: Production schema against `docs/cloudkit-schema.md`. Mail: any ITMS notice for builds 1036 or 1037.

## The verdict

**Ready after the named open items; not ready to ship at `06c207a`.** The product does what the listing says, the
privacy answer is true, the Production iCloud schema is complete with no further deploy needed, and the support and
privacy pages are live. Three things need a new build before Apple sees it: a privacy policy link and a help link in
Settings (5.1.1), a privacy manifest declaring UserDefaults, and Report and Block on "I made it" posts (1.2). The same
build should carry the reworded permission prompts and the strings that still show in English. Outside the code, the
review notes need rewriting with a two-phone screen recording, because one reviewer account cannot see asking,
answering, Report or Block; the quesadilla photo license needs confirming or the photo swapping; and the screenshots
need regenerating from the ship commit. Then Graham tests that build for a day, the native speaker checks Spanish and
German, and tests are recorded on the same commit. After that, Graham can say "ship 1.0 at [commit]".

> **Next step: Opus** turns risks 1 to 6 and 9 into Ready items and rewrites the review notes; **Sonnet** builds them,
> pins Xcode, records tests and regenerates screenshots; **Grok** runs the read-only checks and confirms the photo
> license; **Graham** tests the new build, records the review video, decides storefronts, then presses Submit for Review.
