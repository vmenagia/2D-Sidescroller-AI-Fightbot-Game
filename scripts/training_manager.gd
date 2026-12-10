extends Node2D

@export var player: CharacterBody2D
@export var bot: CharacterBody2D
@export var timer_label: Label
@export var announcement_label: Label
@export var round_duration: float = 120.0
@onready var press_r: Label = $"../HealthBarLayer/PressR"
@onready var sparring_recorder: Node2D = $"../SparringRecorder"

var player_spawn: Vector2
var bot_spawn: Vector2
var time_left: float
var is_round_active: bool = false


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	is_round_active = false
	player_spawn = player.global_position
	bot_spawn = bot.global_position
	player.has_Died.connect(_on_fighter_died)
	bot.has_Died.connect(_on_fighter_died)
	announcement_label.text = "FIGHT!"

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if not is_round_active:
		return
	time_left -= delta 
	if timer_label:
		timer_label.text = str(ceili(max(0.0, time_left)))
		
	if time_left <= 0.0:
		_handle_timeout()
	
func _on_fighter_died(_fighter: CharacterBody2D) -> void:
	var winner_msg
	if _fighter == player:
		winner_msg = "BOT WINS"
	elif _fighter == bot:
		winner_msg = "PLAYER WINS" 
	_end_round(winner_msg)
	
func start_round() -> void:
	time_left = round_duration
	
	player.reset_fighter(player_spawn)
	bot.reset_fighter(bot_spawn)
	
	player.set_physics_process(false)
	bot.set_physics_process(false)
	
	announcement_label.visible = true
	await get_tree().create_timer(2).timeout
	is_round_active = true
	announcement_label.visible = false
	timer_label.visible = true
	
	player.set_physics_process(true)
	bot.set_physics_process(true)
	
	
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("record") and not is_round_active:
		start_round()
	if event.is_action_pressed("record") and is_round_active:
		time_left = 0.0

		
func _end_round(message: String) -> void:
	is_round_active = false
	bot.is_fighting = false
	sparring_recorder.stop_recording()
	
	announcement_label.text = message
	announcement_label.visible = true
	
	Engine.time_scale = 0.25
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = 1.0
	
	player.reset_fighter(player_spawn)
	bot.reset_fighter(bot_spawn)
	
	player.set_physics_process(false)
	bot.set_physics_process(false)
	
	await get_tree().create_timer(1.5).timeout
	
	player.set_physics_process(true)
	bot.set_physics_process(true)
	press_r.visible = true
	announcement_label.visible = false
	announcement_label.text = "FIGHT!"
	timer_label.visible = false
	time_left = round_duration
	
	
func _handle_timeout() -> void:
	is_round_active = false
	bot.is_fighting = false
	announcement_label.text = "TIMEOUT!"	
	announcement_label.visible = true
	
	Engine.time_scale = 0.25
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = 1.0
	
	await get_tree().create_timer(1.5).timeout
	
	player.global_position = player_spawn
	player.set_physics_process(false)
	bot.global_position = bot_spawn
	bot.set_physics_process(false)
	
	announcement_label.visible = false
	
	if player.health == bot.health:
		_end_round("DRAW")
	else:
		var min_health = min(player.health, bot.health)
		player.take_damage(min_health, Vector2(0,0))
		bot.take_damage(min_health, Vector2(0,0))
