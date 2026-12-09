# Talk outline: Disaster Alert & Rescue (humanized)

*Thai version (DRAFT): [talk-outline.th.md](talk-outline.th.md).*

Source: `docs/PROJECT_SUMMARY.md`. Written 2026-11-23. Status: **outline for the owner's approval; no slides rendered yet.**

## Who is listening, and what should change

| | Funders and reviewers | Public and future users |
|---|---|---|
| Know today | Another disaster app? Unclear if it is real | Assume warnings already reach their phone in time |
| Worry | Safety claims, liability, whether it works outside a demo | Will it scare me for nothing, or say "safe" wrongly? |
| Should leave thinking | "It is well built and honest. The blocker is small and specific. I can unblock it." | "It tells me the truth, even when the truth is 'I don't know'." |

**Tension that carries the talk:** the app is built and tested, yet nobody can be warned by it today.

**Length:** about 15 to 17 minutes, 13 slides. One idea per slide. Speaker lines are what to say aloud, in plain words.

## Slides

| # | Role | Slide title (what the audience reads) | Speaker line (what you say) | Visual |
|---|---|---|---|---|
| 1 | Hook | When the water reaches the door, what do you open? | Picture it: night, rain, one hand free, one bar of signal. You get a few seconds. (Illustration, not a real case.) | Home screen in the Danger state |
| 2 | Context | The warning exists. It reaches you late. | Official warnings in Thailand often arrive late, on screens nobody is watching. Our goal: tell you about a warning for your own spot, sooner. | Three icons: clock, weak signal, map pin |
| 3 | Product | One look, two seconds | A frightened person should find the alert level and the SOS button in under two seconds, without signal. That is the test we build to. | Home screen annotated: band, SOS, nearest shelter |
| 4 | Trust | It never says "Safe" unless it knows | Safe, Watch, Warning, Danger: each has an icon, a word and a colour, never colour alone. Old, missing or faulty data shows as "no data". | The four tags large, plus a "no data" tag |
| 5 | Method | It works with no signal | The map, shelters, call list and guide are inside the phone. Being offline is normal, never red. The app also tells you how old its information is. | Offline map, "updated 12 min ago" style line (label as demo) |
| 6 | Method | Where warnings come from | Official alerts come from the Thai Meteorological Department feed. Our sensors are labelled "community sensor, not an official gauge". The app never issues orders. | Two-lane diagram into one phone |
| 7 | Trust | What we refuse to do | No official look or name. Your location stays on your phone. Safety wording belongs to the owner, not to us. | Three short cards |
| 8 | Proof | What we can prove, and what we cannot | 599 app tests and 134 server tests pass (both re-run 2026-11-23). Not proof: screenshots, real sensors, a real phone, a live official feed. A simulated audit scored us 35 out of 100. | Two numbers, then a short "not proof" list |
| 9 | Tension | Built, but nobody can be warned yet | The server is not on the internet, there is no push notification, and some safety texts await expert sign-off. | Left column done, right column open |
| 10 | Ask | What would unblock it | First: choose how to host it (Cloudflare chosen, route open). Then: two expert reviewers for the guide, confirmed emergency numbers, a privacy notice. | Four-row table, first row highlighted |
| 11 | Path | The road after that | Hosting and delivery first, then panic-readiness, trust, sensors in the field, reach. Floods only. | Five-step track, step one highlighted |
| 12 | Future | What we want to add next | Four groups, none built yet and each needing your wording or yes: warn sooner (push by province, location at launch, a level near you); help in the moment (SOS with a chosen emergency, report labels, a week-indoors guide); know more (a real road-flood map from river data, shelter details); reach more people (Burmese, Lao, Khmer). | Four short columns with open-circle markers and "needs owner" tags |
| 13 | Close | The app is built. The road to real users is not. | Next step: pick the hosting route, so a real warning can reach a real phone. | Type only |

## Things to confirm before rendering

1. **Slide 1 is a dramatized scene.** Keep it, or open with the success test instead?
2. **Slide 8 shows "35 out of 100".** It is a simulated audit from reading the code. Show it publicly, or hold it for funders only?
3. **Mixed audience:** this arc serves both. If you prefer one, funders-only drops slides 3 and 5 into one; public-only drops slides 8 to 11.
4. **Names and branding:** none approved. Slides use the working title only.
5. **Slide 12 (future plan):** all nine items, or only the top three (push by province, location at launch, SOS with a chosen emergency)? Every item needs your wording or yes, and none is promised.
6. **Road flood screen:** may the demo layer appear? If so, labelled "demo", never as real flooding.

## Rules the slides keep

No claim of being faster than official channels (not measured). No claim that sensors work in the field. The Map's road flood colours are a demo with random data: never show them as real flooding. No first-aid or safety advice on slides. Emergency numbers 191, 199, 1155 not stated as verified. Thai wording only from the owner.

## Why the Humanize tool's own outline was not used

It was run on the summary and produced 8 slides that copied the section headings, cut sentences mid-word, kept Chinese speaker lines, and chose `guizang` and photo and video media that do not fit. The PowerPoint renderer it hands off to (`ppt-master`) is also not installed here. This outline replaces it.
