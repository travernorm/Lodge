# Nightly backlog

Traver owns this file. The nightly loop (docs/NIGHTLY.md) builds only what's under **Approved**, top first, plus small-track fixes. It may draft REQs for anything else, but writes no game code for it. Move a line up to Approved to say go; reorder to change priority. Approving in a nightly PR comment works too, and the nightly then moves the line here itself.

## Approved

<!-- Build these, top first. One line each, linking the REQ when there is one. -->

(Nothing yet.)

## Waiting for Traver

<!-- Drafted REQs and questions from the nightly. Approve, change or drop. -->

- [REQ-0016](../requirements/REQ-0016-game-menu.md): pause menu with a Controls screen and two settings. Drafted 2026-12-25.
- [REQ-0017](../requirements/REQ-0017-one-day.md): a day that runs Dawn to Night and ends at the cabin. Drafted 2026-12-25; best after REQ-0016.
- How many fish the Upper Fall should hold (about 7 a day now; its sheet asks for 13). Question 3 in the 2026-12-25 report.

## Ideas

<!-- The nightly may turn these into draft REQs, one or two a night, toward docs/nightly/ROADMAP.md. -->

- Fishing Report: an action at the office that publishes a report and boosts guide effectiveness for 3 days, scaled by how well you've fished and what you've found (Traver's idea).
- Pick the open feel experiments: cast animation look (Off / A / B / C), tall grass variant.
- Saves: a versioned save of the day, the fly box and the catch log, with a migration test.
- Catch journal: every species caught, with size, fly and place.

## Done

<!-- The nightly moves finished items here with the date and PR. -->

- 2026-12-25, small fixes: fights from the far bank, text and the casting meter readable at night and in storms, the whole catch card, the look name visible in practice, debug views in the Upper Fall, no bites when practice is switched on mid-drift, casting rules kept between sections.
