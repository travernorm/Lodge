# REQ-0021: Match the hatch

Status: draft (nightly, 2026-12-28). Waiting for Traver.

## Problem

There are four flies in the box and no reason to change the first one. The Parachute Adams is a full match for redbands and brook trout, which are about 95% of the fish in the Upper Fall. The Royal Wulff and the Pale Morning Dun are never better than it, on any day of the year.

The river already has hatches: caddis at dusk, PMDs on summer mornings, blue-winged olives on grey fall afternoons. They change how often fish rise but not what they'll eat, so tying on a caddis during a caddis hatch gives you *worse* odds with most fish than leaving the Adams on.

It also matters for later: a general store can't sell flies nobody needs.

## Player story

As a player, I want to see what's hatching, tie on the fly that looks like it, and feel the river switch on, so that watching the water is part of fishing it.

## Feel goals

- **You notice, then you change.** One quiet line says what's coming off. The right answer is a fly you already have.
- **The wrong fly still works,** just less. Nobody is stuck.
- **Outside a hatch nothing changes.** The Adams stays Dad's all-rounder.

## Scope

![Layout mockup: the hatch line, then the odds with the wrong fly and with the right one](img/REQ-0021-hatch-mockup.png)

1. **During a hatch, fish want the bug that's hatching.** The thicker the hatch, the more they want it and the less they want everything else. The hatch table already says how thick each one is. A species that never eats that bug takes no notice.
2. **One line when a hatch starts,** or when you arrive during one: "Caddis are coming off."
3. **The odds line says why:** "Caddis hatch 0.95" with the right fly, "Not the caddis 0.6" with the wrong one.
4. **A way to compare.** This starts as a feel experiment: with the read-the-water view open (Create / F1), R2 / F2 switches between today's rule and this one, and the view says which is on. Once you've picked, the switch goes.

It's step 5 of the plan in [FISH_LOGIC.md](../FISH_LOGIC.md).

## What the numbers do

How well each fly matches (1 is a full match), for the mix of fish in the Upper Fall:

| | Parachute Adams | Elk Hair Caddis |
|---|---|---|
| No hatch, today and with this | 0.98 | 0.81 |
| Caddis hatch, today | 0.98 | 0.81 |
| **Caddis hatch, with this** | **0.64** | **0.96** |

So the right fly gets about half as many bites again. Over 40 generated years on the Upper Fall, from Dawn to Dusk:

| | Some hatch is on | A caddis hatch is on | Adams left on all season | Best fly for each hatch |
|---|---|---|---|---|
| Spring | 42% of the time | 19% | 0.93 | 0.97 |
| Summer | 53% | 33% | 0.86 | 0.97 |
| Fall | 35% | 25% | 0.91 | 0.97 |
| Winter | 8% | never | 0.98 | 0.98 |

Every other hatch today is a mayfly, and the Adams passes for all of them. That makes this a two-fly game for now, which is a fair first step. See question 2.

## Out of scope

Bugs drawn on the water and in the air (they need art, below), hatch stages, nymphs, fly sizes, fish refusing a fly they've seen, a perception check, new flies, the store.

## Systems touched

| System | Changes? | Depends on the change? | How it's checked |
|---|---|---|---|
| Casting | No | No | playthrough |
| River | No: the hatch table is used as it is | No | no change |
| Fishing | The fly match reads the day's hatch; the odds line and the hatch line | Yes: the bite odds | match_fly_test, take_rules_test, new hatch_test |
| Conditions | No | A new slot or weather can start or end a hatch | hatch_test, playthrough |
| Tackle | No | Changing flies now matters | match_fly_test |
| UI and modes | The trial switch in the read-the-water view | R2 / F2 steps the weather look there today, and would do this instead | playthrough |
| Input, saves | No | No | data_test |

## Architecture

- **The rule lives in `DriftPastRules`** (rule set) with one new number, `hatch_pull`: 0 is today's rule, 1 is this one. The trial is two `.tres` files, so no code branches on a mode.
- **Kinds and places stay apart (R12).** `FishSpecies` still says only what it eats. The hatch comes from the stretch and the day, and is passed in as an argument (R1).
- **The sum,** for a hatch of strength *s*: the hatching bug's weight moves from the diet's value toward 1 by *s*; every other bug's weight is multiplied by (1 - *s*). A bug that isn't in the diet stays at 0. With several hatches on, the strongest one the fish eats sets *s* for the others.
- **Size (R9).** `fishing_controller.gd` has one line to spare, so its debug text moves out to make room and the cap goes down.

## Acceptance criteria

1. With no hatch on, every odds number is exactly what it is today. *(test)*
2. In a caddis hatch, the Elk Hair Caddis beats every other fly for every species that eats caddis. *(test)*
3. A fish that doesn't eat what's hatching has the same odds as today. *(test)*
4. The wrong fly never drops a fish's odds below what its pickiness allows today. *(test)*
5. A hatch starting or ending mid-drift counts from the next fish, and never disturbs a take or a fight. *(test)*
6. The line appears once per hatch, and fits on the screen with every insect's name. *(test)*
7. 2,000 simulated passes bite at the rate shown on screen. *(test)*

## Playtest checks

Press R2 / F2 until it's a sunny or overcast dusk in summer. Fish the Adams for a few minutes, then the caddis. Could you tell without reading the odds? Did you notice the line? Is the Adams still worth fishing?

## Art needed

None to try it. To see a hatch without reading about it: a caddis and a mayfly in the air and on the water, a few pixels each, with two wing frames.

## Open questions

1. **Is the pull strong enough, or too strong?** Recommended: as in the table, then tune it by playing. It's one number.
2. **Should an exact copy beat the Adams in its own mayfly hatch?** Recommended: not yet. It's what would give the Pale Morning Dun a job and the store something to sell, so I'd settle it with the store: say the Adams counts for 0.7 of the real bug while that mayfly is hatching.
3. **What is the Royal Wulff for?** Recommended: leave it for now. The natural answer is a fly for when nothing is hatching and fish aren't fussy, and that belongs with mood (FISH_LOGIC step 6).
4. **When?** Recommended: any time. Unlike REQ-0017 to REQ-0020 it needs nothing else built first.
