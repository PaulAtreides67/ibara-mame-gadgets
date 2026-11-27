# ibara GADGETS for MAME

Info panels for Cave's **Ibara** and **Ibara Kuro: Black Label** in MAME, beside the game in a 16:9 view, with live
values read from the game's RAM every frame. They are the GADGETS of the
[ibara360](https://github.com/PaulAtreides67/ibara360) Xbox 360 port, brought to MAME as artwork plus a layout script.

**Download:** the zip under [Releases](../../releases). This repository holds the layout script's sources.

## What it shows

SCORE, STATUS, WEAPON (with BOMB and its fragments, BLAST, HADOU, its TRAIL and RAPID), SPECIAL FORMATIONS (Ibara),
XTC (Kuro BL), CONTROLS, RANK, NEXT DROP, MEDALS, BULLETS, BOSS (health and the time until it withdraws), SCORE
BREAKDOWN and MUSIC.

- **XTC (Kuro BL):** XTC FULL by default: the ship, its hitbox and the graze window at the game's own scale, the XTC
  counter, and the XTC timer as a gauge with its frame count. Set `xtc_full = false` for the small XTC.
- **BLAST:** the last tap bomb's length in game frames. It counts up while the bomb lasts (yellow), then shows that
  length (white).
- **RAPID / MANUAL:** the highest shot rate reached (presses the game read in 60 logic frames), held until a death.

## Supported sets

| Set        | Game                                  |
|------------|---------------------------------------|
| `ibara`    | Ibara ('06. 3. 7 ver.)                |
| `ibarao`   | Ibara (2005/03/22 MASTER VER..)       |
| `ibarablk` | Ibara Kuro: Black Label (2006/02/06)  |

Other sets (`ibarablka`) show the artwork with a "not supported" line and no values.

## Requirements

A MAME with layout scripts and the layout plugin, for example MAME 0.289 (the version used for testing).

## Install

1. Unzip the release. Copy `artwork\ibara\` and `artwork\ibarablk\` into MAME's `artwork\` folder. `ibarao` uses
   `ibara`'s folder. All of these files start with `gd_`, and `<set>.lay` loads before `default.lay`, so other
   artwork for these games can stay in the same folder.
2. If MAME's `plugins\` folder has no `boot.lua` or no `layout\` folder, copy the zip's `plugins\` folder there
   (MAME looks for it at its `pluginspath`, by default `plugins` next to `mame.ini`).
3. The layout plugin starts by default. If `plugin.ini` says `layout 0`, make it `layout 1`, or start MAME with
   `-plugin layout`.
4. In the game: Tab > Video Options > choose the view **GADGETS** (it is the first view, so also the default).

Without the plugin, the view shows the background and a red line asking for it.

## Settings

At the top of the script in `<set>.lay`, `local SHOW = {...}` turns each gadget on (`true`) or off (`false`).
`xtc_full` picks Kuro BL's XTC FULL (`true`, the default; CONTROLS then sits under MUSIC) or the small XTC (`false`).

## Differences from the Xbox 360 version

- One player, 16:9 only: no 4:3, tate or co-op layouts, and CONTROLS as text only (no stick picture).
- RAPID shows MANUAL, not the 360's AUTO SHOT pad setting.
- SCORE turns red after a continue, and while a game option (DIFFICULTY, EXTEND, PLAYER COUNTS in the game's own
  service menu) is not at its factory default.
- Loading a MAME save state resets the rank change, the shot rate, BLAST and the boss timer, and empties SCORE
  BREAKDOWN until the next run.
- Snapshots (F12) come from a second copy of the layout that only reads RAM when a snapshot is taken, so the rank
  change, MANUAL, BLAST and the boss's health can be off in them. The window itself is right.
- Not in MAME: STAGE MAP, the training mode, and the alternative tracklist.

## Sources

- `src/gadgets.lua`: the layout script, a Lua port of ibara360's GADGETS drawing code and boss timer.
- `src/mkmame.py`: writes the artwork folders (`<set>.lay` with the script inside, and the `gd_*.png` pictures). It
  takes its plate and background pictures from ibara360's card tool, which is not part of this repository.
- `plugins/`: MAME's own `boot.lua` and layout plugin (BSD-3-Clause, copyright notices in the files), copied for
  MAME builds that ship without them.

## Credits

Ibara and Ibara Kuro: Black Label are by Cave. The digits, medals, drops and items pictures are taken from Baffo's
MAME artwork for Ibara. Made with Claude.
