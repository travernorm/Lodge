# REQ-0020: Keep it or let it go

Status: draft (nightly, 2026-12-27). Waiting for Traver.

## Problem

Every fish you land swims away and leaves you nothing but a number. There's no money, so nothing to save for, and no choice to make once the fish is in your hands. Milestone 2 (the cabin and the market) starts with that choice.

## Player story

As a player, I want to decide whether each fish goes back or comes home with me, so that a good fish means either a better river tomorrow or a step toward a better rod.

## Feel goals

- **Letting go is the easy thing.** Do nothing and the fish swims off. Keeping it takes a deliberate hold of a button.
- **The river answers.** A spot you've emptied stays empty for a few days, and you notice without being told off.
- **Small sums.** A tin on a shelf, not a cash register.

## Scope

![Layout mockup: the catch card asks](img/REQ-0020-keep-mockup.png)

![Layout mockup: the end of the day](img/REQ-0020-day-end-mockup.png)

1. **The catch card asks.** It says what the fish would fetch and how full the creel is. Hold the mend button (Square / X) for half a second to keep it. Anything else lets it go: another button, walking off, or waiting until the card fades. With the creel full, the card shows no choice.
2. **A creel that holds two fish a day.** One number in data.
3. **Money.** What you kept is sold when you sleep. The day's page (REQ-0017) shows which fish were sold, which were let go, and what's in the tin.
4. **Price goes by weight:** $2 for a 10 in fish, $5 at 14 in, $16 at 20 in, in whole dollars. One rule for every species to begin with.
5. **A kept fish leaves its spot empty for five days.** A fish you let go is back the next day, as now.
6. **The tin, the creel and the resting spots are saved** (REQ-0018), and the journal (REQ-0019) counts kept and released fish alike.

## What the numbers do

Simulated tonight with the game's own fish generator: 400 generated days on the Upper Fall, 6.9 fish a day.

| If you keep two fish every day | Result |
|---|---|
| Any two of the day's fish | about $9 a day |
| The best two of the day's fish | about $17 a day |
| The river, resting only the exact spot for 5 days | 77% as many fish |
| The same, for 10 days | 61% |
| Resting everything within 3 m for 5 days | 36% |

Fish come back to the same good spots day after day, so resting just the spot is already enough to notice. Anything wider empties the river. These are the most a player could take: nobody lands every fish.

**Update, 2026-12-28.** A bot now plays whole 18-minute days with human timing (`tools/play_day.gd`). Keeping its best two fish earned about $10 a day over 15 spring days with steady hands, and about the same with a beginner's. So a rod at about $90 is 9 or 10 days, close to three hours of play.

## Out of scope

The store itself (the next REQ, see question 5), different prices by species or season, fish that spoil, cooking, a smaller chance of survival in warm water, released fish that remember you, reputation, laws and wardens.

## Systems touched

| System | Changes? | Depends on the change? | How it's checked |
|---|---|---|---|
| Casting | No | No cast can start while the button is held on the card | playthrough |
| River | No | No | no change |
| Fishing | A landed fish waits for the choice; the stocker skips resting spots | Yes: which fish are there | caught_fish_test, chunk_stock_test, new creel_test |
| Conditions | No | The day number says when a spot has rested | creel_test |
| UI and modes | Catch card gains a line; the day's page gains prices and the tin | Yes | caught_fish_test, day_test |
| Input | No new bindings: outside practice, mend does nothing with the line in | No | data_test, wrong_button_test |
| Saves | Tin, creel and resting spots; a new save version with a migration | Yes | save_test, with a fixture |

## Architecture

- **`Creel`** (model, R1) holds today's kept fish and the limit. **`Market`** (data, `.tres`) holds the price rule, so tuning needs no code. The tin is a number in `GameState`, which `WorldRoot` owns (R2, REQ-0018).
- **`CaughtLog` already does most of the resting.** It remembers fish landed today by section and spot. It gains the day a kept fish was taken, and `ChunkStocker` asks it the same question as now.
- **`CatchRecord` gains `kept`.** The price is worked out from the record on the day it's sold.
- **Place and kind stay apart (R12).** Nothing about price or limits goes on `FishSpecies`. If a river ever has its own rule, it goes on the `Stretch`.
- **Size (R9).** The choice lives in its own small model, not in `fishing_controller.gd`, which must not grow.

## Acceptance criteria

1. Doing nothing, walking, casting or any other button lets the fish go. *(test tries each one)*
2. The button held from before the fish was landed never keeps it: it has to be pressed fresh. *(test)*
3. The third fish of a day can't be kept, and the card says nothing about keeping it. *(test)*
4. The day's page adds up, and the tin grows by exactly that much, once, even if the game is closed on that page. *(test)*
5. A kept fish's spot is empty for five days and can hold a fish on the sixth, after leaving the section, sleeping or loading. *(test)*
6. Keeping two fish every day for 60 days leaves at least 60% of the usual fish in the river. *(test, simulated)*
7. Closing the game with a fish in the creel loses neither the fish nor the money. *(test)*
8. Every line fits on the screen. *(test)*

## Playtest checks

Land a fish with the fight buttons still held: does the choice ever go wrong? Does the half second feel deliberate or slow? Keep fish from the cabin pool three days running and see whether you'd move on by yourself.

## Art needed

None. A creel or a tin picture would be nice on the day's page later.

## Open questions

1. **Can every fish be kept?** Recommended: yes, any species, two a day. Players who know the real Fall River may notice: the regulations summary I found says wild rainbows above the falls [must be released](https://www.eregulations.com/oregon/fishing/central-zone), and I'd expect selling sport-caught trout isn't allowed either (I couldn't confirm that). A stricter version you may like: only brook trout can be kept. They're about a fifth of the fish and small, so there'd be almost no money in it.
2. **Two a day?** Recommended: yes. It makes you choose which two.
3. **How long does a spot rest?** Recommended: five days, and only the spot itself (see the table).
4. **Sold by itself when you sleep, or carried to the store?** Recommended: by itself for now. Once there's a store to walk into, you hand the fish over there.
5. **What's the money for?** Recommended: draft the general store next and build the two back to back, because a tin you can't spend from is only another score. Today you start with every rod and fly. With a store you'd start with Dad's glass rod and a few of Dad's flies, and buy the rest. (2026-12-28: today the rest are hardly better than what you start with, so [REQ-0021](REQ-0021-match-the-hatch.md) should come before the store.)
6. **When?** Recommended: after REQ-0016 to REQ-0019. It needs the day's page, the save and the catch records.
