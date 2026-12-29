# Football

A 6-a-side football game made with [Godot 4](https://godotengine.org). You play for the red team
against a blue team controlled by the computer. Each side has five outfield players and a
goalkeeper, and a match lasts two, three or five minutes.

![A match in progress](docs/screenshot.png)

## Features

- You control one player at a time, and control follows the ball inside your team.
- The other players press, mark, pass and move into space by themselves.
- A well-timed dash tackle knocks the ball loose. The computer can tackle too.
- Goalkeepers catch slow shots, block fast ones and throw the ball to a teammate.
- Every player has a name. Goals show the scorer and the minute, including own goals.
- The results screen lists the scorers of both teams.
- Three difficulties change how well the blue team plays. Your own team stays the same.
- The menus work with the mouse or the keyboard, and the sound and screen settings are saved.

## Controls

| Key | Action |
| --- | --- |
| `W` `A` `S` `D` or arrow keys | Move |
| Mouse | Aim |
| Left mouse button or `Space` | Hold to charge a shot, release to shoot at the aim point |
| `E` with the ball | Pass to the teammate with the ring, who is closest to the aim direction |
| `E` without the ball | Switch to another player |
| Right mouse button without the ball | Dash tackle where the player is running. It fails from behind, and a miss slows him down |
| `M` | Mute or unmute all sounds |
| `Esc` | Pause or resume the match, or go back in a menu |
| Arrow keys and `Enter` | Choose in the menus |

## How to run

You need [Godot 4.8](https://godotengine.org/download) or newer. The normal version is enough, because the
game does not use C#.

1. Clone this repository, or download it as a ZIP file and unpack it:
   ```
   git clone https://github.com/Mazen7atem/football.git
   ```
2. Open Godot, click **Import** and choose the file `project.godot`.
3. Wait until Godot has imported all files. This takes a moment the first time.
4. Press `F5`.

You can also start the game from a terminal in the project folder, without the editor. Open the project once in
the editor before that.

```
godot --path .
```

## Project structure

| Folder or file | What is in it |
| --- | --- |
| `project.godot` | The project settings, the keys and the start scene |
| `scenes/` | The scenes: menu, match, pitch, players, ball and screens. `scenes/art/` has the visual ones |
| `scripts/` | The code. `scripts/art/` has the scripts that only change how the game looks |
| `resources/` | Values without code: difficulties, formation, kits, light and the menu theme |
| `assets/` | 3D models, textures and materials |
| `audio/` | The sounds |
| `art_source/` | The Blender files, and the Python scripts that build them. The game does not need them |
| `art_preview/`, `art-reference/` | Pictures of the art and of its design. The game does not need them |
| `docs/` | The picture in this file |
| [CODE_GUIDE.md](CODE_GUIDE.md) | What every main script does, with questions and answers |
| `ART_REPORT.md`, `ART_PROGRESS.md` | How the art was made and tested |

The match is `scenes/main.tscn`. Start reading there, together with `scripts/match_manager.gd`.

## Make it your own

You can change these in the Godot Inspector without writing code:

| What | Where |
| --- | --- |
| Title of the game | Project > Project Settings > Application > Config > Name |
| Player names, team colours and speed | `RedTeam` and `BlueTeam` in `scenes/main.tscn` |
| Reactions, aim, tackles and goalkeeper of the blue team | `difficulty_easy.tres`, `difficulty_medium.tres` and `difficulty_hard.tres` in `resources/` |
| Reactions, aim and tackles of your teammates | `RedTeam` in `scenes/main.tscn` |
| Match lengths to choose from, and what is chosen at the start | `scenes/game_settings.tscn` |
| Positions and number of outfield players | `resources/formation.tres` |
| Size of the pitch | `Pitch` in `scenes/main.tscn` |
| Shot speed, shot height, charge time and speed while charging | `HumanController` in `scenes/main.tscn` |
| Speed, length, cooldown and recovery time of the dash tackle | `scenes/tackle.tscn` |
| Length and colours of the aim arrow | `AimDisplay` in `scenes/main.tscn` |
| All sound volumes, and how the crowd reacts | `scenes/sound_manager.tscn` |
| Fonts, colours and buttons of all menus | `resources/theme.tres` |
| Which names are shown | `NameDisplay` in `scenes/main.tscn` |

## Sound files

All sounds were generated for this game, so they contain no recordings of other people. To use your own,
replace a file and keep its name. If you change `.wav` to `.ogg`, delete the old `.wav`.

The game looks for these files in `audio/`, as `.wav` or `.ogg`: `kick_soft`, `kick_hard`,
`ball_bounce`, `post_hit`, `keeper_catch`, `tackle`, `whistle_short`, `whistle_end`, `crowd_loop`,
`crowd_goal`, `crowd_ooh` and `ui_click`. It also runs without them, and prints one warning with
the names of the missing files. `.ogg` is best for `crowd_loop`, because it repeats without any
click.

## Known problems

- A computer without Vulkan or Direct3D 12 uses the simpler OpenGL renderer. The game works there, but the
  colours are brighter.
- The crowd and the flags keep moving while the match is paused.
- This version has only been tested on Linux.
- On Linux with the Wayland display driver, the game sometimes hangs when you quit, after everything is saved.
  Godot uses X11 by default, and there it closes normally.
- The night version (`resources/art_settings.tres`) needs a faster graphics chip than the day version.

Measured in a full match at 1920x1080 without a frame limit: about 76 frames per second on a built-in Intel
graphics chip and about 480 on an NVIDIA RTX 3050 laptop card.

## Credits

- Made by [Mazen7atem](https://github.com/Mazen7atem).
- The code, the 3D art and the sounds were made with the help of Claude, an AI assistant by Anthropic.
- [Godot Engine](https://godotengine.org), under the MIT licence, with Jolt Physics and its built-in font.
- The 3D models were built with [Blender](https://www.blender.org).
- All models, textures and sounds were made for this game. The brands on the boards are invented.

This is a fan project. It is not connected to or endorsed by the players whose names it uses. The faces, hair
and numbers are invented.

## Licence

The code is available under the [MIT licence](LICENSE).
