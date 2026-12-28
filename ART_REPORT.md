# Art report

All eleven tasks are finished, including the optional night version. Everything was made on the branch
`art-assets`, with one commit for each asset (day and night share one), and is now merged into `main`. No gameplay script was changed.

## How to get the old visuals back

- **Switch them on:** open `resources/art_settings.tres` in the Inspector and turn off **Use New Art**. The old
  shapes, pitch, light and menu background are back. I compared pictures of the match and of the menu with the
  original game, and not one pixel was different.
- **See the project without the new art:** `git switch --detach 173d88a`. That is the last commit before it. `git switch main`
  brings you back.

For a match in the evening, turn on **Night** in the same file.

## What is finished

| Asset | Notes | Triangles |
| --- | --- | --- |
| Ball | Black and white, same size as before | 588 |
| Goals and nets | Same size as before | 1,180 each |
| Pitch | Striped grass (2048 px) and clean lines for 84 x 50 m | 498 |
| Boards and corner flags | Six invented brands, and flags that wave | 460 and 152 each |
| Stadium | Stands, 2,016 red and blue seats, 4 floodlights, 2 scoreboards with the live score and clock | 42,652 |
| Outfield players | One model, 2 kits, 5 hairstyles, 5 skin tones, numbers on chest and back | 2,772 at most |
| Goalkeepers | Gloves and long sleeves, yellow for red and green for blue | 2,724 at most |
| Animations | Idle, run, kick, tackle, catch, hold, throw and celebrate, plus charge, ready and wind-up | |
| Crowd | About 1,000 people who sway, and jump when their team scores | 107 each |
| Daylight | Sun, sky and soft shadows, used by default | |
| Night | Dark sky and light from the four floodlights, off by default | |

Pictures of everything are in `art_preview/`. The `_blender` ones show the model and the `_godot` ones show the game.

## How it was tested

- **The game plays exactly as before.** I recorded three full 2-minute matches with scripted input in the original
  game. They have shots, passes, tackles, catches, throws and goals. After every asset I played them again, and
  the position of the ball and of every player was the same in every step.
- **A full 2-minute match in real time**, drawn on a hidden
  screen: a steady 60 frames per second and no errors until the final score. 7 of the 7,134 frames took longer than 25 ms,
  the longest 29 ms.
- **Errors and warnings:** none while playing. All scripts and scenes also load without a warning when Godot
  treats warnings as errors.
- **Closing the game:** it closed normally 5 times in a row. After a match Godot prints that 2 resources are still in use. The
  original game prints the same message, so it does not come from the new art.
- **Fast monitors:** at 240 frames per second the ball still moves evenly.
- **Kicks and throws:** I looked at them frame by frame. The foot meets the ball as it leaves, and the ball
  leaves the goalkeeper's hand at the moment the game throws it.

## Frame rate

Full HD without a frame limit, on this laptop:

| | Old visuals | New, day | New, night |
| --- | --- | --- | --- |
| NVIDIA RTX 3050 | 673 | 507 | 376 |
| Intel graphics chip | 108 | 76 | 52 |

So a day match stays above 60 on both chips. A night match on the Intel chip does not.
The shadows cost the most. If a slower computer needs more speed, turn off **Shadow > Enabled** of the sun in
`scenes/art/art_light.tscn`.

## What is weak

- **The kick has almost no backswing.** The game sends the ball away at the moment of the click, so the leg starts
  just before the ball. A longer swing would delay the shot, and that would change the gameplay.
- **The scoreboards are only visible near the goals.** The match camera looks down so steeply that a scoreboard above
  the far stand would never be on the screen. That is why there is one low beside each goal.
- **The sky is hardly ever visible** in a match, for the same reason.
- **The net is nearly straight at the back**, not sloped like in the reference, because the ball stops at a straight
  wall there.
- **The pitch texture only fits 84 x 50 m.** With any other size the game shows the old plain pitch and a warning.
- **The faces are small** in the normal match view. The players differ mostly by hair, skin and number.
- **All players of the scoring team celebrate where they stand**, with the same jump.

## What I could not test

- How it feels to play with a real mouse and keyboard. All input was scripted.
- Windows, other graphics cards and an exported build.
- Your own monitor. The pictures come from a hidden screen, so that nothing appeared on yours.

## Good to know

- The game uses the names of real football players. You asked for no real likenesses, so the faces, hair
  and numbers are invented and do not match those people. I did not change the names. If you want to publish the game,
  replace them: they are in `scenes/main.tscn`, in the Inspector of RedTeam and BlueTeam.
- Kits, hair, skin and numbers are in `resources/kit_red.tres` and `resources/kit_blue.tres`.
- Every asset can be built again with a script in `art_source/scripts/`. `ART_PROGRESS.md` explains how.
- Blender was not open, so I ran it in the background with scripts.
