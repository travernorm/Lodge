# Nightly backlog

Traver owns this file. The nightly loop (docs/NIGHTLY.md) builds only what's under **Approved**, top first, plus small-track fixes. It may draft REQs for anything else, but writes no game code for it. Move a line up to Approved to say go; reorder to change priority. Approving in a nightly PR comment works too, and the nightly then moves the line here itself.

## Approved

<!-- Build these, top first. One line each, linking the REQ when there is one. -->

(Nothing yet.)

## Waiting for Traver

<!-- Drafted REQs and questions from the nightly. Approve, change or drop. -->

- [REQ-0021](../requirements/REQ-0021-match-the-hatch.md): match the hatch, so the right fly changes with what's coming off. Drafted 2026-12-28; needs nothing else first.
- [REQ-0022](../requirements/REQ-0022-sound.md): the sound of the river, with a mockup to listen to. Drafted 2026-12-29; needs nothing else first, but it needs recordings.
- [REQ-0023](../requirements/REQ-0023-first-fish.md): the first fish, which shows a newcomer one cast and one trout, with a mockup to watch. Drafted 2026-12-30; needs nothing else first.
- Feel experiment: make a run worth easing off for. Measured 2026-12-31 with `tools/fight_odds.gd` (open water, 200 fights a row): half a stick, never moved, lands every fish, and holding A lands every brook trout, and every redband within the rod's rating, faster than easing off does. On Dad's rod, leaning in between runs and easing off on them starts to lose redbands at 19 in and loses every one at 20 in. Two variants to play beside today's fight, switched with a debug key, with the numbers on screen:
  - **A, runs pull back:** a run builds over 0.6 s and then pulls twice as hard, and the tippet holds 0.4 s at full tension instead of 0.15. In a trial copy: holding A lands almost nothing, easing off lands everything (letting go of A on runs, 92%), half a stick still works but loses 4 in 5 at 20 in, and slow hands lose the 20 in fish.
  - **B, A plus a fish that gets its breath back** while the line is slack, so half a stick takes far longer. Tried only with a milder pull (1.8 times): 58 s against 19 s for a 15 in redband.
  - Either way, holding A or Space no longer lands the starter redband, which a test protects today on purpose, so that's part of the question.
- Slow the Upper Fall's water to the speed the game was tuned at. It runs 1.5 times too fast because the flow is scaled from the depth of a section's first point (`RiverChannel`); scaling it from a riffle's depth fixes it and leaves the Lower Fall unchanged. It changes the look, so it's question 1 in the 2026-12-28 report, with a picture. Measured 2026-12-30: with no mending, the fly starts to drag about 0.6 s after it lands there, 0.9 s with the water slowed, and 0.8 to 0.9 s in the Lower Fall.
- [REQ-0016](../requirements/REQ-0016-game-menu.md): pause menu with a Controls screen and two settings. Drafted 2026-12-25.
- [REQ-0017](../requirements/REQ-0017-one-day.md): a day that runs Dawn to Night and ends at the cabin. Drafted 2026-12-25; best after REQ-0016.
- [REQ-0018](../requirements/REQ-0018-saves-and-title.md): one automatic save and a title screen. Drafted 2026-12-26; best after REQ-0016 and REQ-0017.
- [REQ-0019](../requirements/REQ-0019-catch-journal.md): the catch journal. Drafted 2026-12-26; needs REQ-0018.
- [REQ-0020](../requirements/REQ-0020-keep-or-release.md): keep a fish to sell or let it go. Drafted 2026-12-27; needs REQ-0017 to REQ-0019, so there's no hurry.
- Eight boulders in the Upper Fall's bare riffles, so fish hold along more of the section. Tried in a copy on 2026-12-28 with rows at 92, 108, 122, 268, 288, 308, 445 and 470 m in `content/river_markers.csv`: 15 of 19 screens hold fish (10 today), and a played day lands 3.7 fish (2.9 today).

## Ideas

<!-- The nightly may turn these into draft REQs, one or two a night, toward docs/nightly/ROADMAP.md. -->

- Fishing Report: an action at the office that publishes a report and boosts guide effectiveness for 3 days, scaled by how well you've fished and what you've found (Traver's idea).
- Pick the open feel experiments: cast animation look (Off / A / B / C), tall grass variant.

## Done

<!-- The nightly moves finished items here with the date and PR. -->

- 2027-01-02, small fixes (PR #70): mends go upstream on a bend and behind a boulder, a stick flick sets the hook the same at 40 frames a second as at 60, the catch card and long messages stay up long enough to read. Tools: `FPS=` runs the tests at another frame rate, `demo_bend_mend.gd`. [PR #70 in ten minutes](reports/PR-70-playtest.md) is a playtest of all nine nights.
- 2027-01-01, small fixes (PR #70): the aim marker shows where the fly lands with every cast look and reads on white water, he walks along a slanting bank instead of stopping dead, he no longer shakes on screen on a diagonal, the fly, line and fish pass under the footbridge, the line stays on the rod tip, splashes and cloud shadows keep up with the camera. Tools: `demo_bridge_cast.gd`.
- 2026-12-31, small fixes (PR #70): a quick mend loop no longer rips the fly off the water, the camera keeps the fly and a hooked fish in view, a dragging fly's wake shows and trails the right way, the falls stay off the grass, a washed-up fly says so, running out of line isn't called a snapped tippet, "Tied on an Elk Hair Caddis". Tools: `fight_odds.gd` shows how fights end for different hands.
- 2026-12-30, small fixes (PR #70): the fly line lands straight along the cast instead of bowed toward the last drift, the cast coaching names L1 / Q and R1 / E, and pressing R1 / E first says where to start. Tests: a catch in two kinds of water (REQ-0002). Tools: `first_cast.gd` shows what a newcomer sees.
- 2026-12-29, small fixes (PR #70): a hooked fish keeps moving at the bank instead of freezing there, the line to it no longer hooks up close, and every on-screen hint names the pad button and the key.
- 2026-12-28, small fixes (PR #70): the practice panel waits until a hooked fish is in instead of covering the tension bar, and a fly on a rock or log no longer says it's on the bank. Tools: `play_day.gd` plays whole days like a person, `web_check.mjs` tests the browser build.
- 2026-12-27, small fixes (PR #70): smoother walking down the Upper Fall, bank grass without square gaps, the light, wet ground, wind and practice mode carried between sections, a steady species count, practice targets the rod can reach, the stroke log's title on screen, "an Elk Hair Caddis".
- 2026-12-26, small fixes (PR #70): practice mode and R3 / Tab can't reel the line in mid-fight, a fish lets go of a fly that's been reeled in, leaving practice brings its cast in.
- 2026-12-25, small fixes: fights from the far bank, text and the casting meter readable at night and in storms, the whole catch card, the look name visible in practice, debug views in the Upper Fall, no bites when practice is switched on mid-drift, casting rules kept between sections.
