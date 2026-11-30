# Disaster Alert & Rescue: Plain-Language Overview

*Written 2026-11-26 from `CLAUDE.md`, the master plan and the earlier summaries. Thai version: [PROJECT_OVERVIEW.th.md](PROJECT_OVERVIEW.th.md).*

## What is this project?

A phone app for people in Thailand. It warns them about **floods** sooner than the slow official channels. It keeps working when there is no signal. It never says "Safe" when it does not know.

Three parts work together:
- **The app** on the phone (built with Flutter).
- **A small server** (Python) that collects information and hands it to the app.
- **Water sensors** (cheap ESP32 boards) that measure how high the water is.

## Who is it for?

People who live where floods happen (Bangkok first), and rescuers. They may be scared, outside at night, in the rain, holding the phone with one hand, with low battery and weak signal. Thai is the main language and English is second. Some users are elderly or cannot see well.

**The test of success:** a scared person finds the warning level and the SOS button within two seconds, even with no signal.

## What the app can do today

- **Home:** shows the warning level for your area (Safe, Watch, Warning, Danger). Each level has an icon, a word and a colour, so colour is never the only clue. Also an SOS bar you press and hold, the nearest shelter, and official notices.
- **Map:** a Bangkok map that works offline, about 110 shelters, and community sensor points.
- **Call:** a list of emergency phone numbers. You always press the final button to call or send.
- **Report:** a photo, place and note, saved **only on your phone** (the screen says it is not sent).
- **Guide:** first-aid and evacuation help that works offline.
- **Settings and About:** language, data sources, credits.
- **Demo only:** coloured roads on the map to show how a road-flood view could look. The data is made up and is clearly labelled that way.

## How it works, in short

1. Sensors send water readings to the server. Each reading is signed so the server can trust who sent it. A sensor that goes silent or sends strange numbers is shown as "unknown", never "Safe".
2. The server also reads the official warning feed from the Thai Meteorological Department (TMD). This is the only feed whose reuse rules are clearly stated.
3. The server prepares one clean list of current warnings. The app downloads it, keeps a copy, and shows how old the information is.
4. The app matches warnings to your location. Only an official warning can raise the level. Sensors are shown as "community sensor, not an official gauge".

## Rules that never change

1. Old, missing or faulty data is "no data". It is never "Safe".
2. The app reports what is known. It does not give official orders to evacuate.
3. The owner writes the safety wording. New text is marked DRAFT until approved.
4. Secret keys stay on the server, never in the app.
5. Your GPS position stays on your phone unless the owner approves otherwise.
6. No signal is a normal situation, not a red alarm. Buttons are large and text is easy to read.
7. The app must not look like a government app or use a government name.
8. No new add-on packages, push notifications or new services without the owner's yes.

## Where the project stands

**Finished and tested:** the app screens, Thai and English, the four levels, the SOS button, the offline map, shelters, reports, the guide, the sensor server, the official-warning pipeline, matching warnings to provinces, and a new visual design.

**Not finished:**
- The server is not on the internet yet, so **nobody can really be warned today.**
- No push notification when the app is closed.
- The app does not ask for your location when it opens.
- The sensors have never run on real hardware.

An imagined test with 100 Bangkok residents gave a readiness score of 35 out of 100. This was reasoned from the code, not from real people, so real tests with real people are still needed.

## What only the owner can decide or provide

- Where and how to run the server (Cloudflare is chosen; the exact route is not).
- Check the emergency numbers 191, 199 and 1155.
- Two experts to review the Guide (medical and disaster management).
- App name, publisher, contact and a privacy notice.
- Whether the app may ask for location when it opens.
- New Thai wording for several screens, and the Danger advice line.
- A real source of road-flood data.

## What comes next

1. Put the server online with HTTPS and test it with the live official feed.
2. Make the app better in a panic (location at start, clearer Home level, better SOS).
3. Build trust: checked numbers, expert review, privacy notice.
4. Test the sensors in the field next to an official gauge for a flood season.
5. Reach more people: more languages and the app stores.

Not included, by the owner's decision: other disasters such as air pollution, earthquake, landslide, heat and fire.

## Word notes

| Word | Choice | Note |
|---|---|---|
| flood | flood | Everyday word. |
| sensor | sensor | Kept. Plain enough, and the alternative ("detector") is less exact. |
| server | server | Kept. Explained once as "a small computer that collects information and hands it to the app". |
| push notification | push notification | Kept. No common plain word. |
| offline | works with no signal | Explained in plain words where possible. |
| Safe / Watch / Warning / Danger | unchanged | These are the owner's level names. |

**Honest note:** I did not check an English dictionary for these words. The choices follow common usage. Please review before publishing.
