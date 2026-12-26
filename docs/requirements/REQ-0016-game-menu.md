# REQ-0016: Game menu with a Controls screen

Status: draft (nightly, 2026-12-25). Waiting for Traver.

## Problem

Start / Esc is bound to Pause but does nothing, so there's no way to stop the game, look up a button, or quit without closing the window. The only list of controls is in the README. On-screen hints name buttons inconsistently too: "Hold Space" to a player on a DualSense, "(Y fly, L2 rod)" to a player on a keyboard.

## Player story

As a player, I want to press Start at any moment, see what every button does on the thing I'm holding, and go back to exactly where I was, so that I can learn the game without leaving it.

## Feel goals

- **Instant and calm.** The river freezes behind a small panel. No slide-in, no sound yet.
- **One hand.** Stick or D-pad to move, Cross / A to pick, Circle / B to go back.
- **It speaks your pad.** The Controls screen and every hint use the names on the device you last touched: L1 / Cross on a DualSense, LB / A on a Deck or Xbox pad, Q / Space on a keyboard.
- **Readable on a 7-inch screen.** One font size (8 px), one list per screen. The whole controls list fits (mockup).

## Scope

![Layout mockup: the pause menu](img/REQ-0016-menu-mockup.png)

![Layout mockup: the Controls screen for a DualSense](img/REQ-0016-controls-mockup.png)

1. **Pause menu** on Start / Esc: Back to the river, Controls, Settings, Casting practice, Quit to desktop (hidden in the browser build).
2. **Controls screen**, built from the input map, so it can't drift from the real bindings.
3. **Settings screen** with two settings: *Rumble* on or off, and *Reduce flashes* (promised in REQ-0015; sets the lightning's strength to zero). They are kept between runs in `user://settings.cfg`.
4. **Hints in the right words.** The lines that name a button today (about fifteen, in the fishing, casting, practice and fly box code) ask for the button's name instead of spelling one out.
5. **Pause by itself** when the window loses focus or the Deck's overlay opens.

## Out of scope

A title screen (it needs saves to have a "Continue"), rebinding buttons, volume (no sound yet), the journal and the fly box screen, button glyph art (names in text for now).

## Systems touched

| System | Changes? | Depends on the change? | How it's checked |
|---|---|---|---|
| Casting | Hint text only | Frozen while paused | playthrough: pause mid-stroke, resume, the cast ends as if the bumpers had been let go |
| River | No | Streaming and drawing stop while paused | playthrough |
| Fishing | Hint text; nothing else | Frozen while paused | playthrough: pause during a drift, a take and a fight; tension, fish and timers unchanged on resume |
| Conditions | `LightningModel.strength` set from the setting | No | weather_view_test |
| UI and modes | New `Screens` layer, menu, controls and settings views | Practice can be started from the menu | new menu_test |
| Input | No new bindings | `Controls` gains the last device used and `label(action)` | controls_test, data_test |
| Saves | Settings only, in their own versioned file | Later saves are separate | menu_test: written, read back, a broken file falls back to defaults |

## Architecture

- **Layers (R1).** `WorldRoot` owns pausing, as section 4 of ARCHITECTURE.md plans. A `GameMenu` view on a `Screens` canvas layer (above the HUD layer 7 and the debug layer 10, below the fade at 100) draws it and signals what was picked. `Settings` is a pure model; reading and writing the file is the root's job.
- **One writer (R2).** Only `WorldRoot` sets `get_tree().paused`. Only the menu changes `Settings`.
- **Signals (R3).** The menu never reaches into a section. The root passes on "start practice" and the flash setting.
- **No new autoload (R7).** `Controls` already exists and is the right home for button names.
- **Size.** The two controllers are near their caps, so the hint changes must not add lines to them.

## Acceptance criteria

1. Start / Esc pauses in every phase, and resuming changes nothing: same fly position, fish states, tension and time of day. *(test)*
2. The press that closes the menu does nothing in the game (Circle doesn't reel in, Cross doesn't set the hook). *(test)*
3. Every action in the input map except the debug ones is on the Controls screen, with a name for keyboard, Xbox and PlayStation pads. *(test)*
4. Touching another device changes the names on screen at once. *(test)*
5. Every screen works with a pad alone and with keys alone. *(test)*
6. Every line fits on the 320×200 screen. *(test measures the text)*
7. With Reduce flashes on, a storm never flashes. *(test)*

## Playtest checks

DualSense and keyboard: pause mid-cast, mid-drift and mid-fight, and resume. Swap from the pad to the keyboard with the Controls screen open. Browser: Esc also leaves full screen, so check that the menu still opens. Deck: open the Steam overlay mid-fight.

## Open questions

1. **Does pausing mid-cast keep the cast?** Recommended: yes. The stroke freezes; if you've let go of the bumpers by the time you resume, it plays out as if you had just let go.
2. **Should practice mode and the rule set key (L3, R3) stay on the sticks once practice is in the menu?** Recommended: keep them for now, since you use them for tuning, and take them off before other people play.
3. **Words for the first item: "Back to the river"?** Recommended: yes, it fits the tone better than "Resume".
