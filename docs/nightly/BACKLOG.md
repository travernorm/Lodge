# Nightly backlog

Traver owns this file. The nightly loop (docs/NIGHTLY.md) builds only what's under **Approved**, top first, plus small-track fixes. It may draft REQs for anything else, but writes no game code for it. Move a line up to Approved to say go; reorder to change priority. Approving in a nightly PR comment works too, and the nightly then moves the line here itself.

## Approved

<!-- Build these, top first. One line each, linking the REQ when there is one. -->

(Nothing yet.)

## Waiting for Traver

<!-- Drafted REQs and questions from the nightly. Approve, change or drop. -->

- [REQ-0016](../requirements/REQ-0016-game-menu.md): pause menu with a Controls screen and two settings. Drafted 2026-12-25.
- [REQ-0017](../requirements/REQ-0017-one-day.md): a day that runs Dawn to Night and ends at the cabin. Drafted 2026-12-25; best after REQ-0016.
- [REQ-0018](../requirements/REQ-0018-saves-and-title.md): one automatic save and a title screen. Drafted 2026-12-26; best after REQ-0016 and REQ-0017.
- [REQ-0019](../requirements/REQ-0019-catch-journal.md): the catch journal. Drafted 2026-12-26; needs REQ-0018.
- [REQ-0020](../requirements/REQ-0020-keep-or-release.md): keep a fish to sell or let it go. Drafted 2026-12-27; needs REQ-0017 to REQ-0019, so there's no hurry.
- Eight boulders in the Upper Fall's bare riffles, so fish hold along the whole section. Question 2 in the 2026-12-26 report; it replaces the fish count question from 2026-12-25.

## Ideas

<!-- The nightly may turn these into draft REQs, one or two a night, toward docs/nightly/ROADMAP.md. -->

- Fishing Report: an action at the office that publishes a report and boosts guide effectiveness for 3 days, scaled by how well you've fished and what you've found (Traver's idea).
- Pick the open feel experiments: cast animation look (Off / A / B / C), tall grass variant.

## Done

<!-- The nightly moves finished items here with the date and PR. -->

- 2026-12-27, small fixes (PR #70): smoother walking down the Upper Fall, bank grass without square gaps, the light, wet ground, wind and practice mode carried between sections, a steady species count, practice targets the rod can reach, the stroke log's title on screen, "an Elk Hair Caddis".
- 2026-12-26, small fixes (PR #70): practice mode and R3 / Tab can't reel the line in mid-fight, a fish lets go of a fly that's been reeled in, leaving practice brings its cast in.
- 2026-12-25, small fixes: fights from the far bank, text and the casting meter readable at night and in storms, the whole catch card, the look name visible in practice, debug views in the Upper Fall, no bites when practice is switched on mid-drift, casting rules kept between sections.
