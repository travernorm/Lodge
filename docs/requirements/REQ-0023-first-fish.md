# REQ-0023: The first fish

Status: draft (nightly, 2026-12-30). Waiting for Traver.

## Problem

Someone who opens the browser build sees a river and a man with a rod. Nothing says how to cast, and nothing says where. I measured what happens next (`tools/first_cast.gd` and `tools/play_day.gd`):

- **Most first presses get no answer.** Waiting, Cross / Space, Circle / Backspace, mend, pause and the right stick all do nothing and say nothing. Only L1 / Q starts a cast. (R1 / E first now says to start with L1 / Q; that small fix is in the game.)
- **With no advice, they don't catch anything.** Over nine simulated 18-minute days, a beginner casting anywhere landed 1 fish in total. The same hands casting at rises and at good-looking water landed 29, and at least one every day.
- **There may be no fish to find.** On 29% of days the opening screen has no fish in it. On two days in three there isn't one within a middle cast of where you start.

So the lesson that matters most is where to put the fly. The buttons come first, and the beat matters least.

## Player story

As someone who has never played, I want to be shown one cast and one fish, so that I land a trout in my first few minutes and know what to look for next.

## Feel goals

- **One quiet line at a time.** It says the next thing to do, and goes away once you've done it.
- **You see the beat before you try it.** Two bars and a moving mark, at the real speed.
- **If you know how, you never see it.** Cast cleanly in the first few seconds and it stays out of the way.
- **No lesson voice.** It should sound like someone standing next to you, not a manual.

## Scope

**[Watch the mockup (15 seconds)](img/REQ-0023-first-fish-mockup.mp4)**. It's the real game with the lines and the bars laid over it.

![Layout mockup: the beat, the ring, and the take](img/REQ-0023-first-fish-mockup.png)

1. **The beat.** After four seconds with no cast, or after a cast falls apart: "Hold L1 / Q. On the green, press R1 / E and let go of L1 / Q." Two bars loop underneath, and follow your own bumpers when you press them. It goes once a fly lands.
2. **The ring.** "That ring is a trout. Land the fly just upstream of it." It shows at the next rise in reach, and goes once a fly lands near one.
3. **The take.** "It's got it! Press A / Cross / Space." First take only.
4. **Getting unstuck.** Push the left stick with the line out and it says how to reel in. Today he just stands there.
5. **A trout to learn on.** One small trout near where a new game starts, in easy reach, rising every few seconds until you catch it.

The odds line at the top stays hidden until the first fish is in, because it uses the same place.

### Try it three ways

A feel experiment. With the controller debug view open, R2 / F2 starts the lesson again in the next version and names it:

- **A: words.** The lines only.
- **B: words and bars.** As in the mockup.
- **C: B, with the first cast slowed** to three quarters until a fly lands.

How casts go for simulated hands, with no false casts. The hands are my guess at people, so trust the differences more than the numbers:

| Hands | Full speed: falls apart | Full speed: splashy | Three quarters: falls apart | Three quarters: splashy |
|---|---|---|---|---|
| Slow to react to the green | 36% | 58% | 5% | 56% |
| Quicker to react | 1% | 39% | 0% | 2% |
| Sees the green coming | 0% | 3% | 0% | 0% |

Slowing the cast helps slow hands a lot and everyone else a little. It also teaches a beat they then have to unlearn.

## Out of scope

The cabin tutorial reach and the story around it (milestone 2), lessons for mending, false casts, fly choice or fighting, a "skip" setting, voices, and hints that follow the device you're holding (REQ-0016).

## Systems touched

| System | Changes? | Depends on the change? | How it's checked |
|---|---|---|---|
| Casting | C only: the cast's clock can run slower | The bars read the stroke times from the rule set | cast_test: scores don't change with the clock's speed |
| River | The opening trout is an entry in the section's data | No | data_test |
| Fishing | Stocks the opening trout until it's caught; hides the odds until then | No other fish or odds change | fish_generator_test, chunk_stock_test |
| UI and modes | New lesson line and bars, on the HUD layer | Practice mode hides them | new lesson_test, playthrough |
| Input | No new bindings | | data_test |
| Saves | None yet | REQ-0018 would remember that you've had the lesson | |

## Architecture

- **`FirstLesson` is a model (R1).** It is told what happened (a stroke, a landing, a rise in reach, a take, seconds gone by) and answers with the line to show. A `LessonView` draws it.
- **One writer (R2).** The fishing node owns the lesson. Nothing else changes it.
- **The words and timings are data,** one small file per version, so you can edit them in the inspector.
- **The opening trout belongs to the place (R12).** The section says where it holds, as FISH_LOGIC.md plans for hand-placed fish. The species file doesn't change.
- **Size (R9).** `fishing_controller.gd` and `cast_controller.gd` have one line to spare each, so the odds and debug text move out first.

## Acceptance criteria

1. Doing nothing for four seconds shows the first line. A clean cast before that shows nothing, ever. *(test)*
2. Each line shows only while it's true, and goes for good once you've done it. *(test)*
3. The bars match the rule set and rod you're using. *(test)*
4. The opening trout is in reach of a cast straight out from where a new game starts, on every day of the year, and stays gone once caught. *(test)*
5. Every line fits on the screen and names the pad button and the key. *(test)*
6. In C, a cast scores the same for the same share of the beat as at full speed. *(test)*
7. The simulated beginner lands the opening trout within five minutes on at least 9 days in 10. *(tool)*

## Playtest checks

The real test is a person. Hand the browser build to someone who hasn't seen it, say nothing, and watch where they get stuck. Then play it yourself: does it stay out of your way?

## Art needed

None.

## Open questions

1. **Which version, A, B or C?** Recommended: build all three behind the switch and pick by watching someone. I expect B.
2. **Is a trout placed for the lesson cheating?** Recommended: no, do it. It's the one fish in the game that waits for you, and it could later be the trout Dad always fished for from the bridge.
3. **Does the lesson come back every time you open the game until saves exist?** Recommended: yes, since casting well in the first four seconds keeps it away.
4. **When?** Recommended: before you show the game to anyone new. It needs nothing else built first, but it matters less than the pause menu (REQ-0016) while you're the only player.
