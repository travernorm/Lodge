# REQ-0019: The catch journal

Status: draft (nightly, 2026-12-26). Waiting for Traver.

## Problem

Landing a fish shows a card for three and a half seconds, then all that's left is a number in the corner. The game never tells you that was your first brook trout or your biggest redband, and a species you haven't found gives no hint that it exists.

## Player story

As a player, I want a journal that fills in as I fish, so that I remember my best days and always know there's another fish to look for.

## Feel goals

- **A notebook, not a scoreboard.** No percentages, stars or badges.
- **It points at the water.** The blank entries give a reason to go and read a riffle.
- **Good news arrives on the river.** You learn it's your best on the catch card, without opening a menu.

## Scope

![Layout mockup: a species you've caught](img/REQ-0019-journal-mockup.png)

![Layout mockup: a species you haven't](img/REQ-0019-unknown-mockup.png)

![Layout mockup: the catch card when it's your best](img/REQ-0019-card-mockup.png)

1. **Journal**, a new line in the pause menu (REQ-0016).
2. **A page per species:** how many you've landed, the best and when, where the first came from, which flies took them, and the description.
3. **Species you haven't caught show as "?"** with one line about where to look. It's built from what the fish already is: the water it likes most and the food it wants most. A new species gets its hint without anyone writing one.
4. **The days:** Cross / A turns to a list of days fished, newest first, each with its fish.
5. **The catch card says "First one" or "Your best yet"** when it's true, with the old best under it. The description shows on the first catch and stays in the journal after that.

## Out of scope

Notes you write yourself, a map, insects and flies as pages, perception notes from reading the river (milestone 4), NPC tips, rewards for filling it in, fish lost.

## Systems touched

| System | Changes? | Depends on the change? | How it's checked |
|---|---|---|---|
| Casting | No | No | playthrough |
| River | No | Section names are shown | no change |
| Fishing | The catch card asks the journal what's new about a fish | Yes: the card | caught_fish_test, new journal_test |
| Conditions | No | The day and slot are in each record | journal_test |
| UI and modes | New journal view on the `Screens` layer | Pause menu gains a line | menu_test, journal_test |
| Input | No new bindings | No | data_test |
| Saves | Nothing new: it reads the `CatchRecord`s from REQ-0018 | Yes | save_test |

## Architecture

- **`CatchJournal`** (model, R1) holds the `CatchRecord`s and answers questions: count, best, first, flies used, days. It's part of `GameState` (step D). The totals are worked out from the records and never saved, so they can't disagree with them.
- **`JournalView`** (view) draws a page and changes nothing.
- **Hints** come from `FishSpecies.habitat` and `diet` through one function with a test, so no new data is needed. A species with no habitat list gets a general line.
- **Which species are listed:** every species in the spawn table of any river section in the game, so the journal never hints at a fish that can't be caught.

## Acceptance criteria

1. Landing a fish adds it to its species' page and to today, in every section. *(test)*
2. Best, first, count and flies are right for a made-up set of 200 records. *(test)*
3. A bigger fish than the best says "Your best yet" on the card, a first of its species says "First one", and an equal or smaller one says neither. *(test)*
4. Every species in the game that lives in a river has a page, and every uncaught one has a hint that fits. *(test, reads the data)*
5. Nothing on screen names a species you haven't caught. *(test)*
6. With 100 species and 120 days, the lists scroll and open without a hitch. *(test on made-up data)*
7. It works with a pad alone and with keys alone, and every line fits. *(test)*

## Playtest checks

Open it with nothing caught: does it make you want to go and look? Catch two of the same species and check the card. Does the card stay up long enough to read "Was 14.0 in"?

## Art needed

One side-on picture per species, 96x48, facing right (ART_GUIDE.md, "Close-up fish"). Redband, brook and cutthroat first. Until they arrive each page has an empty frame that says so. The same pictures can go on the catch card later.

## Open questions

1. **Hide the names of fish you haven't caught?** Recommended: yes, "?" and a hint. Finding out what it was is part of the catch.
2. **Should the hint come only after you've fished water where that fish lives?** Recommended: not yet. With three species it would leave the journal empty. Worth it once there are more rivers.
3. **Does the journal need its own button?** Recommended: no, the pause menu is enough, and every button on the pad already has a job.
4. **When?** Recommended: straight after saves (REQ-0018). Together with the menu and the day they finish "One good day on the river".
