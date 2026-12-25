# REQ-0017: One day on the river

Status: draft (nightly, 2026-12-25). Waiting for Traver.

## Problem

Every load drops you at a random hour of a random day of the year and stays there. You might start on a black winter night. Nothing begins, builds or ends, so there's no reason to stop fishing, or to come back tomorrow.

## Player story

As a player, I want to walk out at dawn, watch the light and the hatch change as I fish, and go home when I choose or when it gets dark, so that a session has a shape and "one more day" means something.

## Feel goals

- **The day is something you see in the light,** not a countdown. The clock on screen is small and has no numbers.
- **Each part of the day fishes differently.** The hatches, fish activity and light for every slot are already in the game; the day finally moves through them.
- **No punishment.** Going home early or staying out late costs nothing in this version.
- **A quiet ending.** The day's fish on one page, then sleep.

## Scope

![Layout mockup: the day and the time of day, top right, and the cabin prompt](img/REQ-0017-hud-mockup.png)

![Layout mockup: the end of the day](img/REQ-0017-day-end-mockup.png)

1. **The day moves.** It starts at Dawn at the cabin and runs through Morning, Noon, Afternoon, Dusk and Night. Each slot lasts three minutes (one number in data), so a full day is about 18 minutes. The light follows the same clock.
2. **Crossing into a new slot** changes the weather of the day (an afternoon storm arrives), the hatch and how keen the fish are, using `set_conditions()` as R2 / F2 does today. The fish themselves stay (your rule from REQ-0008).
3. **Small clock, top right:** the season and day, with six pips for the slots.
4. **Going home.** Stand at the cabin door and press Cross / Space, "Go inside", at any time with the line in. When Night ends, a line says it's late, and the day ends by itself once your line is in.
5. **The day's page:** each fish (species, length, fly), the total, the best one and what was hatching. Then "Sleep until dawn".
6. **The next day** is the next day of the same year: its own weather from the year already generated, new fish, caught fish back.
7. **The first day** is Spring 1, at Dawn.

## Out of scope

Saving (the next REQ: a day's end is where a save belongs), the journal across days, selling fish, energy or tiredness, the inside of the cabin, lightning sending you off the water, a calendar screen, choosing the season.

## Systems touched

| System | Changes? | Depends on the change? | How it's checked |
|---|---|---|---|
| Casting | No | Walking, and so going home, needs the line in | playthrough |
| River | A cabin door spot in the Upper Fall, from its existing sheet marker | Links between sections carry the clock | river_import_test, world_test |
| Fishing | Takes the day from outside instead of rolling it; catches become id records | HUD, day page | fishing_test, chunk_stock_test, caught_fish_test, new day_test |
| Conditions | New `DayClock` model; `SkyLight` reads the clock instead of its own visit timer | Weather look, grass wind, hatches | sky_light_test, weather_view_test |
| UI and modes | New clock and day page; practice stops the clock | No | new day_test, playthrough: a whole day at high speed |
| Input | No new bindings | No | data_test |
| Saves | None yet, but the day and catches are shaped to be saved | REQ after this | day_test |

## Architecture

- **`DayClock`** is a pure model (R1): season, day, time in slots, `step(delta)`, and signals for a new slot and the day's end. It replaces two things that each keep their own idea of time today: the day rolled in the fishing node, and the visit timer in `SkyLight`.
- **Owner (R2).** `WorldRoot` owns the one `DayClock` and the `WeatherYear`, and hands the section its `Conditions`. ARCHITECTURE.md planned a `Clock` autoload; see question 4.
- **Seeds (R8).** One game seed makes the year; each day's fish seed comes from the game seed and the day number, so a day can be replayed exactly.
- **Debt.** `catches: Array[Dictionary]` of resources becomes `CatchRecord`s of ids (R5, part of step D), and rolling the day moves out of `fishing_controller.gd` (R9). Its cap goes down.
- **Tests that pin a day** keep working through `fixed_conditions`: a pinned day doesn't move.

## Acceptance criteria

1. A new game starts on Spring 1 at Dawn, by the cabin. *(test)*
2. A day passes through six slots in order, each as long as the data says, at any frame rate or `time_scale`. *(test)*
3. A new slot changes the hatch and activity and keeps every fish and its lie. *(test)*
4. Time stands still while paused, in practice and on the day's page. *(test)*
5. A slot changing during a take or a fight doesn't disturb it, and the day never ends with line out. *(test)*
6. Walking to the Lower Fall and back keeps the clock running and caught fish gone. *(test)*
7. The day's page lists exactly the fish landed that day, and still fits with 20 of them. *(test)*
8. The same game seed gives the same weather and fish on the same day. *(test)*

## Playtest checks

Play one full day without touching the debug keys. Does three minutes a slot feel right? Did you notice the evening coming? Did you want another day?

One number to know while judging it: the whole Upper Fall holds about 7 fish on a typical day (4 to 9 over 40 generated days), about 2 of them in the first 60 m by the cabin.

## Art needed

The cabin's outside, seen from above at the scale of the footbridge, with a door. Until it arrives, a clearly labelled placeholder marks the door.

## Open questions

1. **How long is a day?** Recommended: three minutes a slot, about 18 minutes in all, which fits the roadmap's "20 minutes for a stranger". It's one number, so you can tune it by playing.
2. **Does the day end by itself?** Recommended: yes, at the end of Night, with no penalty, once your line is in.
3. **Does the first day always start on Spring 1?** Recommended: yes. The debug overlay keeps a way to jump to other days for testing.
4. **Clock as an autoload, as the architecture planned, or owned by the game root?** Recommended: the root. It already outlives the sections, nothing else needs to reach the clock, and it avoids another global. This would change the plan in ARCHITECTURE.md (R7, section 3.9).
5. **Which comes first, this or the menu (REQ-0016)?** Recommended: the menu. It's smaller, and the day needs its pause.
