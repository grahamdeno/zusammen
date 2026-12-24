# CloudKit schema (first build)

Container: `iCloud.com.grahamdeno.zusammen`. All family data lives in a custom record zone named `Family-<UUID>` in the
founder's **private** database, shared with the family through one zone-wide `CKShare` (`publicPermission = none`,
participants invited privately with read and write). Other members reach it through their **shared** database.
Nothing goes to the public database.

TestFlight and App Store builds use the **Production** environment, where record types can't be created on the fly.
The types below are created in **Development**, then deployed to Production. **Deploying to Production can't be
undone**: fields can be added later but never removed or retyped.

| Record type | Field | Type | Notes |
|---|---|---|---|
| `Family` | `name` | String | One record per family, record name `family` |
| `Recipe` | `title` | String | |
| | `story` | String | Optional |
| | `ingredients` | String | One ingredient per line |
| | `cookName` | String | What the family calls the cook |
| | `cookID` | String | The cook's iCloud user record name |
| | `card` | Asset | Optional photo of the original card (JPEG) |
| | `copyOf` | String | 1.1, optional: on a copy in another family, the ID of the recipe first copied. Not in the production schema yet; the app copies without it until Graham's go to deploy it |
| `Step` | `recipe` | Reference | To `Recipe`, delete self |
| | `position` | Int(64) | 1, 2, 3… |
| | `text` | String | |
| `Clip` | `recipe` | Reference | To `Recipe`, delete self |
| | `step` | Reference | To `Step`, delete self |
| | `authorName` | String | |
| | `authorID` | String | iCloud user record name |
| | `caption` | String | Caption, or the whole note when there's no video |
| | `video` | Asset | Optional MP4 (HEVC), at most 90 seconds, 1080p |

| `Member` | `userID` | String | iCloud user record name; record name `member-<userID>` |
| | `name` | String | What the family calls this person |
| | `photo` | Asset | Optional square JPEG profile picture |

### December 2026 update (deployed to Production 2026-12-03, Graham's go)

| Record type | Field | Type | Used for |
|---|---|---|---|
| `Member` (new) | `userID`, `name` | String | Profile pictures |
| | `photo` | Asset | |
| `CookSession` (new) | `recipe` | Reference | Cook along: "Dad is cooking the pot roast, step 3" |
| | `cookID`, `cookName` | String | |
| | `step`, `done` | Int(64) | |
| `Recipe` (add) | `questionsOff` | Int(64) | The cook turns questions off |
| | `sourceURL` | String | Imported recipe's web page, kept quietly |
| | `adaptedFrom` | String | "Make my version" links back to the original |
| `Clip` (add) | `pinned` | Int(64) | "Watch this first" |
| | `hidden` | Int(64) | The cook hides a question from the step |
| | `transcript` | String | Captions, made on the phone |

### The invite record type (deployed to Production 2026-12-08 about 4:55 PM CT, Graham's yes, Grok)

`cloudkit.share` is CloudKit's own type for invites. Production refused every invite ("Cannot create new type
cloudkit.share in production schema") because no invite had ever been made in Development before the first deploy,
and TestFlight builds always use Production. A one-off ad hoc build on Graham's iPhone (`devbuild.yml`) made one in
Development; Grok then deployed the type with its nine built-in fields and three security roles, nothing else.
Families started before this have no invite yet; the app makes one the first time the founder taps Invite.

### Second December update (deployed to Production 2026-12-03 about 9:31 PM ET, Graham's yes, Grok)

| Record type | Field | Type | Used for |
|---|---|---|---|
| `Recipe` (add) | `dishPhoto` | Asset | Photo of the finished dish, shown at the top |
| | `cardPages` | Asset (list) | Every page of a scanned card |
| `ShoppingItem` (new) | `name`, `unit` | String | The family's shared shopping list |
| | `quantity` | Double | |
| | `checked` | Int(64) | |
| | `recipes` | String | Recipe titles joined by "\|" |
| | `addedByName` | String | |

Grok confirmed Production matches this table exactly, with no indexes and the standard security roles for
`ShoppingItem`. The shared shopping list, dish photo and multi-page cards now work for everyone on build 1011 or later.

The app never writes these fields in the same save as the older ones, so everything that worked before keeps working
until the deploy; the newer features show a plain "needs the next iCloud update" message instead.

`Member` was added on 2026-12-01 for profile pictures. It needs a second deploy to Production (Graham's go); until then
the app keeps your picture on your own iPhone and explains that the family will see it after the update.

A person can belong to several families: one zone per family they started (private database) and every family zone
shared with them (shared database). Each family has its own zone-wide share.

No indexes are needed: the app reads the zone with `recordZoneChanges`, not queries. The app also saves one database
subscription per person (`family-private` for the founder, `family-shared` for members) for notifications.

### "I made it" posts (2026-12-11, no schema change)

A finished cook can post a photo or video to the recipe. It's a `Clip` whose record name starts `made-photo-`,
`made-video-` or `made-answer-` (the cook's reply), with `recipe` set and **no `step`**, so editing steps never deletes
it. A photo is a JPEG in the `video` asset field. The app keeps these apart from step questions and answers. Builds
before 1026 skip them because they have no step.
