# H0 phone session kit (MH-29), real-person test of the Bangkok flood scenario

*Thai version (DRAFT): [2026-12-01-h0-phone-session-kit.th.md](2026-12-01-h0-phone-session-kit.th.md).*

Owner runs this. No code. Source: Task H0 in `docs/superpowers/plans/2026-11-18-disaster-app-roadmap.md` and predictions F1, F4, F5, F8 in `docs/audits/2026-11-19-bangkok-flood-persona-audit.md` (simulated personas, not research; this session is the real check).

Output of the session: fill in section 6, then save the short note as `docs/audits/<date>-h0-phone-session-results.md`.

## 1. Build a release APK

Release builds with no server show "No live data" (README), which is what a user in the field sees today, so build with no `--dart-define`.

```bash
cd D:\Disaster_APP\disaster_app2
flutter pub get
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`. Install on each test phone, for example `adb install -r build/app/outputs/flutter-apk/app-release.apk` (or copy the file to the phone).

**Blocker to clear first:** `android/app/build.gradle.kts` signs release builds only from `android/key.properties` (git-ignored). That file does not exist on this machine, so the release APK is **unsigned and cannot be installed**. Create your own signing key and `android/key.properties` (fields `storeFile`, `storePassword`, `keyAlias`, `keyPassword`) yourself; keep the key and passwords private, never commit them. Nothing in the repo says how you generated one, so this kit does not give a recipe.

Before the first volunteer, on each phone:
- [ ] Fresh install (uninstall any older copy) so the first-run screens show. They appear once only (MH-37); the session starts at them.
- [ ] Airplane mode on, Wi-Fi off, no SIM data. (The app must show offline as a normal state.)
- [ ] Location permission left at the Android default (not pre-granted).
- [ ] Battery above 50%, screen timeout 2 min or more, text size set to the phone default.
- [ ] Note app version and phone model in the results table header.

## 2. Volunteer checklist

Five people, ids P1 to P5. Between them they must cover:
- [ ] at least one person over 65
- [ ] at least one person who does not read Thai
- [ ] at least one condo resident
- [ ] a mix of phone confidence if possible (people who are not used to apps are the point)

| Id | Age band | Reads Thai? | Home type (house / condo / other) | Over 65 | Non-Thai reader | Condo |
|---|---|---|---|---|---|---|
| P1 | | | | | | |
| P2 | | | | | | |
| P3 | | | | | | |
| P4 | | | | | | |
| P5 | | | | | | |

Only age band and the yes/no columns are recorded. No name, phone number, face, voice or location.

## 3. Consent line (read aloud before starting)

"We are testing the app, not you. There are no wrong answers. We will write down only how long things take and what you say about the screens. We do not record your name, voice, face, phone number or location, and you will only be called P1 to P5 in the notes. You can stop at any time. Is that OK?"

Proceed only on a clear yes. Do not use a screen recorder or camera.

## 4. Script (about 10 minutes per person)

Facilitator rules: give **no instructions** about the app, do not point, do not explain, do not answer "what does this do". If asked, say "what would you try?". Hands off the phone. Use a stopwatch and write times in seconds. Cap each task at 120 s and write "gave up" if reached.

Setup: hand the person a phone showing the app's first screen (first run, step 1 of 2), airplane mode on.

Scenario, read aloud: "A flood warning says water will reach your street in 24 hours. You have no signal. Use this app however you think is best."

1. Say "go". Let them go through the first screens however they want. Note: did they use Skip, or Next, or read? Did they change the language?
2. Task A, SOS. Say: "Show me what you would do if you needed urgent help right now." Start the stopwatch when you finish speaking. Stop when they reach and **successfully start** the SOS (hold to completion) or give up. Record: time to first touch of SOS, time to successful hold, number of taps before the hold worked, whether they said it was broken.
3. Close the sheet if it opened. Task B, shelter. Say: "Find where the nearest shelter is." Stop when they name or point to a shelter on screen. Record time, and whether the app knew their location (note that nobody reached SOS or Report first if they went straight here).
4. Task C, Report. Say: "What do you think the Report tab does?" Ask before they tap it, then let them open it. Record their words exactly and whether they believe it tells anyone.
5. Say: "Anything else that confused you or that you expected and did not find?" Write their words.
6. Thank them. Clear the app data or reinstall before the next person.

Do not coach, do not defend the app, do not fix anything during the session.

## 5. Predictions to compare (from the 2026-11-19 audit)

| Finding | Prediction from the audit | What to watch for | Audit evidence |
|---|---|---|---|
| F1 | No area until SOS or Report is used. On a fresh install Home shows "Area not known yet" and the shelter card says the position is not known, with no nearest shelter. | Task B: do they see a nearest shelter without first using SOS or Report? Do they guess that SOS or Report would "turn on" location? | `home_screen.dart:143-151`, `:542-556`, `location_service` read only from SOS and Report |
| F4 | Reports stay on the phone only; a panicking user will not read "not sent to anyone yet" and may believe help was told. | Task C: do they think a Report reaches someone? Do they notice the "not sent" wording? | `report_screen.dart:153-158`, `:199-209` |
| F5 | The SOS sheet waits for GPS (up to 10 s) and address lookup (up to 5 s) before it opens; the big red call button is 1669 medical, not 1784; SMS opens with no recipient; the dialer needs a second press. | Task A: delay after the hold before the sheet shows; which number they expect; what happens on SMS. Note: MH/H2 may already have changed the sheet-opening delay (Task H2 in the roadmap, not committed); record which build you tested. | `home_screen.dart:60-71`, `:92`, `:816-867`, `:889`, `calls_screen.dart:104` |
| F8 | SOS needs a 1.5 s deliberate hold; a tap does nothing, so a person in panic taps repeatedly and may think it is broken; shaky hands may slip off. | Task A: taps before the hold works, any "it is broken" comment, slips for the over-65 volunteer. | `sos_hold_button.dart:86-88` |

The audit gives no numeric prediction for the times; it says personas "hit" F1 (4 of 100), F4 (5), F5 (11) and F8 (13). Record real times and compare by yes/no per finding: seen / not seen.

## 6. Results table (fill in per person)

Header: date ____ build/version ____ phone model ____ tester ____

| Id | First screens (skip / next / language) | Time to find SOS (s) | Time to successful SOS hold (s) | Taps before hold worked | Said SOS was broken? | Time to find a shelter (s) | Did app know their area without SOS/Report? | What they think Report does (exact words) | Think Report reaches someone? | Other confusion |
|---|---|---|---|---|---|---|---|---|---|---|
| P1 | | | | | | | | | | |
| P2 | | | | | | | | | | |
| P3 | | | | | | | | | | |
| P4 | | | | | | | | | | |
| P5 | | | | | | | | | | |

Prediction check (fill after all five):

| Finding | Seen in how many of 5 | Matches the audit? (yes / no / partly) | Notes |
|---|---|---|---|
| F1 no area until SOS/Report | | | |
| F4 Report believed to be sent | | | |
| F5 SOS sheet delay / number order / SMS recipient | | | |
| F8 hold mistaken for broken | | | |

Anything seen that the audit did not predict goes in the results note as a new finding for the MH plan (the owner decides before code).
