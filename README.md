# Football

A 6-a-side football game made with [Godot 4](https://godotengine.org). You play for the red team
against a blue team controlled by the computer. Each side has five outfield players and a
goalkeeper, and a match lasts five minutes.

![A match in progress](docs/screenshot.png)

## Features

- You control one player at a time, and control follows the ball inside your team.
- The other players press, mark, pass and move into space by themselves.
- A well-timed dash tackle knocks the ball loose. The computer can tackle too.
- Goalkeepers catch slow shots, block fast ones and throw the ball to a teammate.
- Every player has a name. Goals show the scorer and the minute, including own goals.
- The results screen lists the scorers of both teams.

## Controls

| Key | Action |
| --- | --- |
| `W` `A` `S` `D` or arrow keys | Move |
| Mouse | Aim |
| Left mouse button | Hold to charge a shot, release to shoot at the aim point |
| `Space` | Hold to charge a shot, release to shoot where the player is facing |
| `E` with the ball | Pass to the teammate with the ring, who is closest to the aim direction |
| `E` without the ball | Switch to another player |
| Right mouse button without the ball | Dash tackle where the player is running. It fails from behind, and a miss slows him down |

## How to run

1. Install Godot 4.8 or newer.
2. Clone this repository, or download it as a ZIP file and unpack it:
   ```
   git clone https://github.com/Mazen7atem/football.git
   ```
3. Open `project.godot` in Godot and press `F5`.

## Make it your own

You can change these in the Godot Inspector without writing code:

| What | Where |
| --- | --- |
| Player names, team colours, speed and difficulty | `RedTeam` and `BlueTeam` in `scenes/main.tscn` |
| Positions and number of outfield players | `resources/formation.tres` |
| Size of the pitch | `Pitch` in `scenes/main.tscn` |
| Match length | `MatchManager` in `scenes/main.tscn` |
| Shot speed, shot height, charge time and speed while charging | `HumanController` in `scenes/main.tscn` |
| Speed, length, cooldown and recovery time of the dash tackle | `scenes/tackle.tscn` |
| Reaction time and mistakes of the computer in tackles | `RedTeam` and `BlueTeam` in `scenes/main.tscn` |
| Length and colours of the aim arrow | `AimDisplay` in `scenes/main.tscn` |
| Which names are shown | `NameDisplay` in `scenes/main.tscn` |

## Licence

The code is available under the [MIT licence](LICENSE).

This is a fan project. It is not connected to or endorsed by the players whose names it uses.
