extends Node
## =============================================================================
## Príkladový Mod - Hlavný skript
## =============================================================================
## Toto je ukážka, ako môže vyzerať mod pre Contractor Protocol.
## 
## Ako funguje moddovanie:
## 1. Tento skript sa automaticky načíta keď sa hra spustí
## 2. Môžeš registrovať nový obsah cez ModLoader API
## 3. Môžeš sa prihlásiť na eventy a reagovať na ne
## =============================================================================

func _ready() -> void:
	print("[ExampleMod] Mod načítaný!")
	
	# Príklad: Registrácia nového tile typu
	_register_custom_content()
	
	# Príklad: Prihlásenie sa na eventy
	_setup_event_hooks()


## Registruje vlastný obsah
func _register_custom_content() -> void:
	# Registrácia vlastného tile
	ModLoader.register_tile({
		"id": "example_custom_grass",
		"name": "Vlastná tráva",
		"texture": "res://mods/_example_mod/assets/custom_grass.png",
		"walkable": true,
		"walk_speed_modifier": 1.0
	})
	
	# Registrácia vlastnej štruktúry
	ModLoader.register_structure({
		"id": "example_cabin",
		"name": "Chatka",
		"template": "res://mods/_example_mod/structures/cabin.json",
		"spawn_biomes": ["forest", "taiga"],
		"rarity": 0.05  # 5% šanca na spawn
	})


## Nastaví event hooky
func _setup_event_hooks() -> void:
	# Reagovanie na vygenerovanie chunku
	ModLoader.on("chunk_generated", _on_chunk_generated)
	
	# Reagovanie na spawn hráča
	ModLoader.on("player_spawned", _on_player_spawned)


## Callback keď sa vygeneruje chunk
func _on_chunk_generated(chunk) -> void:
	# Tu môžeš modifikovať vygenerovaný chunk
	# Napríklad pridať vlastné štruktúry alebo entity
	pass


## Callback keď sa spawne hráč
func _on_player_spawned(player) -> void:
	print("[ExampleMod] Hráč sa spawnol!")
	# Tu môžeš napríklad dať hráčovi štartovacie predmety
	pass
