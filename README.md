# Night League Football 3.2

## Next-generation presentation updates
- ACES tonemapping, atmospheric fog and wet-pitch rendering presets
- Dynamic tactical phases, weighted spacing, keeper angle-bisector positioning
- Assisted passing, double-tap sprint knock-on and dribble tether physics
- Broadcast camera look-ahead, post-hit shake, goal replay and celebration states
- Glass-themed HUD, player trail radar, penalty areas and mobile sprint-lock rings

**Status: run in Godot 4.8 on Linux, with no script errors.** Automated play covered the menus,
a full match, the four drills, penalty shootouts and the tournament. Screens were rendered with
the Compatibility renderer on a machine without a GPU. Not tested: a real phone, touch input,
gamepad, sound by ear, frame rate, or the Android export.

## Run
1. Unzip, then in Godot 4.2 or newer choose Import and select `project.godot`.
2. Press F5 (or the Play button in the Android editor).
3. If an error appears, send back the first red line of the Debugger or Output panel.

## Added in 3.0
- 12 fictional clubs with 18-player squads in `data/teams.json`, attributes used in play
- New menus: Kick Off setup, team management, training, settings, profile, loading screen
- Difficulty (6 levels), 7 formations, 8 tactics, momentum and turning, first touch, shielding
- Finesse, chip and low shots, headers, volleys, crosses, throw-ins, free-kick walls, jockeying
- Keeper dives, catches, parries, punches and one-on-ones
- Tournament: eight-club knockout with saved progress, playable penalty shootouts and a trophy
- Substitutions, added time from stoppages, half-time and full-time statistics
- Jointed player models, referee, 4 stadiums, day/evening/night, rain, 6 cameras, replays
- HUD with scoreboard, scorers, stamina, power and radar
- Contextual touch buttons, left-handed layout, size and opacity, key and pad remapping
- Synthesised sound and music, text and text-to-speech commentary

## Controls
| Action | Keyboard | Gamepad |
|---|---|---|
| Move / sprint | WASD or arrows / Shift | Left stick / RB |
| Shoot, header, volley (hold) | Space | B |
| Finesse / chip / low shot | hold C / Q / F while shooting | R3 / Y / X |
| Pass / tackle | E / X | A |
| Through ball | Q | Y |
| Lob or cross / slide | F / V | X |
| Skill / jockey | C | R3 |
| Switch / camera / pause | Tab / R / Esc | LB / Back / Start |

## Android
`export_presets.cfg` holds a starting Android preset. No APK has been built or tested.
On a computer you need the matching Godot export templates, OpenJDK 17, the Android SDK
(set both paths in Editor Settings > Export > Android) and a debug keystore. A Play Store
release also needs your own release keystore, the Gradle build and an AAB.
The `include_filter` must keep `data/*.json`, or the exported game has no teams.

## Not implemented
- Manager Career and Player Career (no menu entries for them)
- Tournament group stage and choice of format
- Imported 3D character models, skeletons, motion capture, AnimationTree, foot IK
- Photographic art, texture and normal maps, level-of-detail models
- Extra time, shootouts outside the tournament, kit and crowd editors, goalkeeping and passing drills
- Captain and set-piece taker selection, drag-and-drop squad editing
- Separate tunnel walkout and presentation cutscenes, player-controlled celebrations
- Free placement of individual touch buttons
- Recorded commentary
- Manual control of your goalkeeper's movement

## Not checked
The reference videos in the brief could not be watched.
