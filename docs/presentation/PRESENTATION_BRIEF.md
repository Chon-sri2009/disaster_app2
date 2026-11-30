# Presentation brief (input for a slide-making AI)

Hand this whole file to the AI that will build the slides. It is self-contained: facts, story, slide-by-slide content, limits and wording rules. Written 2026-11-23 from the project roadmap, CLAUDE.md and the code. The AI should not need to read the repository.

## 1. Job to do

Build a slide deck of **13 slides** (plus an optional appendix) about the project **Disaster Alert & Rescue**, a Thai-first flood warning app. The deck explains what it is, what is built, what is proven, and what is blocked, so the audience can unblock the project.

- **Deliverable format:** the AI's choice (PPTX, Google Slides or HTML). Keep text editable.
- **Language:** English on slides. Thai appears only where this brief quotes it. Do not translate or invent Thai text.
- **Audience (assumed, confirm with the presenter):** the project owner, possible partners, reviewers and funders. Mixed technical level, so no code on slides.
- **Length:** about 10 to 12 minutes. One idea per slide. Speaker notes below each slide are what the presenter says.
- **Tone:** plain, honest, calm. This is a safety product. No hype, no "revolutionary", no "AI-powered", no emoji.

## 2. The one-sentence message

The app and its server are built and tested, but **no real person can be warned yet**, because the server is not on the internet, there is no push notification, and several safety texts need the owner's or an expert's sign-off. The next step is to choose the hosting route.

## 3. Facts that must not be changed

Use these exactly. If a number is not listed here, do not invent it.

| Fact | Value |
|---|---|
| Product | A Flutter phone app for floods in Thailand (Bangkok first), a small Python backend, ESP32 water-level sensors |
| Languages | Thai default, English second |
| Alert levels | Safe, Watch, Warning, Danger. Each is icon + word + colour |
| Screens | Home, Map, Call, Report, Guide, plus Settings, About, alert detail, alert history |
| Shelters on map | about 110 (Bangkok) |
| Official alert source | Thai Meteorological Department (TMD) CAP feed. The only source with an explicit reuse statement |
| Province data | 77 provinces, COD-AB boundaries, licence CC BY-IGO |
| Flood history | GISTDA flood-history data ("this spot has flooded before" card) |
| Backend | Python standard library only, SQLite, one process. Endpoints: ingest (signed readings), snapshot, health, alerts, flood-recurrence |
| Tests, re-run 2026-11-23 | `flutter analyze` clean; 599 Flutter tests (CI set); 134 backend tests |
| Test re-run | 2026-11-23, both suites pass (599 Flutter, 134 backend) |
| Code state | Branch `redesign-public-notice`, 50 commits, last `2f23a3f`, **not pushed**. Uncommitted: a demo-only road flood layer on the Map and some document updates |
| Shelter data | 111 shelters in the bundled list; only 19 have a phone number; none has an open/full status |
| Road flood layer | **Demo only** (debug builds): 12 real road lines, random sample states every minute, DRAFT wording, no real data source. Not a finished feature |
| Future plan | Nine items on slide 11, none built (the project summary lists ten; the tenth, the SOS sheet opening at once, is already built). Every one needs the owner's wording or yes |
| Simulated persona audit | 2026-11-19, 100 simulated Bangkok residents, readiness **35/100, blocked**. Reasoned from the code, not real user research |
| Host | Cloudflare chosen; the deploy route is undecided |
| Out of scope | Other hazards (PM2.5, earthquake, landslide, heat, fire). Floods are the focus |

### Claims the deck must NOT make

- Do **not** say the app is faster than official channels. That is the goal, not a measured result. The delay from "feed sent" to "shown on phone" has not been measured (it needs the hosted server).
- Do **not** say sensors are accurate or working in the field. The firmware has never been compiled or run on hardware, and no season of comparison with an official gauge exists.
- Do **not** say the app issues warnings or evacuation orders. It shows official alerts and labelled observations only.
- Do **not** show any government emblem, name or look. Never use the names "T-Alert" or "Thai Disaster Alert". Nothing that implies endorsement.
- Do **not** present golden screenshots as proof of correctness (see section 7).
- Do **not** show or describe the Map's road flood colours as real flooding or as a finished feature. It is a demo-only layer with random sample data and DRAFT wording; there is no real per-road source yet. If shown at all, label it "demo".
- Do **not** give first-aid, evacuation or safety advice on a slide.
- Do **not** quote the 191, 199 or 1155 emergency numbers as verified. They are unconfirmed. (1669 and 1784 may be named as examples of lines in the Call tab.)

## 4. Story spine

1. Official warnings arrive late and on screens people are not watching.
2. We built an app that tells a person about a warning for **their location**, works with no signal, and never says "Safe" when it does not know.
3. Here is how it works, and the rules it never breaks.
4. Here is what is done and what is proven, and what is not.
5. Here is what we need from the owner, and the road after that.
6. Here is what we want to add next (the future development plan), and what each item waits for.

## 5. Slide-by-slide content

Each slide: **Title**, **On-slide text** (keep short), **Visual**, **Speaker notes**.

### Slide 1: Title
- **On-slide:** "Disaster Alert & Rescue" · "A Thai-first flood warning app that works offline and never says 'Safe' when it does not know." · "Flutter app · Python backend · ESP32 sensors" · date 2026-11-23.
- **Visual:** type only, or the Home screen band in the Danger state.
- **Notes:** Introduce the goal in one breath: warn people in Thailand about floods faster than slow channels, even offline.

### Slide 2: The problem
- **On-slide:** Three bullets: warnings arrive late and often on screens nobody is watching · people in a flood are scared, one-handed, low battery, weak or no signal · goal: tell a person about a warning for **their location** faster than they would otherwise hear it.
- **Visual:** simple three-icon row (clock, phone with weak signal, map pin).
- **Notes:** State the success test: a frightened person finds the alert level and the SOS button in under two seconds, with no signal.

### Slide 3: What the app does
- **On-slide:** Five cards: Home (big alert band for the user's area, place in words, hold-to-SOS, nearest shelter, area-tagged official notices) · Map (offline Bangkok map, about 110 shelters, community-sensor markers) · Call (one-tap emergency lines; the user always presses the final call or send) · Report (photo, location, note, saved on the phone only, says so before saving) · Guide (offline first-aid and evacuation topics, in the owner's wording).
- **Visual:** the five screens as phone mockups, if screenshots are available; otherwise five cards.
- **Notes:** Mention Thai default with an English switch, day and night themes, works at 1.5× text size.

### Slide 4: Every state is icon + word + colour
- **On-slide:** the four tiers as tags: ✓ Safe · ◔ Watch · ▲ Warning · ✖ Danger. Bullets: never colour alone · tap targets at least 48 dp, text at least 16 sp · offline is a normal state, never red · stale, offline, faulty or missing data is **"no data"**, never Safe.
- **Visual:** the four tags side by side, large.
- **Notes:** Explain why: colour-blind users, glare, night use. The "no data" state is the key safety idea.

### Slide 5: How it works
- **On-slide:** two flows. (1) ESP32 sensors → signed POST → Python backend → HTTPS JSON → phone app. (2) TMD official CAP feed → poller → alerts snapshot → phone app. Bullets: backend is Python standard library only, SQLite, one process · the phone caches every snapshot and shows how old it is · if the poller dies, the snapshot's own timestamp ages and the app says "may be out of date".
- **Visual:** a simple left-to-right diagram, two lanes merging at the phone.
- **Notes:** The app ages data from the data's own timestamp, not from when it was downloaded, so a dead poller cannot look fresh. Sensors send readings signed with a per-device key; the server re-checks range, jumps and stuck values; a silent or faulty sensor becomes "unknown".

### Slide 6: Rules that never bend
- **On-slide:** four cards: Never a false Safe (only an official alert can raise a level) · Observations, not orders (sensors say "community sensor, not an official gauge"; no official warnings or evacuation orders) · The owner owns the words (safety text is never reworded; new text is marked DRAFT) · Privacy (keys stay on the server; GPS stays on the phone unless approved).
- **Visual:** four equal cards.
- **Notes:** Mention also: no government look or name; no new packages or services without the owner's yes. Sensors do not raise area alerts until a season of comparison data exists.

### Slide 7: Where we are
- **On-slide:** Two columns.
  - **Done and tested:** app with 5 tabs, 4 tiers, SOS, offline map · sensor backend with signed readings · official TMD alerts end to end (Phase A) · province targeting, alert detail and history (Phase B) · "Posted notice" visual redesign (Phase R) · stale-data and clock-change safety fixes.
  - **Not done:** backend not on HTTPS, so nobody can be warned yet · no push notification · no location request at app open · sensors never run on real hardware · Guide has no expert sign-off; 191/199/1155 unconfirmed.
- **Visual:** two columns, ticks left, open circles right.
- **Notes:** Lead with the right column being the real story. Phases are the roadmap's names; do not explain them in depth.

### Slide 8: Proof, honestly
- **On-slide:** big numbers "599 · 134" with caption "Flutter tests (CI set) · backend tests, re-run 2026-11-23". Bullets: both suites pass; `flutter analyze` clean · **Not proof:** screenshots, firmware, a real phone, a live TMD run behind HTTPS · simulated audit of 100 Bangkok residents: **35/100, blocked** (code-based reasoning, not user research).
- **Visual:** the two numbers, then a short "not proof" list.
- **Notes:** Say plainly that the 35/100 is a simulation and a real five-person phone session is still owed. The main reason it scores low: there is no warning path in a release build.

### Slide 9: What we need from the owner
- **On-slide:** a table, Input → Unblocks. Backend host, route, budget (Cloudflare chosen) → any real use · confirm 191, 199, 1155 → release · two expert reviewers for the Guide (medical, disaster management) → release · app name, data controller, privacy notice → store release · yes to ask for location at launch → nearest shelter on first open · SOS order, Danger advice line, shelter data, week-indoors guide → panic-readiness tasks · decide how to handle address lookup (GPS goes to OpenStreetMap) → privacy notice.
- **Visual:** the table, with the first row highlighted.
- **Notes:** The first row blocks everything else. Fourteen decisions are tracked in the project; these seven are the headline ones.

### Slide 10: What comes next
- **On-slide:** numbered list. C. Hosting and delivery: HTTPS, kill switch, live TMD run, latency table, then push · H. Panic-readiness: location at launch, per-area level, SOS order, shelter status · D. Trust: verified numbers, expert sign-off, privacy notice · F. Sensors in the field: hardware, a season beside an official gauge · G. Reach: more languages, store release. Footnote: other hazards are out of scope by decision.
- **Visual:** a horizontal five-step track, step C highlighted as "first".
- **Notes:** Phase C is first because without a deployed HTTPS backend nobody is warned. Only after it can the delay "feed sent to shown on phone" be measured.

### Slide 11: Future development (what we want to add)
- **On-slide:** four groups, short lines. Mark each line "needs owner" where it says so.
  - **Warn sooner:** push notifications by province, so the app does not have to be open (needs the owner's yes on Firebase, and the HTTPS backend first) · ask for location at launch and show how old it is, so a fresh install shows the nearest shelter and area notices (waits for the owner's yes) · a "Home level near you" rule, so Danger never shows on a dry street and Safe never at a flooded door.
  - **Help in the moment:** SOS where the person can pick or type the kind of emergency, and the call, SMS and share carry it (needs the owner's category wording) · report labels "trapped / need medicine / need evacuation" (owner's wording) · "shelter in place for a week" guide section and a family "I am OK" message (owner's wording and expert review).
  - **Know more:** a real road-flood map (green clear, orange mild, red impassable) fed by river-level data such as HII or RID, instead of today's demo layer · shelter details: open or full, pets, ramp, phone (today only 19 of 111 shelters have a phone number and none has a status; needs a data source from the owner).
  - **Reach more people:** Burmese, Lao and Khmer interface (needs native translators and extra fonts).
- **Visual:** four columns of short lines, an open-circle marker on each line (none is built yet), "needs owner" as a small tag. Do not use the demo road screen as a picture of this feature.
- **Notes:** Say the first item is the biggest gap and the real answer to the core pain point: a warning app that has to be open is weak. One item is already built: the SOS sheet now opens at once and fills the address in later; mention it as done, not as future. Every line needs the owner's wording or decision before it is built; nothing here is promised. The road-flood colours exist today only as a demo with random data and draft wording; there is no real per-road data source yet, so never present them as live flooding. Other hazards (PM2.5, earthquake, landslide, heat, fire) stay out of scope by decision.

### Slide 12: How we build
- **On-slide:** three bullets: three model tiers (Opus advises on hard tasks and reviews safety-critical code; Sonnet implements; Haiku does lookups) · test first, small commits, nothing committed or pushed without the owner's ask · work stays inside the roadmap; new ideas get the owner's yes first.
- **Visual:** minimal; a three-step loop (test, code, review).
- **Notes:** Optional slide; drop it for non-technical audiences.

### Slide 13: Close
- **On-slide:** "The app is built. The road to real users is not." · "Next step: choose the hosting route, so a real warning can reach a real phone."
- **Visual:** type only.
- **Notes:** End on the single ask.

### Optional appendix (only if the audience is technical)
- A1: data contracts in plain words: the sensor snapshot lists stations with a level band and the time of the last reading; the alert snapshot lists current official alerts with level, headline, times, references and polygons, and the time it was generated.
- A2: what counts as a visible alert: status "Actual", not cancelled, not replaced by a newer notice, not past its expiry (6 hours if the notice gives none, and the app says "no expiry given").
- A3: matching: a polygon decides if present; province codes are used only for alerts with no polygon (open owner decision).
- A4: the demo road flood layer: four classes, each with icon, word, colour and line style; grey means no data and is never green; a green road with flooding within 500 m (a draft figure) shows a notice; it exists only in debug builds and is labelled demo. There is no real per-road data source yet.

## 6. Design guidance for the slides

- Calm and flat. Dark text on a warm off-white background, with a dark-mode variant. Sans-serif; Sarabun if available (it handles Thai). No gradients, shadows or stock photos of disasters.
- Every status uses icon + word + colour, in the slides too. Suggested colours: Safe green, Watch amber, Warning orange, Danger red. Check contrast at least 4.5:1.
- Body text at least 24 pt on slides. Maximum five bullets per slide.
- Where a screenshot would help, use real app screens. Do not mock up fake data that looks live; label any demo data "demo".
- Slide numbers on. Alt text on every image.

## 7. Assets

- App screenshots: the repository folder `test/goldens/` holds review PNGs. They are rewritten by the test run and are screenshots, not comparisons. They are fine as illustrations, but check they match the current design before use.
- Finished PDF decks for reference, both **13 slides** with the "Future development" slide as slide 11: `docs/presentation/disaster-app-deck.pdf` (English) and `docs/presentation/disaster-app-deck.th.pdf` (Thai; unreviewed translation). The new deck may replace both.
- Attribution to show on a credits or appendix slide if boundaries or flood data are shown: province boundaries COD-AB, CC BY-IGO; official alerts from TMD CAP; flood history from GISTDA.

## 8. Glossary (for the AI)

- **CAP:** Common Alerting Protocol, the standard format for official alerts. TMD publishes alerts in it.
- **TMD:** Thai Meteorological Department. **GISTDA:** Thai space and geo-informatics agency (flood-history data).
- **Snapshot:** one JSON file the server publishes; the phone downloads and caches it.
- **Stale:** data older than its allowed age; shown as "no data" or "may be out of date", never as Safe.
- **SOS hold:** the user presses and holds a bar to avoid accidental triggering; it opens call, SMS and share options. The user always presses the final send.
- **DRAFT:** new wording not yet approved by the owner.
- **Push notification:** an alert the phone shows even when the app is closed. Not built; it needs a Firebase project and the owner's yes.
- **HII, RID:** Thai river and water agencies whose river-level data the roadmap lists as allowed flood inputs. Not connected yet.
- **Road flood layer:** colours on Map roads (grey no data, green clear, orange mild, red severe). Demo only today.
- **Shelter in place:** staying at home through a flood instead of evacuating; the guide section for it needs the owner's wording and expert review.

## 9. Questions the presenter should answer before the deck is final

1. Who is the real audience, and how long is the slot? (This brief assumes owner, partners and reviewers, about 10 to 12 minutes.)
2. Should slide 12 (how we build) and the appendix be included?
3. Is it fine to show the "35/100, blocked" simulated audit result externally?
4. Any logo or app name approved for the title slide? (None is approved; do not invent one.)
5. Should slide 11 (future development) list all nine items, or only the top three (push by province, location at launch, SOS with a chosen emergency)? For a funder audience keep all four groups; for the public keep "warn sooner" and "help in the moment".
6. May the demo road screen appear at all? If yes, it must carry a visible "demo" label.
