# Master plan MH (one plan for everything)

Started 2026-11-24 at the owner's request: all phases, tasks and proposals from the roadmap are grouped into one list, numbered **MH-01** onward. Floods only (Phase E stays deleted).

- **Detail source:** [`2026-11-18-disaster-app-roadmap.md`](2026-11-18-disaster-app-roadmap.md) still holds the exact steps, files and test shapes. The "Old id" column says where to look. This file is the single list and status; it adds no new work.
- **Rules unchanged:** CLAUDE.md hard rules, TDD, no commit unless the owner asks, never push, new wording is `DRAFT`, never guess a blocked input.
- **Status words:** DONE (built and reviewed, local), BUILT (works, commit waits for the owner), READY (unblocked), BLOCKED (needs the owner input named).

## A. Done

| ID | What | Old id | Status |
|---|---|---|---|
| MH-01 | Land GISTDA flood history | Task 0 | DONE |
| MH-02 | TMD CAP feed reader and real fixtures | Task 1 | DONE |
| MH-03 | Parse one CAP file into a snapshot alert (Opus) | Task 2 | DONE |
| MH-04 | Snapshot builder and poller that keeps last good data (Opus) | Task 3 | DONE |
| MH-05 | Serve `GET /alerts`, run the poller | Task 4 | DONE |
| MH-06 | App reads alerts, ages them from `generatedAt` | Task 5 | DONE |
| MH-07 | Province boundary bundle (77 provinces) | Task 6 | DONE |
| MH-08 | Backend carries province codes | Task 7 | DONE |
| MH-09 | App province locator and matching rule (safety-critical) | Task 8 | DONE |
| MH-10 | Home shows province and area tag per notice | Task 9 | DONE |
| MH-11 | Alert detail screen | Task 10 | DONE |
| MH-12 | Alert history | Task 11 | DONE |
| MH-13 | SOS sheet opens at once, address fills in later | H2 | BUILT |
| MH-14 | Report says "not sent" before saving | H4a | BUILT |
| MH-15 | "Get directions" opens Google Maps app first | H4c | BUILT |
| MH-16 | "Posted notice" visual redesign, R0 to R10 (tokens, widgets, 5 tabs, all screens, DESIGN.md) | Phase R | DONE (device checks open) |
| MH-17 | Safety fixes found in review: stale-Safe tag, time-based staleness, HTTP deadline, clock-back and future-time, sensor age from `generatedAt`, dispose guards, replaced-notice view | R-F1 to R-F9, R-F10 a and c | DONE |
| MH-18 | Road flood layer on the map, **demo only** (grey no-data, DEMO banner, DRAFT notice) | Proposal M, M-1 to M-3 | BUILT |

## B. Open work

| ID | What | Old id | Status and blocker |
|---|---|---|---|
| MH-19 | Owner decisions that close finished work: polygons-win vs polygon-or-province; Phase B wording; 14 sp pill vs 16 sp rule; road layer wording and 500 m radius (M3, M6); R-F10(b) and (d); red banners in the SOS sheet; Thai tab labels at 1.5x; `StationStatus.fromJson` rejecting a whole snapshot on one bad time | Phase B/R/M notes | BLOCKED: owner |
| MH-20 | Ask for location when the app opens, show its age | H1 | BLOCKED: decision 15 |
| MH-21 | Home level says where it came from (far sensor is not "your area") | H3 | BLOCKED: decision 9 |
| MH-22 | Report categories: trapped, need medicine, need evacuation; decide whether "report" stays | H4b | BLOCKED: owner wording |
| MH-23 | SOS with a chosen or typed emergency (reuse MH-22 labels) | Proposal S | BLOCKED: S1 to S4 |
| MH-24 | SOS sheet order and family numbers | H5 | BLOCKED: decision 10 |
| MH-25 | Review of the Danger advice line (one string) | H6 | BLOCKED: decision 11, owner wording |
| MH-26 | Shelter status, pets, ramp, phone; more shelters | H7 | BLOCKED: decision 12 |
| MH-27 | Guide for a week indoors | H8 | BLOCKED: decision 13, owner text and two reviewers |
| MH-28 | Family check-in and 7-day checklist (plain SMS) | H9 | BLOCKED: decision 14 |
| MH-29 | Real-person phone session, five people, note in `docs/audits/` | H0 | KIT BUILT (docs/audits/2026-12-01-h0-phone-session-kit.md); owner must sign the APK and run it with five people |
| MH-30 | Host the backend behind HTTPS on Cloudflare, ops runbook, kill switch | Phase C | TEST RUN WORKING 2026-12-08 (uncommitted): owner's PC + Quick Tunnel via `backend/start_public.ps1`, `backend/RUNBOOK.md`; app ran against it. NOT permanent. OPEN: domain and Cloudflare sign-in, budget, sleep/startup settings, real station key in `stations.json` (script refuses the example key), ESP32 over HTTPS untested |
| MH-31 | Cache and rate limit `/flood-recurrence`; check what is left of the `skippedFiles` and warning-log item | Phase C | BUILT 2026-12-08 (uncommitted; reviewed, quota findings fixed; 208 backend tests): 24 h cache, per-client and global limits, 1000/day cap (owner to set from real quota), Thailand-only points, no coordinates in logs; skippedFiles already existed. Deferred: slow-request limit, server version header. OPEN: owner yes for positions leaving the phone |
| MH-32 | Push (FCM/APNs, topics by area code, coordinates never uploaded); measured latency table in About; airplane-mode drill | Phase C | BLOCKED: D2 Firebase and package approval |
| MH-33 | Verified numbers 191/199/1155, Guide expert sign-off, privacy notice and consent, data-sources page, opt-in crash reports | Phase D | BLOCKED: owner and counsel |
| MH-34 | Real per-road flood data source (none exists; layer stays demo until then) | Proposal M, M4 | BLOCKED: owner decision on source |
| MH-35 | Sensors in the field: compile and run firmware, TLS, device registry, one-season pilot beside an official gauge (sensors still raise no area alerts, D15) | Phase F | BLOCKED: hardware, site, community |
| MH-36 | Reach and release: Burmese/Lao/Khmer UI, store listings and signing, iOS Critical Alerts, PDPA review, rescue coordination only with a partner | Phase G | BLOCKED: translators, accounts, legal |
| MH-37 | First-run flow adapted from the Dribbble self-care concept (owner yes 2026-11-26): one question per screen, big Next, Skip. Steps: language, what the app is and is not (DRAFT wording). **No location step**: that stays MH-20 (decision 15). Posted-notice style, not the concept's rounded look. | New (owner request) | BUILT |
| MH-38 | UI audit 2026-11-26 (ui-ux-pro-max, from goldens): on Danger the level slab and the SOS bar are the same red and merge; separate them | UI audit #1 | BLOCKED: owner colour decision (gap in ground colour, or a darker SOS red) |
| MH-39 | Level gauge reads as four empty checkboxes: make it one continuous vertical bar with ticks and the current level marked | UI audit #2 | DONE 2026-12-01 (uncommitted; tests in home_layout_test, shell_nav_test) |
| MH-40 | Home at 1.5x text and 360 dp in Thai: title wraps to 3 lines, SOS bar ~100 dp, level word fills half the screen; shrink title and level word at large text scale (`compactTextScale`) | UI audit #3 | DONE 2026-12-01 (uncommitted; tests in home_layout_test, shell_nav_test) |
| MH-41 | Thai tab labels break mid-word at 360 dp and 1.5x (known): shorter labels or four tabs | UI audit #4, old R3 note | BLOCKED: owner wording or tab-count decision |
| MH-42 | Map sheet cramped (one clipped chip above the nav bar): draggable sheet, or at least 3 list rows at 844 dp | UI audit #5 | DONE, then reversed 2026-12-01 at owner request: sheet starts at 30% so the map is the first thing seen (3 rows no longer shown at first view) |
| MH-43 | Report choice rows are still rounded outlined boxes: make them ruled rows with a check mark, like Settings | UI audit #6 | DONE (uncommitted) |
| MH-44 | Home "official notice" tinted box on tablet: make it a ruled row with an icon; pin the tablet nav rail to the top, aligned with the title | UI audit #7, #8 | DONE 2026-12-01 (uncommitted; tests in home_layout_test, shell_nav_test) |
| MH-45 | First-run flow has no goldens: add 390x844 and 360x640 at 1.5x, Thai and English (review the PNGs, never commit blindly) | UI audit #9 | DONE (uncommitted) |
| MH-46 | Check Home source line ("Updated" wording) under real data; confirm the "T-Alert" mention in the Home advice (`home_screen.dart:384`) is fine under hard rule 10 | UI audit #10, #11 | BLOCKED: owner wording |
| MH-47 | First-run step 2 at 360x640 and 1.5x: third line ("no data is shown as no data, never as safe") is cut off behind the button bar with no scroll cue; found by MH-45 goldens. Also check the empty band above step 1 at 390x844. | MH-45 finding | DONE 2026-12-01 (uncommitted): scroll bar always drawn on the first-run body, short steps top-aligned; tests in first_run_test |
| MH-48 | Thai versions of the owner documents: H0 session kit, `OWNER_TODO`, `INPUTS_NEEDED` (owner yes 2026-12-03). Then the rest, same day: both READMEs, `DESIGN`, `PRODUCT` (new `.th.md` only, original untouched), talk outline, persona audit, redesign and before/after audits. Markdown only; the fillable PDF stays English. | New (owner request) | BUILT: `*.th.md` files are DRAFT, wait for owner review (uncommitted) |
| MH-49 | App name in title bars: show "Disaster Alert & Rescue" (the name in README and the Thai title) instead of "Disaster Alert" or the build name `disaster_app2`. Windows and Linux window titles, macOS window title and `CFBundleName`, Home English title. Phone icon labels (Android, iOS) left at "Disaster Alert": the long name would be cut off under the icon. Package name, bundle ids and `.exe` name unchanged. | New (owner request 2026-12-06) | BUILT (uncommitted; test in `home_layout_test`; macOS and Linux changes not run, no Mac or Linux here). INPUTS_NEEDED "App display name" still open |
| MH-50 | Admin dashboard for flood data: `backend/admin.py` page, `/admin`, `/admin/state`, `POST /admin/station`, `--admin` flag, `ADMIN_KEY` in `backend/.env`. Owner can see stations, readings and TMD poller health, and switch a station off (reads as "no data", never Safe). No creating or editing alerts or levels (hard rule 2). Admin page text is English, not app copy. | New (owner request 2026-12-06, scope chosen: monitor + disable) | BUILT (uncommitted; `backend/test_admin.py`, 147 backend tests pass). No TLS: key travels in clear, use `--host 127.0.0.1` or a TLS proxy (MH-30). Not yet viewed in a browser |
| MH-51 | BMA road-flood station loader for the admin panel, **demo only** (owner yes 2026-12-06): `backend/bma_flood.py` reads the BMA Drainage Department list (252 stations: FL road, TN underpass), admin sets a simulated level per station (normal/minor/moderate/severe), stored in `demo_roads`. Not served on any public route. BMA's real status is shown beside it, labelled real. | New (owner request) | BUILT (uncommitted; 160 backend tests; live page parsed: 252 stations). BMA states no reuse terms: real data to users still needs written permission (D5, MH-34) |
| MH-52 | Simulated BMA stations in the app, **by road name only** (owner yes 2026-12-06: no coordinates, so no map drawing): backend `GET /demo-roads` (only with `--admin`, only stations with a simulated level, `demo:true`), app `DemoRoadsService` + third Map sheet tab "Demo roads" (`--dart-define=DEMO_ROADS_URL=https://...`, demo mode only, https only, feed refused unless `demo:true`). Sim levels are clear/mild/severe, same classes as MH-18. All new wording DRAFT (tab, title, empty, unreachable) | Follow-up of MH-51 | BUILT (uncommitted; `test/demo_roads_test.dart`, 637 Flutter tests, `flutter analyze` clean, 162 backend tests). Demo mode is a debug build only, so release builds never show it; needs HTTPS (MH-30) for any phone. Map drawing still needs station coordinates (MH-34) |
| MH-53 | Replay a real past BMA flood moment into the demo feed: admin picks date and time, one request to BMA `/Flood/Graph/AllStation` (`waterhistoryList`, 112 stations; probed 2026-12-08, 10/05/2025 19:00 has 32 above 5 cm). Demo only, labelled as a past replay. Missing reading is no data, never clear. | New (owner request 2026-12-08) | BUILT 2026-12-08 (uncommitted; owner yes: BMA bands <=5 clear, >5-10 mild, >10 severe, demo only; 172 backend and 638 Flutter tests, reload no longer keeps replayed levels, analyze clean). Live replay of 10/05/2025 19:00: 98 usable readings, 30 flooded. App line "Past readings, not now" is DRAFT. Not viewed in the app window. BMA's current station data includes lat/lon, so map drawing (MH-34) may now be possible |
| MH-54 | Draw the simulated BMA road stations on the Map, **demo only**. Coordinates come from `floodData` embedded in BMA `/flood/` (probed 2026-12-08: 240 of 248 road codes; underpasses not matched), joined by station code and added to `GET /demo-roads`. A station without coordinates stays in the list only, never placed by guess. Icon + word + colour, same clear/mild/severe classes as MH-52; a replay stays labelled as past. New wording is DRAFT. Real data to users still needs D5 (MH-34) | Follow-up of MH-52 (owner yes to add 2026-12-08) | BUILT 2026-12-08 (uncommitted; owner go-ahead; 184 backend and 650 Flutter tests, analyze clean; reviewed, two findings fixed: camera no longer refits after the map has drawn, list shows "no data" instead of clear when the feed fails). Not viewed in the app window or on a phone. Open owner points: station pins look like the random demo road pins; new map notes use 12 sp; `test/goldens/map_offline_390x844.png` was already stale and needs a reviewed refresh |
| MH-55 | Home shows the Danger advice "อพยพไปศูนย์พักพิงทันที / Leave for a shelter now." when only a community sensor is Danger, which looks like an evacuation order (hard rule 2). Wording is the owner's: do not change without a decision | Seen in testing 2026-12-08 | TODO: waits for the owner's decision |
| MH-56 | Saved reports usable later for an insurance claim, offline. Proposed design: (1) copy the photo out of the temporary cache into app storage on save (today the OS may delete it); (2) one unreadable stored report must not hide or overwrite the others; (3) save the time as UTC, show Bangkok time; (4) tap a saved report to see it in full; (5) share its text and photo through the phone's share sheet (`share_plus`, already installed; no PDF, no new package), never saying it was sent or received. A future official channel sends the same saved report after it is saved; nothing is built for it now. New wording DRAFT. No claim about what insurers accept. | New (owner request 2026-12-08), builds on MH-14 | BUILT 2026-12-08 (uncommitted; owner yes). Decided: shared text has the address only, coordinates never leave the phone (shared photos are redrawn without metadata); up to 5 photos; delete with confirm. Reviewed, findings fixed; 710 Flutter tests, analyze clean. All new wording DRAFT. Not run on a phone. Open: wording; shared photos are PNG, about 4 to 5 MB each, so 5 may be too big for email; photos of reports saved before this stay in the temporary cache; on iOS, stored photos (may carry GPS) would go into iCloud backup; `test/goldens/report_390x844.png` needs a reviewed refresh |
| MH-57 | Map is blank grey when the saved position is outside the bundled Bangkok pack: the camera fits to it and the recenter button goes there. Leave such a position out of the fit and recenter on the area centre. Distances and the "you are here" mark are unchanged; no new wording. | New (owner yes 2026-12-08) | BUILT 2026-12-08 (3 tests in `map_screen_test`, reviewed, checked on the iOS Simulator). The recenter tooltip still says "Back to your position" when it goes to the area centre: owner wording |
| MH-58 | A phone that ran the earlier uncommitted 19-venue shelter list keeps it forever, because its ids look like a downloaded list. Treat those 19 ids as a retired bundled list and replace it at launch; other lists are still kept. | New (owner request 2026-12-08) | BUILT 2026-12-08 (`test/shelter_seed_test.dart`, reviewed; owner's iPhone 15 Pro Max went from 19 to 111 saved shelters) |
| MH-59 | Tapping a map pin does nothing on phones: the map package keeps touches away from marker widgets. Match the map's own tap to the pin under it (`services/pin_hit.dart`), so shelter pins open the existing detail sheet and sensor and demo road pins show their name; dragging on a pin still moves the map. No new wording. | New (owner request 2026-12-09) | BUILT 2026-12-09 (`test/pin_hit_test.dart`; shelter pin checked on the iOS Simulator). The bundled list has no capacity for any shelter and a phone number for only 19, so the sheet can show no more than that |

## C. Order of work

1. MH-19 and the commit of BUILT items (MH-13 to MH-15, MH-18): owner's call.
2. MH-30, then MH-31 (the real warning path; everything else matters less without it).
3. MH-29 in parallel (needs no code).
4. Decision-gated app tasks MH-20 to MH-28, each turned into exact steps (writing-plans skill) only when its decision is answered.
5. MH-32, MH-33, then MH-35 and MH-36.
6. UI audit fixes (any time, small, one commit each): MH-39, MH-40, MH-43, MH-44, MH-42, MH-45; MH-38, MH-41, MH-46 wait for the owner.

## D. Release gate (from CLAUDE.md)

Not ready to ship until: 191/199/1155 confirmed (MH-33), Guide signed off (MH-33), privacy notice (MH-33), deployed HTTPS backend (MH-30), `PRODUCT.md` brought up to date by the owner.
