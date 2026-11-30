# Disaster Alert & Rescue: Project Summary

*For the owner and anyone new to the project. Written 2026-11-23 from the roadmap, CLAUDE.md and the code. Numbers are from the last recorded runs; see "How sure are we" at the end.*

## In one paragraph

A Thai-first phone app (Flutter) that warns people in Thailand about **floods** faster than the slow official channels, keeps working with no signal, and never says "Safe" when it does not know. It is backed by a small Python server and by cheap ESP32 water-level sensors. Today the app, the server and the official-alert pipeline are built and tested. **What is missing is the road to real users:** the server is not on the internet yet, there is no push notification, and several safety texts need your wording or an expert's sign-off.

## Who it is for

Residents of flood-prone areas (Bangkok first) and rescuers. Often frightened, outdoors at night or in rain, one hand free, low battery, weak or no signal. Thai is the main language, English the second. Some are elderly or have low vision.

**Success test:** a frightened person finds the alert level and the SOS button in under two seconds, with no signal.

## What the app does today

| Screen | What it gives the user |
|---|---|
| **Home** | The alert level for their area as a large band (Safe / Watch / Warning / Danger, each with icon + word + colour), their place in words, a press-and-hold SOS bar, nearest shelter, official notices tagged with the area they apply to |
| **Map** | Offline Bangkok map (bundled), about 110 shelters, community-sensor markers. **Demo only (debug builds):** a road flood layer, see below |
| **Call** | One-tap list of emergency lines (1669, 191, 1784 and others); the user always presses the final call or send |
| **Report** | Photo + location + note, saved **on the phone only** (the screen says it is not sent) |
| **Guide** | Offline first-aid and evacuation topics (your wording) |
| Settings, About | Language, data sources and credits, disclaimer (draft) |
| Alert detail and history | Full text of an official notice; a log of notices that have ended |

**Road flood layer (demo only, added 2026-11-23, Proposal M in the roadmap).** On the Map, 12 real OpenStreetMap roads near Democracy Monument are coloured grey (no data), green (clear), orange (mild flooding) or red (severe), each with an icon, a word and a line style. A green road with flooding within 500 m shows a DRAFT notice ("stock up on food and avoid the area"). New random states appear every minute under a "DEMO: sample road data, not real" banner. It exists only in a debug build with no live data link; a live or release build has none of it. There is **no real road-flood data source yet** (decision M4), so this proves the screen, not the facts. The 500 m radius and every new line of text are DRAFT for you to approve.

Also: a "this spot has flooded before" card from GISTDA flood-history data; Thai or English throughout; day and night themes; works at 1.5× text size.

## How it works

```
 ESP32 water sensors ──signed POST──►┐
                                     ├─► Python backend ──HTTPS JSON──► Phone app
 TMD official CAP alert feed ──poll─►┘   (stdlib only,                  (caches everything,
                                          SQLite)                       shows how old it is)
```

- **Sensors** send readings signed with a per-device key. The server re-checks range, jumps and stuck values. A silent or faulty sensor becomes "unknown", never "Safe".
- **Official alerts** come from the Thai Meteorological Department (TMD) CAP feed, the only source with an explicit reuse statement. The server turns each alert into one clean snapshot: Actual alerts only, cancellations and updates applied, polygons and province codes attached. If the poller dies, the snapshot's own timestamp ages and the phone says "may be out of date".
- **The phone** matches alerts to its location (by polygon, or by province when the alert has no polygon). Only an official alert can raise the level. Sensors show up as "community sensor, not an official gauge" and do not raise area alerts yet.

## The rules that never bend

1. **Never a false "Safe".** Stale, offline, faulty or missing data is "no data".
2. **Observations, not orders.** The app never issues an official warning or an evacuation order.
3. **Wording is yours.** Safety, first-aid and advice text is not reworded by us. New text is marked DRAFT until you approve it.
4. **Secrets stay on the server.** No API key in the app or in logs.
5. **GPS stays on the phone** unless you approve otherwise (open question below).
6. **Offline is normal, never red.** Every state is icon + word + colour; buttons at least 48 dp; text at least 16 sp.
7. **No official look or name.** No government emblems, no "T-Alert" naming.
8. **No new packages, no Firebase/push, no new services** without your yes.

## Where we are

**Done and tested**
- App: five tabs, Thai/English, four alert tiers, SOS hold, offline map, shelters, reports, guide.
- Server: sensor ingest and snapshot, GISTDA flood history, TMD alert pipeline with real recorded fixtures.
- Phase A (official alerts end to end) and Phase B (province targeting, alert detail, alert history).
- Phase R: visual redesign "Posted notice" (flat, ruled, no shadows, Sarabun only, nothing under 16 sp).
- Safety fixes found in review: stale sensor and alert data now age on a timer, work after the phone clock moves, and survive a hung network read.
- Panic-readiness fixes: SOS sheet opens at once; Report says "not sent" before saving; map labels follow the app language.

**Not done**
- The server is not deployed behind HTTPS (host chosen: Cloudflare; the route is undecided). Until then **no one can actually be warned.**
- No push notification when the app is closed.
- The app does not ask for location when it opens, so before SOS or Report is used it shows no nearest shelter.
- Sensors have never run on real hardware (firmware not yet compiled), and no season of comparison with an official gauge exists.

A simulated audit of 100 Bangkok residents (2026-11-19, reasoned from the code, not real user research) scored readiness for a real flood at **35/100, blocked**, mainly because there is no warning path in a release build. A five-person phone session with real people is still owed.

## What only you can unblock

| # | Decision or input | Unblocks |
|---|---|---|
| 1 | Backend host, route, budget, who deploys (Cloudflare chosen; route open) | Any real use |
| 2 | Confirm 191, 199, 1155 from an official page or a phone call | Release |
| 3 | Two expert reviewers for the Guide (medical, disaster management) | Release |
| 4 | App name, publisher, contact, data controller; privacy notice | Store release |
| 5 | Approve asking for location at app open (task H1) | Nearest shelter on first launch |
| 6 | Home level: show sensor level as "nearest sensor, distance" or keep as is (D15) | Task H3 |
| 7 | SOS sheet order (1669 vs 1784) and family numbers for SMS | Task H5 |
| 8 | Rewrite the Danger advice line ("Leave for a shelter now" reads like an order) | Hard-rule-2 conflict |
| 9 | Shelter status data source (open/full, pets, ramp, phone) | Task H7 |
| 10 | Guide section for a week indoors; family check-in; 7-day checklist | Tasks H8, H9 |
| 11 | Nominatim: address lookup sends GPS to OpenStreetMap; self-host, proxy, or disclose | Privacy notice |
| 12 | Update `PRODUCT.md` (stale on packages, offline tiles, push) | Agents read it as law |
| 13 | Approve new DRAFT Thai wording on Home tags, alert detail and history; pill text 14 sp vs the 16 sp rule | Phase B/R sign-off |
| 14 | Pilot area and size; agency permission letters; Firebase project | Phases C, F, G |
| 15 | Road flood layer: approve the DRAFT wording and the 500 m radius (M3, M6); name a real per-road data source (M4); decide whether the notice may also say "motorcycles avoid" | Taking the layer out of demo |

## What comes next (in order)

1. **Phase C: hosting and delivery.** Put the backend on HTTPS, add a kill switch and rate limit, run live against TMD, measure delay from "feed sent" to "shown on phone". Then push.
2. **Phase H: panic-readiness.** H1 (location at launch) after your yes; H3–H9 as you answer decisions 6–10.
3. **Phase D: trust.** Verified numbers, expert sign-off, privacy notice.
4. **Phase F: sensors in the field.** Compile the firmware, run on hardware, a season beside an official gauge.
5. **Phase G: reach.** More languages, store release; rescue coordination only if a partner will really respond.

Out of scope by your decision: other hazards (PM2.5, quake, landslide, heat, fire).

## Future development (feature wish list, owner's order)

Nothing below is built yet unless it says so. Numbers in brackets point to the roadmap (`docs/superpowers/plans/2026-11-18-disaster-app-roadmap.md`); "decision" numbers are the roadmap's section 1.6, not the table above.

1. **Push notifications by province (Phase C).** A warning app that has to be open is weak. This is the biggest feature gap and what the core pain point (beating slow official alerts) needs. *Needs your yes on Firebase (D2), and the HTTPS backend first.*
2. **Ask for location at launch and show how old it is (Task H1).** Today the app does not know where you are until you press SOS or Report, so a fresh install has no nearest shelter and no area-matched notices. *Waits for your yes (roadmap decision 15).*
3. **SOS sheet opens at once (Task H2).** Already built and committed (the sheet shows call buttons immediately and fills the address in later). Listed here only because the roadmap box is still unticked.
4. **SOS with a chosen or typed emergency (new, Proposal S in the roadmap).** When the user presses SOS they can select the kind of emergency (or type a short note), and the call, SMS and share message carry it. *Needs your wording for every category and a decision on which line each category suggests (S1 to S4).*
5. **A "Home level near you" rule (Task H3, decision 9).** The level is now the worst sensor anywhere in Bangkok under a header saying "your area", which can show Danger on a dry street and Safe at a flooded door.
6. **"Shelter in place for a week" Guide section and a family "I am OK" message (H8 and H9).** The audit's personas mostly stayed home. *Guide text needs your wording and expert review.*
7. **Shelter details: open or full, pets, ramp, phone (H7).** Only 19 of 111 shelters have a phone number and none has a status. *Needs a data source from you; the app will not guess.*
8. **Report category "trapped / need medicine / need evacuation" (H4b).** Reports stay on the phone, so labelling them clearly matters more than adding categories. *Category wording is yours.*
9. **A real road-flood data source (Proposal M, M4).** The road layer is demo-only today. A real one would need, for example, river-level inputs from HII or RID, which the roadmap already lists as allowed flood inputs. Also needed: real per-road geometry distance (the demo compares vertices only), your wording for the nearby-flood notice and the 500 m radius, and a rule for how old road data may be before it shows as "no data".
10. **Burmese, Lao and Khmer UI (Phase G).** *Needs native translators and extra fonts.*

Out of scope by your decision: other hazards (PM2.5, quake, landslide, heat, fire).

## How we work

Subagent-driven in three tiers: Opus for design and safety-critical logic and the final review; Sonnet implements; Haiku does lookups and boilerplate. From Phase B on, Opus advises and Sonnet implements. Every task is test-first (failing test, minimal code, passing test). Nothing is committed unless you ask, and nothing is pushed.

## How sure are we

- **Verified at last record:** `flutter analyze` clean; 599 Flutter tests (the CI set, which excludes the screenshot file) and 134 backend tests, both re-run 2026-11-23: all pass. (Earlier documents said 115 Flutter tests; that figure was wrong.)
- **Not verified:** golden screenshots are rewritten by the test, not compared, so they are not proof; firmware never compiled; no run on a real phone; the live TMD feed has not been run behind HTTPS; the road flood layer has not been seen on a phone or on the real MapLibre path.
- **Git:** branch `redesign-public-notice`, 50 commits, last `2f23a3f`, not pushed. **Uncommitted:** the demo road flood layer (new files and edits to `map_screen.dart`, `app_tokens.dart`, `desktop_vector_map.dart`), a fix in `lib/main.dart` that silences the map's harmless "Cancelled" tile errors, a rewritten map screenshot (`test/goldens/map_offline_390x844.png`, review before committing), and these document updates.

*Sources: `docs/superpowers/plans/2026-11-18-disaster-app-roadmap.md` (the plan), `CLAUDE.md`, `docs/audits/2026-11-19-bangkok-flood-persona-audit.md`, `docs/OWNER_TODO.md`.*
