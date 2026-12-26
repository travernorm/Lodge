# REQ-0018: Saves and a title screen

Status: draft (nightly, 2026-12-26). Waiting for Traver.

## Problem

Closing the game loses everything: the fish you landed, the day you were on, the rod and fly you had on. With no save there is nothing to come back to, so there can't be a "Continue", a journal, or money later.

## Player story

As a player, I want to stop whenever I like and find my river, my day and my fish as I left them, so that the cabin starts to feel like mine.

## Feel goals

- **Invisible.** No save button and no "saving" box to wait for.
- **A caught fish is never lost.** Not to a crash, a flat battery or a closed tab.
- **One button back to the river.** Start the game, press Cross / A, and you're standing at the cabin at dawn.
- **The title screen is the river,** running behind the words, not a picture of it.

## Scope

![Layout mockup: the title screen over the live Upper Fall](img/REQ-0018-title-mockup.png)

1. **One save**, written by the game itself: when you go to sleep, when you land a fish, and when you quit from the menu.
2. **What it holds:** the game seed (so the year's weather and every day's fish are the same again), the season and day, the rod and fly tied on, every fish landed, and which fish are already caught today.
3. **Continue starts at dawn** of the day you were on, at the cabin. Fish you landed that day are still in your record and still gone from the water.
4. **Title screen:** Continue (with the day and the fish count), New game, Controls, Settings, Quit to desktop (hidden in the browser). Controls and Settings are the screens from REQ-0016.
5. **New game over an old one** asks once, and names what you'd lose: "Start again? Spring 4 and 12 fish will be gone."
6. **A damaged save never crashes the game or gets thrown away.** The game goes back to the copy before it. If that's damaged too, both are set aside under another name and the title screen says so.

## Out of scope

Several save slots, saving where you stand or the time of day, Steam Cloud (it needs the Steam build; one small file makes it easy later), the journal screen (REQ-0019), settings (their own file, REQ-0016), money, a logo.

## Systems touched

| System | Changes? | Depends on the change? | How it's checked |
|---|---|---|---|
| Casting | No | No | playthrough |
| River | `Stretch` gains an `id` that matches its file name | Catch records and today's caught fish use it | data_test, river_import_test |
| Fishing | Hands each landed fish up as a record; starts from the saved rod and fly | Yes: a loaded day has the same fish, less those caught | caught_fish_test, new save_test |
| Conditions | The year and the day come from the saved seed and day | Same weather after a load | save_test |
| UI and modes | Title screen, using the menu from REQ-0016 | The game now opens on it | new title_test, smoke_test |
| Input | No | No | data_test |
| Saves | New | Everything later that lasts | save_test, with a fixture per version |

## Architecture

- **`GameState`** (model, R1): the seed, day, tackle ids, `CatchRecord`s and today's caught fish. It turns itself into a plain dictionary and back, and never touches a file. This is step D of the migration plan.
- **`WorldRoot` owns it (R2)** and is the only thing that reads or writes the file. ARCHITECTURE.md planned a `SaveGame` autoload; see question 3.
- **Ids only (R5).** Records hold species, fly and section ids, looked up in the catalog on load. A record whose id is unknown is kept, not dropped.
- **Format:** JSON in `user://save.json`, with a `version`. It can be read by eye, and loading one can't run code, which a saved Godot resource can. Two things checked on Godot 4.3 tonight:
  - Numbers come back as decimals, and whole numbers above 2^53 come back wrong, so the seed is stored as text.
  - `JSON.parse_string()` logs an engine error on a damaged file, which our test runner counts as a failure, so the loader uses a `JSON` object's `parse()`.
- **Safe writes:** write `save.tmp`, keep the old file as `save.bak`, then rename. A crash part way leaves the old save.
- **Versions:** version 1's fixture goes in `tests/fixtures/saves/`, and any later format change brings a migration and a test that loads every older fixture (DEVELOPMENT_PROCESS.md, standing rules).
- **Size.** Nothing here goes in `fishing_controller.gd`. `catches` moves out of it, which lowers its line count.

## Acceptance criteria

1. Land a fish, close the game without a menu, open it, Continue: the fish is recorded, the day is the same, and that fish isn't in the water. *(test)*
2. The same save gives the same weather and the same fish on the same day. *(test)*
3. With no save, the title offers New game first and shows no Continue. *(test)*
4. New game over a save asks first, and Circle / B backs out with the save untouched. *(test)*
5. A save cut short at any byte loads the backup, and never crashes. *(test cuts it at many lengths)*
6. With both files damaged, they're renamed, the title says so, and New game works. *(test)*
7. A save naming a fly or fish that no longer exists loads, keeps the record, and ties on a fly the rod can throw. *(test)*
8. Each older version's fixture loads. *(test)*
9. The title works with a pad alone and with keys alone, and every line fits the screen. *(test)*

## Playtest checks

Catch a fish and force-quit the game, then Continue. On the Deck: suspend mid-drift and resume, then hold the power button and Continue. In the browser: catch a fish, close the tab, open it again (browsers can take a moment to store files, so also try closing it straight after the catch).

## Open questions

1. **Back to dawn, or back to the exact moment?** Recommended: dawn. It's simple, it can't restore a broken moment mid-cast, and it costs at most one short day of light, never a fish. Suspend on the Deck already covers putting it down for a minute.
2. **One save or several?** Recommended: one for now. The file format doesn't stop us adding slots later.
3. **An autoload for saving, as planned, or the game root?** Recommended: the root, for the same reason as the clock in REQ-0017. It already outlives the sections, and nothing else needs to reach the save. This changes the plan in ARCHITECTURE.md (R7).
4. **Is "Lodge" the name on the title screen?** Recommended: yes, in the game's plain font until you want a logo.
5. **When?** Recommended: after the menu (REQ-0016) and the day (REQ-0017), because it uses the screens of one and the day's end of the other.
