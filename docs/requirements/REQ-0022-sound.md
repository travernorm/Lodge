# REQ-0022: The sound of the river

Status: draft (nightly, 2026-12-29). Waiting for Traver.

## Problem

The game is silent. That costs more than mood:

- **The cast has a beat you can't hear.** The pad gives a small tug when the line straightens. In the browser, where most people will first try the game, pads don't rumble, so the only cue is a 4-pixel-wide meter.
- **The river tells you nothing until you look.** Fast and slow water, a fish rising behind you, a storm coming: a fisherman hears all of these.

The roadmap has audio in milestone 11. I'd bring a small first set forward, because it changes how casting feels and needs nothing else built first.

## Player story

As a player, I want to hear the river, my cast and the fish, so that I can close my eyes on the bank and know where I am, and keep the beat without watching a meter.

## Feel goals

- **The river is the music.** Loud and bright beside a riffle, low and quiet by a pool. No soundtrack.
- **You can cast by ear.** The tick lands exactly where the pad tugs.
- **A rise is worth turning your head for.** One small sip, left or right, near or far.
- **Quiet by default.** Nothing beeps. Menus make no sound.

## Listen to it

**[Play the mockup](img/REQ-0022-sound-mockup.mp4)** (27 seconds, sound on, headphones if you can): a riffle, then a pool, a cast, a rise, a fight and a storm. **The sounds are stand-ins** made from noise and sine waves, and they aren't in the game. Judge what plays, when, and how loud. The real ones would be recordings. `tools/demo_sound_mockup.gd` makes it.

## Scope

| When | What you hear | On the pad today |
|---|---|---|
| Always | The river: a low wash and a bright riffle, mixed by how fast the water around you runs | |
| Each stroke | A swish, higher going forward | |
| The line straightens | A soft tick | Tug |
| The fly lands | A small plop when delicate, a slap when splashy | Bump |
| The cast collapses, or snags | A dull thump | Bump |
| A fish rises | A sip, from where it is, up to about 25 m away | |
| A fish takes | A deeper sip | Bump |
| Hook set, and landing the fish | A splash | Bump |
| The fish takes line | The reel clicks, faster as it runs faster | Bump |
| The tippet breaks | A snap | Bump |
| Rain, storm | Rain. Thunder after each strike, sooner and louder when it's near | |

Sound is on from the start, with one volume. Until the menu exists ([REQ-0016](REQ-0016-game-menu.md)) that's your device's volume; the Settings screen then gets a Sound setting.

## Out of scope

Music, footsteps, birds and insects, wind in the grass, sounds for menus or practice mode, separate volumes, different sounds per species or season.

## Systems touched

| System | Changes? | Depends on the change? | How it's checked |
|---|---|---|---|
| Casting | Announces its moments instead of calling the rumble itself | The rhythm must not change | cast_test, playthrough |
| River | No; the sound reads `flow_at` and `is_water` | No | no change |
| Fishing | Announces its moments, as above | No | new sound_test: one catch makes the expected sounds in order |
| Conditions | No; thunder listens to `LightningModel.struck`, rain to `conditions_changed` | No | sound_test |
| UI and modes | No | Practice mode keeps the cast's sounds | playthrough |
| Input | No | No | no change |
| Saves | No | The volume joins REQ-0016's settings | menu_test, later |

## Architecture

- **One list of moments (R6).** The casting and fishing nodes call `Controls.rumble()` in eleven places with bare numbers. Each becomes one signal, `moment(kind, at, strength)`, with an enum. Rumble and sound both listen, so a moment can't have one and miss the other, and the two big files don't grow.
- **`RiverSound` is a view (layer 4).** It reads the river and hears signals. Nothing in the game waits for a sound, and the game plays the same without it.
- **Sounds are data.** A `SoundSet` in `data/sound_sets/` says which clips, how loud and how much the pitch wanders for each moment. Swapping a clip is a drag in the inspector.
- **The mix is a pure function** from water speed to loudness, so it has a unit test.
- **The browser.** Godot 4.3 plays web sound as "samples" by default, which is quick but [has no audio effects](https://docs.godotengine.org/en/4.3/tutorials/export/exporting_for_web.html). So the river is two loops mixed by volume, never one loop through a filter. I haven't tried sound in our browser build; that would be the first thing to check when building.
- **Random pitch** comes from a seeded generator (R8).

## Acceptance criteria

1. One scripted catch makes the right sounds in the right order, once each. *(test)*
2. The tick starts within a frame of the tug, under every rule set. *(test)*
3. The river is louder beside the Upper Fall's riffle than beside its pool, and never jumps as you walk or cross into the next section. *(test)*
4. Everything that rumbles today rumbles the same. *(test)*
5. Without any clips, the game plays and logs no errors. *(test)*
6. The browser build plays sound after the first click, with no errors. *(tools/web_check.mjs, and by ear)*
7. The clips add less than 3 MB to the browser download. *(test)*
8. Every clip has its source and licence in `assets/sound/SOURCE.md`. *(review)*

## Playtest checks

Headphones, then the Deck's speakers, then a phone. Cast ten times looking at the river and not the meter: can you keep the beat? Walk from the pool to the riffle. Stand still with your eyes shut and point at the next rise.

## Sounds needed

About eleven short clips. A phone is good enough for all of them:

- **At a river:** a riffle and a slow pool, a minute each, close to the water.
- **At home:** a rod swished fast and slow, a reel clicking slowly and quickly, a pebble and a flat hand into a bucket of water, thread snapping.
- **When it happens:** rain, and thunder.

## Open questions

1. **Bring sound forward from milestone 11?** Recommended: yes, this small set. It needs no other REQ.
2. **Where do the sounds come from?** Recommended: you record them. They'd be your river and your reel, with no licences to track. Anything you can't get can come from a library that allows commercial use, noted clip by clip. I can't hear, so you'd pick every final clip.
3. **Should you hear a rise that's off the screen?** Recommended: yes, faintly. In played days the longest wait for a fish is about ten minutes, and this gives you somewhere to walk. It does make finding fish easier.
4. **Should the tick be on all the time?** Recommended: yes to start, quietly. If it feels like a metronome, keep it for practice mode and the browser.
