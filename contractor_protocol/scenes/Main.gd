extends Node
## =============================================================================
## Main.gd - Hlavný vstupný bod hry
## =============================================================================
## Tento skript:
## - Spravuje hlavné herné scény (menu, svet)
## - Prepína medzi stavmi hry
## - Používa PRIAMU DETEKCIU KLÁVESOV (nie Input Maps)
## =============================================================================

# Referencie na scény
@onready var world_container: Node = $WorldContainer

# DEV: Pre rýchle testovanie
const DEV_AUTO_START := true

## =============================================================================
## GODOT LIFECYCLE
## =============================================================================

func _ready() -> void:
	# Pripoj signály z GameManagera
	GameManager.game_state_changed.connect(_on_game_state_changed)
	
	print("===========================================")
	print("   CONTRACTOR PROTOCOL")
	print("   Verzia: 0.1.0-dev")
	print("===========================================")
	
	# DEV: Automaticky spusti hru
	if DEV_AUTO_START:
		print("[Main] DEV: Spúšťam hru s náhodným seedom...")
		GameManager.start_new_game()

func _input(_event: InputEvent) -> void:
	# ESC - pauza/pokračovanie
	if Input.is_key_pressed(KEY_ESCAPE):
		_toggle_pause()

## =============================================================================
## PAUSE HANDLING
## =============================================================================

func _toggle_pause() -> void:
	# OPRAVENÉ: GameManager.GameState namiesto len GameState
	if GameManager.current_state == GameManager.GameState.PLAYING and not GameManager.is_paused:
		GameManager.is_paused = true
		print("[Main] *** HRA POZASTAVENÁ *** WASD by malo prestať fungovať")
	elif GameManager.is_paused:
		GameManager.is_paused = false
		print("[Main] *** HRA OBNOVENÁ *** WASD funguje")

## =============================================================================
## GAME STATE HANDLERS
## =============================================================================

func _on_game_state_changed(old_state, new_state) -> void:
	print("[Main] Stav: ", GameManager.GameState.keys()[old_state], " -> ", GameManager.GameState.keys()[new_state])
	
	match new_state:
		GameManager.GameState.MENU:
			_show_menu()
		GameManager.GameState.LOADING:
			_show_loading()
		GameManager.GameState.PLAYING:
			_show_world()

func _show_menu() -> void:
	# TODO: Načítať menu scénu
	pass

func _show_loading() -> void:
	print("[Main] Loading...")
	# TODO: Loading screen
	# Simuluj loading - v reále by sa tu načítavali assety
	await get_tree().create_timer(0.1).timeout
	GameManager.current_state = GameManager.GameState.PLAYING

func _show_world() -> void:
	# Načítaj world scénu ak ešte nie je
	if world_container.get_child_count() == 0:
		var world_scene = preload("res://scenes/World.tscn")
		var world = world_scene.instantiate()
		world_container.add_child(world)
		print("[Main] Svet zobrazený")
	
	# Aktivuj ChunkManager
	if has_node("/root/ChunkManager"):
		get_node("/root/ChunkManager").activate()

## =============================================================================
## DEBUG
## =============================================================================

func _process(_delta: float) -> void:
	# Ctrl+R = rýchly reštart (pre debugging)
	if Input.is_key_pressed(KEY_CTRL) and Input.is_key_pressed(KEY_R):
		get_tree().reload_current_scene()
