# Code guide

This guide explains the scripts of the game in simple words. For every main script you find what it
does, how it connects to the others, and three questions an examiner might ask, with answers.

## The big picture

The game has two main scenes: the main menu (`scenes/main_menu.tscn`) and the match
(`scenes/main.tscn`). In a match the parts work together like this:

```
MatchManager      clock, score, goals, end of the match
├── Pitch         ground, walls and two Goals
├── Ball          who has the ball, and how it moves
├── RedTeam       gives jobs to its players
│   ├── Goalkeeper
│   └── 5 x Player    runs, takes the ball, passes, shoots
│       ├── AIController    decides for the computer
│       └── Tackle          the dash
├── BlueTeam      the same script with other values
├── HumanController   keyboard and mouse, for one red player at a time
├── UI            score, clock, results, pause menu
└── MatchArt      connects the 3D models and the crowd to the match
```

This shows who works with whom. In the scene most of these nodes are next to each other.

Three scripts are always there, also in the menu: `GameSettings`, `SoundManager` and `SceneChanger`.

### Words you need to know

| Word | Meaning |
| --- | --- |
| Node | One building block of the game, for example a camera, a label or a body |
| Scene | A saved group of nodes, for example one player. It can be used many times |
| Script | The code of a node |
| Signal | A message from a node, like "a goal was scored". Other nodes can listen to it |
| Autoload | A node that Godot starts first and that stays when the scene changes |
| Resource | A file with data, for example the values of a difficulty |
| Physics frame | One step of the simulation. There are 60 every second, on every computer |
| `delta` | The time since the last step, in seconds |
| Vector | A direction with a length, or a point. `Vector3(x, y, z)`: x along the pitch, y up, z across |

---

## 1. `scripts/match_manager.gd`

**What it does.** It is the referee. It runs the clock, counts the goals, remembers who scored, puts
everybody back after a goal, and ends the match.

**How it connects.** It listens to the `ball_entered` signal of both goals. It tells the teams, the ball
and the `HumanController` to reset, and tells the `UI` what to show. It sends the signals `kicked_off`,
`goal_scored` and `match_ended`. The `SoundManager` and `MatchArt` listen to them.

**1. A match lasts 2, 3 or 5 minutes, but the clock shows 90. How?**
The script counts the real seconds in `time_played`. The clock shows
`time_played / match_length * 5400`, because 90 minutes are 5400 seconds. So the clock always ends at
90:00, and only its speed is different.

**2. How do you stop one shot from counting as two goals?**
With the variable `is_playing`. It becomes `false` as soon as a goal counts, and a goal only counts while
it is `true`. It becomes `true` again after the reset, one physics frame later, because the physics
engine reports a ball in the goal one frame late.

**3. What happens if the ball crosses the line in the last moment?**
The goal counts. When the time is over, `_count_last_goal()` checks if the whole ball is behind a goal
line. This is needed because the normal report comes one frame later, and by then the match has stopped.

## 2. `scripts/ball.gd`

**What it does.** It controls the football. The ball has three situations: it is free, a player has it
(`holder`), or a goalkeeper has it (`keeper`). It also remembers who touched it last.

**How it connects.** A `Player` calls `take()` and `kick()`, a `Goalkeeper` calls `start_catch()`, and a
`Tackle` calls `knock_loose()`. The teams read `holder` and `receiver` to know who is attacking. The
`MatchManager` reads the last touch to know who scored.

**1. How does dribbling work? Is the ball glued to the player?**
No. In every physics frame the ball gets the speed of the player plus a pull to a point 0.8 metres in
front of him. So it is still a real physics object that can hit things. If it gets more than 2 metres
away from him, the player loses it.

**2. How do you know that a goal is an own goal?**
The ball saves the name and the team of the last player who touched it. If that team is not the team that
gets the goal, it is an own goal. A ball that only bounces off a goalkeeper still belongs to the player
who kicked it.

**3. What if the ball gets stuck or leaves the pitch?**
A free ball that moves less than half a metre in 4 seconds goes back to the centre. The same happens if
it leaves the arena. The ball also uses continuous collision detection, so a fast shot cannot jump
through a wall between two frames.

## 3. `scripts/player.gd`

**What it does.** It is the body of an outfield player. He runs, turns, takes the ball, passes and shoots.
He does not decide anything himself.

**How it connects.** In every physics frame he asks his controller where to run and what to do. The
controller is the `HumanController` or his own `AIController`. He moves the ball through `Ball`, and his
`Tackle` node does the dash. The `Team` creates him.

**1. Why is there one Player script and not one for the human and one for the computer?**
Both do the same things, only the decisions are different. So the decisions are in a controller, and the
player just uses the one he has. To switch players, the game only changes the controller. This idea is
called the strategy pattern.

**2. How does a player steal the ball without a tackle?**
He must stay within 1.3 metres of the opponent's ball for 0.4 seconds. A timer counts this and starts
again if he is too far away. After losing the ball or shooting, a player must wait 0.5 seconds, so the
ball does not jump between two players.

**3. How does a pass reach a running teammate?**
The pass goes to where the teammate will be: his position plus his speed multiplied by the time the ball
needs. That time is estimated as distance divided by 16 metres per second. The point is kept inside the
pitch, and a longer pass is faster.

## 4. `scripts/player_controller.gd` and `scripts/human_controller.gd`

**What they do.** `PlayerController` is the base with four empty functions: where to run, where to look,
what to do with the ball and what to do without it. `HumanController` fills them with the keyboard and
the mouse. It also chooses which player you control.

**How they connect.** The `Player` calls these functions. `HumanController` listens to the ball, so the
control moves to a teammate who gets it. `AimDisplay` reads its aim to draw the arrow, and the `UI` reads
the charge for the power bar.

**1. How do you turn the mouse, which is 2D, into a point on the 3D pitch?**
The camera gives a ray that starts at the mouse position and goes into the world. The script calculates
where this ray meets the ground, which is a flat plane at height 0. That is the aim point. It is
calculated again in every frame, because the camera moves too.

**2. How do you choose who gets a pass?**
The script measures the angle between the aim direction and the direction to every teammate. The teammate
with the smallest angle gets the ball. He is marked with a ring before you press the key.

**3. How do you make sure that a strong shot does not always fly over the goal?**
The height is chosen and not the upward speed. The script calculates the speed for that height with
`v = sqrt(2 * g * h)`. At full power the top of the ball reaches 2 metres, and the crossbar is at 2.5.

## 5. `scripts/ai_controller.gd`

**What it does.** It plays for the computer. The `Team` gives the player a job, and this script carries it
out: hold a position, mark an opponent, press, chase the ball, or attack.

**How it connects.** The `Team` calls the jobs, like `press()` or `attack()`. The `Player` asks it for a
direction in every physics frame. All ten outfield players have one, also your teammates.

**1. What does the computer do when it has the ball?**
It follows simple rules in a fixed order. Closer than 11 metres to the goal: shoot. An opponent closer
than 2.5 metres: pass, if a teammate is free. Otherwise it runs to the goal and goes around an opponent
who is in the way.

**2. How does a player without the ball find a good place?**
He compares 9 places: his normal position and 8 places in a circle around it. Every place gets points.
Space around it and a free line to the ball give points. Teammates nearby and a long way take points
away. He runs to the best one.

**3. Is this machine learning?**
No. It is rule-based AI. The rules are written by hand, so the behaviour can be explained and tested, and
it needs no training data. A little randomness makes the shots and tackles different every time.

## 6. `scripts/team.gd`

**What it does.** It is the coach. It creates the goalkeeper and the players from the formation, and gives
every computer player a job a few times each second.

**How it connects.** It creates `Player` and `Goalkeeper`, calls the jobs of the `AIController`, and reads
the `Ball`. The `MatchManager` tells it to freeze or reset, and gives the blue team its difficulty.

**1. Why don't all players run to the ball?**
Because the team decides and not the single player. When the ball is loose, only the closest computer
player chases it. In defence one player presses, one protects the goal, and the others mark opponents.

**2. Why does the team not think in every frame?**
The time between two decisions is the reaction time. On Easy it is 0.4 seconds, on Hard 0.15. This makes
the computer beatable, and it also saves work for the processor.

**3. What must you change to play 7-a-side?**
Only the file `resources/formation.tres`. The team creates one player for every spot in it. The new
player is named after his spot until you give him a name in `scenes/main.tscn`.

## 7. `scripts/goalkeeper.gd`

**What it does.** The goalkeeper walks from post to post. He catches slow balls, holds them for a second
and throws them to a teammate. Fast balls bounce off his body.

**How it connects.** The `Ball` tells him when it touches him. He asks his `Team` for a free teammate, and
throws with `Ball.kick()`. His signal `ball_thrown` moves your control to the player who gets the ball.

**1. How is his behaviour organised?**
With a state machine. He is always in exactly one state: `PATROL`, `CATCH`, `HOLD` or `THROW`. They always
follow each other in this order, and a reset brings him back to `PATROL`. So he can never throw a ball he
has not caught.

**2. When does he catch, and when does the ball bounce off?**
He catches a ball with 14 metres per second or less, if he is on patrol and has not just thrown one. If an
opponent dribbles into him, the speed does not matter. So you must shoot hard or away from him.

**3. How does the throw land at the feet of a teammate?**
The speed along the ground is 12 metres per second, so the flight time is distance divided by 12. The
upward speed comes from the formula for a thrown object: `g * t / 2 - h / t`, where `h` is the height of
his hand. A throw takes at most 1.2 seconds, so a very long one lands a little short and rolls.

## 8. `scripts/tackle.gd`

**What it does.** It is the dash of a player. He moves fast in one direction for a moment. If he reaches the
opponent with the ball, the ball comes loose. If he misses, he is slow for a while.

**How it connects.** Every `Player` has one. The `HumanController` or the `AIController` starts it. It calls
`Ball.knock_loose()` when it works.

**1. How do you check that a tackle comes from behind?**
The script measures the angle between the direction the opponent is facing and the direction to the
tackler. Straight behind is 180 degrees. Everything within 45 degrees of that is from behind and fails.

**2. Why can't you press the tackle button all the time?**
There is a cooldown of 2 seconds, and the ring around your player shows it. After a miss he also runs at
only 35 percent of his speed for 0.6 seconds. So a bad tackle opens space for the opponent.

**3. How far is a dash?**
14 metres per second for 0.25 seconds is 3.5 metres. The computer starts one when it is 2.6 to 3.2 metres
away, depending on the difficulty.

## 9. `scripts/pitch.gd` and `scripts/goal.gd`

**What they do.** `Pitch` places the ground, the lines, the walls and the goals. `Goal` reports when the
ball is in it.

**How they connect.** The `MatchManager` listens to the goals. The players and the ball ask the pitch if a
point is inside. The invisible walls stop the ball, so there is no throw-in and no corner.

**1. When exactly does a goal count?**
When the whole ball is over the line, like in the real rules. The area that detects it starts one ball
width behind the line, so the ball touches it only when it is completely over.

**2. Why can the ball enter the goal, but not the players?**
Every object is in a collision layer, and has a mask with the layers it collides with. In front of each
goal there is an invisible barrier in its own layer. Only the players have this layer in their mask.

**3. What does `@tool` at the top of the pitch script mean?**
The script also runs in the Godot editor. So you see the new size at once when you change the length or
the width in the Inspector.

## 10. `scripts/game_settings.gd`, `scripts/difficulty.gd` and `scripts/formation.gd`

**What they do.** `GameSettings` keeps the choices of the player: difficulty, match length, volumes, mute and
fullscreen. `Difficulty` and `Formation` are data types for the files in `resources/`.

**How they connect.** `GameSettings` is an autoload. The menus change it, the `MatchManager` reads it at the
start of a match, and the `SoundManager` reads the volumes.

**1. How do the settings get from the menu into the match?**
The menu scene is deleted when the match starts. `GameSettings` is an autoload, so it stays. The new match
reads the difficulty and the length from it.

**2. What is different between Easy, Medium and Hard?**
Every difficulty is a file with the same six values: how fast the blue team decides, how badly it aims, three
values for its tackles, and the speed of its goalkeeper, who is faster on Hard. The code is the same for all
three.

**3. Where are the settings saved, and what if the file is damaged?**
In `settings.cfg` in the user folder of the game. It is saved half a second after the last change, so
moving a slider does not write the file again and again. If a value is missing or has the wrong type, the
game uses the normal value.

## 11. `scripts/sound_manager.gd`

**What it does.** It plays all sounds: kicks, bounces, whistles, buttons and the crowd.

**How it connects.** It is an autoload. At the start of a match it connects itself to the signals of the
`MatchManager`, the `Ball`, the players and the goalkeepers. The game never waits for it or needs it.

**1. Why is there no sound code in the player or in the ball?**
They only send signals like `shot` or `hit`. The `SoundManager` listens and chooses the sound. So the game
also runs without sound files, and a sound can be changed in one place.

**2. How does the crowd react to the match?**
The crowd loop gets louder when the ball is closer than 30 metres to a goal. After a goal it cheers, and
louder for red than for blue. If a shot hits the post or just misses the goal, it says "ooh".

**3. Why does it have its own random numbers?**
Kicks have a slightly different pitch each time. If they used the random numbers of the game, a sound
would change what the computer players do. With separate numbers a match can be repeated exactly in tests.

## 12. `scripts/scene_changer.gd`

**What it does.** It changes between the menu and the match with a short fade to black.

**How it connects.** It is an autoload. The menus call `go_to_match()`, `go_to_main_menu()` and `quit_game()`.

**1. Why is this a script of its own?**
A paused match must be unpaused before the scene changes, or the next match would be frozen. Every change
goes through this one script, so nobody can forget it.

**2. What happens if you double-click Play Again?**
Nothing bad. While `is_leaving` is `true`, the script ignores a second change and blocks all input.

**3. What does `await` do?**
It pauses this function until something has happened, for example until the fade is finished. The rest of
the game keeps running.

## 13. `scripts/ui.gd` and the menu scripts

**What they do.** `UI` shows the score, the clock, the power bar, the goal message and the results.
`MenuScreen` is one screen that fades in and out. `Menu` is a group of screens with a way back. `MainMenu` and
`PauseMenu` are both made from `Menu`.

**How they connect.** The `MatchManager` tells the `UI` what to show. The buttons call the `SceneChanger` or
change the `GameSettings`.

**1. How does the pause work?**
`get_tree().paused = true` stops all normal nodes. The `UI` has the process mode Always, so the pause menu
still works. After the pause a shot button that is still held does nothing until it is released.

**2. Why do the main menu and the pause menu share code?**
Both open screens, go back with Esc and remember the selected button. This is inheritance: `Menu` has the
common part, and each menu adds only its own buttons.

**3. Why does a new screen not react right away?**
A double click could press a button that has only just appeared. So a screen reacts after its fade is
finished. The results screen waits another half second, because you may still be shooting at full time.

## 14. `scripts/match_camera.gd` and `scripts/aim_display.gd`

**What they do.** The camera follows the ball like on TV and never turns. `AimDisplay` draws the aim circle,
the arrow and the ring of the teammate who would get a pass.

**How they connect.** The camera follows the `Ball` and stops before the ends of the `Pitch`. `AimDisplay`
reads the `HumanController`.

**1. Why is the camera movement smooth?**
In every step it moves only a part of the way to the ball. The part is `1 - exp(-speed * delta)`, so the
movement looks the same with a different number of steps per second.

**2. What is physics interpolation?**
The simulation runs 60 times per second, but the screen can show more pictures. Godot then draws the
objects between their last two positions, so they also move smoothly on a fast screen.

**3. Can `AimDisplay` change the game?**
No, it only reads values and draws. The shot uses the same aim direction from the `HumanController`, so the
arrow always shows where the ball will go.

## 15. The scripts in `scripts/art/`

**What they do.** They show the 3D models. `MatchArt` gives the players their kits and tells the crowd about
goals. `PlayerArt` and `KeeperArt` choose the animations. `Crowd` and `StadiumSeats` draw the stands.

**How they connect.** They read the `Player`, the `Goalkeeper` and the `MatchManager`. No game script needs
them. With **Use New Art** off in `resources/art_settings.tres`, the game shows simple shapes and plays the
same.

**1. How can you draw about 1,000 people without making the game slow?**
Every stand is one `MultiMesh`: one model that is drawn many times with a single command. A shader on the
graphics card moves the people, so the processor has no work with them.

**2. Why is the art separate from the game code?**
So the look can change without breaking the game. The body that collides is always a simple capsule, and
the model is only a picture on top of it.

**3. How does the game choose the right animation?**
It looks at the player in every frame. A dash shows the slide, a kick shows the kick, and fast movement
shows running, played faster at a higher speed. Otherwise he stands.

---

## General questions

**Why did you use Godot?**
It is free and open source, it has 3D physics and an editor, and its language GDScript is easy to read.

**How was the game tested?**
With scripts that send real key and mouse events, faster than real time. They played complete matches with
every difficulty and length, paused at hundreds of moments, and tried special cases like a goal in the last
frame. The known problems are in the [README](README.md).

**What was the biggest performance problem?**
On a built-in graphics chip most of the time goes into the grass, because it fills the screen, and into the
shadows. The shadow map was made smaller, so the shadows are a little softer. A full match then ran at 76
frames per second and not at 67.

**What would you improve next?**
A second human player, corners and throw-ins, and goalkeepers who dive.
