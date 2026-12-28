# Art progress

The work was done on the branch `art-assets` and is merged into `main`. If you resume this work, read this file and `git log` first.

## Status

| # | Asset | Status |
| --- | --- | --- |
| 1 | Ball | Finished |
| 2 | Goals and nets | Finished |
| 3 | Pitch: striped grass and lines | Finished |
| 4 | Advertising boards and corner flags | Finished |
| 5 | Stadium, floodlights, scoreboard | Finished |
| 6 | Outfield player | Finished |
| 7 | Goalkeeper | Finished |
| 8 | Rig and animations | Finished |
| 9 | Crowd | Finished |
| 10 | Daytime lighting and sky | Finished |
| 11 | Night version (optional) | Finished, off by default |
| 12 | Full match test and ART_REPORT.md | Finished |

## How it works

- `art_source/scripts/build_<asset>.py` builds an asset in background Blender. It saves the `.blend`,
  exports the `.glb`, writes the textures and renders `art_preview/<asset>_blender.png`:
  `blender -b --factory-startup -P art_source/scripts/build_ball.py`
- The `.glb` files hold no images. Godot takes the materials from `assets/materials/`, which use the
  images in `assets/textures/`. The link is in the `.import` file of each model.
- `resources/art_settings.tres` has the options `use_new_art` and `night`. `ArtSwitch`, `ArtLight` and the players read it.
- The old shapes are still in the scenes, but hidden.

## Decisions

- Blender was not open, so the live connection failed. Everything is built in background mode.
- The option is in one shared resource and not on a node, because the menu and the match both show
  the pitch and the goals and must always look the same.
- The ball keeps its exact size (radius 0.25 m) and glows a little, so it stays easy to see.
- The kits, hair and faces are invented. They do not try to look like the real people whose names
  the game uses.
- The net is 2 m deep with a nearly straight back, not sloped like in the reference, because the ball
  stops at the straight collision wall. A sloped net would let high balls fly through it.
- The pitch texture is baked for 84 x 50 m. If the size in the Inspector is changed, the game shows the
  old simple pitch with a warning, because its lines always fit.
- The goal areas, spots and arcs are new. They are only drawn and have no effect on the rules.
- The boards stand exactly at the invisible walls, so the ball now bounces off something you can see.
  At the ends that is right behind the goal line, closer than in the reference.
- The camera always looks at least 27 degrees down. A scoreboard above the far stand would never be on
  the screen, so there is one low in each end stand, turned toward the camera.
- The stadium has 42,652 triangles, with every one of the 2,016 seats counted. The crowd comes on top.
- The seats are drawn with a MultiMesh for each stand. Blender writes their places to
  resources/stadium_seats.tres, and the crowd uses the same file.
- The colours of the kits are in resources/kit_red.tres and kit_blue.tres, together with the hair, skin and
  number of every player. They replace the team colour of the old shapes, which is still used when
  the new art is off.
- The numbers avoid the famous numbers of the real people whose names the game uses.
- One model has all players. A shader gives each part its colour, so the whole team shares one material
  and one 1024 px texture. The heaviest outfield player has 2,772 triangles.
- The team ring is dashed like in the reference and stays at the size of the old one.
- The keepers use the player model with long sleeves, dark shorts and gloves: yellow for red and green for blue.
- One rig has all animations. There are three more than asked for: charge (standing with a shot ready), ready
  (the keeper on his line) and windup (before a throw).
- The game sends the ball away in the frame of the click. So the kick starts just before the foot meets the
  ball, and it takes two frames until it is seen. The wind-up of a throw is played in the last 0.3 seconds
  of holding the ball. Only the picture of the ball follows the hand; its physics are the same.
- The players of a team celebrate from the goal until the next kick-off.
- About half of the 2,016 seats are taken. One person has 107 triangles, and all of them are drawn with one
  MultiMesh for each stand. A shader moves them, so they cost the processor nothing.
- The fans of the team that scored jump until the next kick-off. The crowd has its own random numbers, so it
  cannot change what the computer players do.
- The light is matched to the reference by measuring the colour of the grass. Shadows fall to the right and away
  from the camera. The poles of the floodlights cast no shadow, because it would lie across the pitch.
- Edges are smoothed (MSAA 4x) in the match when the new art is on, because the lines and nets are thin.
- Night is the option night in resources/art_settings.tres. The four floodlights are real lights. Only the two near
  ones cast shadows, because four were too slow on the Intel graphics chip.
- With use_new_art off, pictures of the match and of the menu are the same as in the original game, pixel by
  pixel.

## Checks for every asset

- Three full 2-minute matches with scripted input were recorded with the original game. After every
  asset they are played again, and every position of the ball and all players must be identical.

## Problems

- Godot does not notice a change to an `.import` file that is saved in the same second as its own.
  Give the file a newer time stamp if a material link is ignored.
- One off-screen test run hung while Godot was closing (not while playing). It did not happen again, and at the end the
  game closed normally 5 times in a row.
