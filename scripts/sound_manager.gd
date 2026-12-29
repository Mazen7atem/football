extends Node
## Plays every sound of the game. This is an autoload, so it keeps running while a match is paused
## or starts again. It listens to the signals of the match and never changes the game.
## All volumes are in the Inspector of scenes/sound_manager.tscn.

const AUDIO_FOLDER: String = "res://audio/"
## Every sound is one file with this name, as .wav or .ogg.
const SOUND_NAMES: Array[StringName] = [
	&"kick_soft",
	&"kick_hard",
	&"ball_bounce",
	&"post_hit",
	&"keeper_catch",
	&"tackle",
	&"whistle_short",
	&"whistle_end",
	&"crowd_loop",
	&"crowd_goal",
	&"crowd_ooh",
	&"ui_click",
]
## These sounds have a slightly different pitch each time.
const VARIED_SOUNDS: Array[StringName] = [&"kick_soft", &"kick_hard", &"ball_bounce"]
const MASTER_BUS: StringName = &"Master"
const SFX_BUS: StringName = &"SFX"
const CROWD_BUS: StringName = &"Crowd"
## Seconds the whole crowd needs to become silent, for example in the main menu.
const CROWD_FADE_TIME: float = 0.5

@export_group("Buses")
## Volume of everything together. The sliders on the settings screen can only make the buses
## quieter than these three volumes.
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var master_volume: float = 0.0
## Volume of everything except the crowd.
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var sfx_volume: float = 0.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var crowd_volume: float = 0.0

@export_group("Ball and players")
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var pass_volume: float = -8.0
## Volume of the weakest and the strongest shot.
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var min_shot_volume: float = -8.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var max_shot_volume: float = 0.0
## Volume of the softest and the hardest bounce that can be heard.
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var min_bounce_volume: float = -22.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var max_bounce_volume: float = -6.0
## Added to the volume when the ball bounces off a goalkeeper.
@export_range(0.0, 12.0, 0.5, "suffix:dB") var keeper_bounce_boost: float = 4.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var post_volume: float = -2.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var catch_volume: float = -5.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var tackle_volume: float = -4.0
## How far a sound moves to the left or the right with its place on the screen. 0 is always middle.
@export_range(0.0, 3.0) var panning: float = 1.0

@export_group("Whistle and buttons")
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var kickoff_volume: float = -8.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var full_time_volume: float = -6.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var click_volume: float = -8.0

@export_group("Crowd")
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var red_goal_volume: float = 0.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var blue_goal_volume: float = -12.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var ooh_volume: float = -6.0
## Volume of the crowd loop when the ball is far from both goals, and when it is in a goal.
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var quiet_loop_volume: float = -22.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var loud_loop_volume: float = -15.0
@export_range(-80.0, 6.0, 0.5, "suffix:dB") var full_time_loop_volume: float = -80.0
## Added to the volume of the whole crowd while the pause menu is open.
@export_range(-60.0, 0.0, 0.5, "suffix:dB") var pause_volume: float = -14.0
## The crowd gets louder when the ball is closer to a goal than this many metres.
@export var loud_distance: float = 30.0
## Higher values make the volume of the crowd loop change more slowly.
@export_range(0.1, 5.0, 0.1, "suffix:s") var loop_change_time: float = 1.0

@export_group("Rules")
## A sound cannot start again within this many seconds.
@export var min_repeat_time: float = 0.08
## How much the pitch of kicks and bounces changes. 0.1 is up to 10 percent higher or lower.
@export_range(0.0, 0.5) var pitch_variation: float = 0.08
## A hit that changes the speed of the ball by less than this, in metres per second, is silent.
@export var min_hit_speed: float = 2.5
## A bounce that changes it by this much or more has the full volume.
@export var max_hit_speed: float = 20.0
## A shot that hits the wall this close to the goal, in metres, is a narrow miss.
@export var narrow_miss_distance: float = 1.5
## The crowd waits this long after a near miss. It stays silent if the ball still goes in.
@export var ooh_delay: float = 0.3

## The sounds that were found, by name.
var sounds: Dictionary[StringName, AudioStream] = {}
## When each sound was last played, in seconds on the clock of this node.
var last_played: Dictionary[StringName, float] = {}
var clock: float = 0.0
## The match that is being played now, or null in the main menu.
var current_match: MatchManager = null
var is_match_over: bool = false
## True from the moment the window is closed. Nothing may start a sound any more.
var is_closing: bool = false
## True from a shot until somebody gets the ball or it hits a wall. The crowd only reacts to a
## near miss of a shot.
var is_shot: bool = false
## Counts down to the "ooh" of the crowd. 0 when there is nothing to react to.
var ooh_timer: float = 0.0
## How loud the whole crowd is now, from 0 (silent) to 1.
var crowd_level: float = 0.0
## Has its own random numbers, so the sounds do not change what the AI players do.
var random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var crowd_player: AudioStreamPlayer = $CrowdPlayer


## The buttons of the first scene enter the tree before _ready() is called, so _ready() would be too
## late to find them.
func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _ready() -> void:
	_load_sounds()
	crowd_player.stream = sounds.get(&"crowd_loop")
	get_tree().auto_accept_quit = false  # See _notification().


## Stops all sounds and closes the game a moment later. Godot reports an error if a sound is still
## playing when the game ends.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		is_closing = true
		get_tree().paused = true
		set_physics_process(false)
		for speaker: Node in get_children():
			speaker.queue_free()
		await get_tree().create_timer(0.1).timeout
		get_tree().quit()


func _physics_process(delta: float) -> void:
	clock += delta
	var weight: float = 1.0 - exp(-delta / loop_change_time)
	var loop_volume: float = db_to_linear(_get_loop_volume())
	crowd_player.volume_linear = lerpf(crowd_player.volume_linear, loop_volume, weight)
	crowd_level = move_toward(crowd_level, _get_crowd_level(), delta / CROWD_FADE_TIME)
	_update_buses()
	if ooh_timer > 0.0 and not _is_paused():
		ooh_timer = maxf(ooh_timer - delta, 0.0)
		if ooh_timer == 0.0:
			_play(&"crowd_ooh", ooh_volume, CROWD_BUS)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"mute"):
		GameSettings.is_muted = not GameSettings.is_muted


## Called by every new match. The connections to the old match disappear together with it, and
## the crowd loop simply goes on.
func watch_match(new_match: MatchManager) -> void:
	if is_closing:  # The window was closed while this match was loading.
		return
	current_match = new_match
	is_match_over = false
	_forget_shot()
	new_match.kicked_off.connect(_on_kicked_off)
	new_match.goal_scored.connect(_on_goal_scored)
	new_match.match_ended.connect(_on_match_ended)
	new_match.tree_exiting.connect(_on_match_left)
	new_match.ball.hit.connect(_on_ball_hit)
	new_match.ball.taken.connect(_on_ball_taken)
	new_match.ball.knocked_loose.connect(_on_ball_knocked_loose)
	for team: Team in [new_match.red_team, new_match.blue_team]:
		team.goalkeeper.ball_caught.connect(_on_ball_caught)
		for player: Player in team.players:
			player.passed.connect(_on_passed)
			player.shot.connect(_on_shot)
	if crowd_player.stream and not crowd_player.playing:
		crowd_player.play()


func _load_sounds() -> void:
	var missing: PackedStringArray = []
	for sound_name: StringName in SOUND_NAMES:
		var sound: AudioStream = _load_sound(sound_name)
		if sound:
			_set_loop(sound, sound_name == &"crowd_loop")
			sounds[sound_name] = sound
		else:
			missing.append(sound_name)
	if not missing.is_empty():
		push_warning("No .wav or .ogg file in %s for: %s" % [AUDIO_FOLDER, ", ".join(missing)])


func _load_sound(sound_name: StringName) -> AudioStream:
	for extension: String in [".wav", ".ogg"]:
		var path: String = AUDIO_FOLDER + sound_name + extension
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


## Sets the loop here, so that it does not depend on the import settings of the file.
func _set_loop(sound: AudioStream, is_loop: bool) -> void:
	if sound is AudioStreamOggVorbis:
		(sound as AudioStreamOggVorbis).loop = is_loop
	elif sound is AudioStreamWAV:
		var wav: AudioStreamWAV = sound
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if is_loop else AudioStreamWAV.LOOP_DISABLED
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate) - 1  # One more would click.


## Plays a sound that does not come from a place on the pitch. Every sound has a node of its own
## until it is over, so sounds never cut each other off.
func _play(sound_name: StringName, volume: float, bus: StringName = SFX_BUS) -> void:
	if not _start_sound(sound_name):
		return
	var speaker: AudioStreamPlayer = AudioStreamPlayer.new()
	speaker.stream = sounds[sound_name]
	speaker.volume_db = volume
	speaker.bus = bus
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.play()


## Plays a sound where the ball is. The camera is far away, so the distance does not make it
## quieter. It only moves the sound to the left or the right.
func _play_at_ball(sound_name: StringName, volume: float) -> void:
	if not _start_sound(sound_name):
		return
	var speaker: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	speaker.stream = sounds[sound_name]
	speaker.volume_db = volume
	speaker.bus = SFX_BUS
	speaker.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	speaker.panning_strength = panning
	if sound_name in VARIED_SOUNDS:
		speaker.pitch_scale = random.randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
	speaker.position = current_match.ball.global_position
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.play()


## Returns false if the file is missing, the same sound has only just started or the game is closing.
func _start_sound(sound_name: StringName) -> bool:
	var last_time: float = last_played.get(sound_name, -INF)
	if is_closing or sound_name not in sounds or clock - last_time < min_repeat_time:
		return false
	last_played[sound_name] = clock
	return true


func _update_buses() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MASTER_BUS), GameSettings.is_muted)
	_set_bus_volume(MASTER_BUS, master_volume, GameSettings.master_volume)
	_set_bus_volume(SFX_BUS, sfx_volume, GameSettings.sfx_volume)
	_set_bus_volume(CROWD_BUS, crowd_volume, GameSettings.crowd_volume * crowd_level)


## The level makes the volume from the Inspector quieter. It goes from 0 (silent) to 1.
func _set_bus_volume(bus: StringName, volume: float, level: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), volume + linear_to_db(level))


## True while the pause menu is open. The results screen also stops the game, but that is not a
## pause.
func _is_paused() -> bool:
	return get_tree().paused and not is_match_over


## The level the whole crowd is moving to.
func _get_crowd_level() -> float:
	if current_match == null:
		return 0.0
	return db_to_linear(pause_volume) if _is_paused() else 1.0


## The volume the crowd loop is moving to.
func _get_loop_volume() -> float:
	if is_match_over or current_match == null:
		return full_time_loop_volume
	var ball_position: Vector3 = current_match.ball.global_position
	var pitch: Pitch = current_match.pitch
	var distance: float = minf(
		ball_position.distance_to(pitch.left_goal.global_position),
		ball_position.distance_to(pitch.right_goal.global_position)
	)
	var closeness: float = 1.0 - minf(distance / loud_distance, 1.0)
	return lerpf(quiet_loop_volume, loud_loop_volume, closeness)


## True for a point next to a goal or above it. The walls there are on the goal line.
func _is_next_to_goal(point: Vector3) -> bool:
	var aside: float = absf(point.z) - Pitch.GOAL_WIDTH / 2.0
	var above: float = point.y - Pitch.GOAL_HEIGHT
	return maxf(aside, above) < narrow_miss_distance


## One shot can only be one near miss.
func _start_ooh() -> void:
	if is_shot:
		is_shot = false
		ooh_timer = ooh_delay


func _forget_shot() -> void:
	is_shot = false
	ooh_timer = 0.0


func _on_passed() -> void:
	_play_at_ball(&"kick_soft", pass_volume)


func _on_shot(power: float) -> void:
	_forget_shot()
	is_shot = true
	_play_at_ball(&"kick_hard", lerpf(min_shot_volume, max_shot_volume, power))


func _on_ball_taken(_new_holder: Player) -> void:
	is_shot = false


func _on_ball_knocked_loose() -> void:
	_play_at_ball(&"tackle", tackle_volume)


func _on_ball_caught() -> void:
	is_shot = false
	_play_at_ball(&"keeper_catch", catch_volume)


## A dribbled ball touches the ground all the time, so only a free ball bounces.
func _on_ball_hit(body: Node, hit_speed: float) -> void:
	if body.is_in_group(&"walls"):
		if _is_next_to_goal(current_match.ball.global_position):
			_start_ooh()
		is_shot = false
	if hit_speed < min_hit_speed:
		return
	var strength: float = clampf(inverse_lerp(min_hit_speed, max_hit_speed, hit_speed), 0.0, 1.0)
	var bounce_volume: float = lerpf(min_bounce_volume, max_bounce_volume, strength)
	if body.is_in_group(&"goal_frame"):
		_play_at_ball(&"post_hit", post_volume)
		_start_ooh()
	elif body is Goalkeeper:
		_play_at_ball(&"ball_bounce", bounce_volume + keeper_bounce_boost)
	elif body.is_in_group(&"ground") and current_match.ball.holder == null:
		_play_at_ball(&"ball_bounce", bounce_volume)


func _on_kicked_off() -> void:
	_forget_shot()
	_play(&"whistle_short", kickoff_volume)


func _on_goal_scored(team: Team) -> void:
	_forget_shot()
	var is_red: bool = team == current_match.red_team
	_play(&"crowd_goal", red_goal_volume if is_red else blue_goal_volume, CROWD_BUS)


func _on_match_ended() -> void:
	is_match_over = true
	_play(&"whistle_end", full_time_volume)


## The next match or the main menu follows. The sounds of the old match must not go on there.
func _on_match_left() -> void:
	current_match = null
	for speaker: Node in get_children():
		if speaker != crowd_player:
			speaker.queue_free()


## Every button in the game clicks, without any code in the button.
func _on_node_added(node: Node) -> void:
	var button: BaseButton = node as BaseButton
	if button and not button.pressed.is_connected(_on_button_pressed):
		button.pressed.connect(_on_button_pressed)


func _on_button_pressed() -> void:
	_play(&"ui_click", click_volume)
