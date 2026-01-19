extends Node
## =============================================================================
## ChunkManager.gd - Správca chunkov
## =============================================================================
## Toto je srdce systému nekonečného sveta.
## 
## Chunk = kúsok sveta (32x32 tiles)
## 
## Princíp:
## 1. Sledujeme pozíciu hráča
## 2. Načítavame chunky v okolí hráča
## 3. Odstraňujeme vzdialené chunky z pamäte
##
## Tým dosiahneme nekonečný svet bez toho, aby nám došla pamäť.
## =============================================================================

## ---------------------------------------------------------------------------
## SIGNÁLY
## ---------------------------------------------------------------------------

signal chunk_loaded(chunk_coords: Vector2i)
signal chunk_unloaded(chunk_coords: Vector2i)
signal chunks_updated  # Keď sa zmení set aktívnych chunkov


## ---------------------------------------------------------------------------
## KONŠTANTY
## ---------------------------------------------------------------------------

## Vzdialenosti v chunkoch od hráča
const LOAD_DISTANCE: int = 3      # Chunky do tejto vzdialenosti sa načítajú
const UNLOAD_DISTANCE: int = 5    # Chunky ďalej ako toto sa odstránia


## ---------------------------------------------------------------------------
## PREMENNÉ
## ---------------------------------------------------------------------------

## Slovník všetkých načítaných chunkov
## Kľúč: Vector2i (chunk koordináty), Hodnota: Chunk node
var loaded_chunks: Dictionary = {}

## Pozícia hráča v chunk koordinátoch
var player_chunk_pos: Vector2i = Vector2i.ZERO

## Reference na Chunk scénu (načítame pri štarte)
var chunk_scene: PackedScene

## Parent node pre chunky vo World scéne
var chunk_container: Node2D

## Či je systém aktívny
var is_active: bool = false


## ---------------------------------------------------------------------------
## LIFECYCLE FUNKCIE
## ---------------------------------------------------------------------------

func _ready() -> void:
	# Načítame Chunk scénu
	chunk_scene = load("res://scenes/Chunk.tscn")
	if not chunk_scene:
		push_warning("[ChunkManager] Chunk.tscn nenájdený - bude vytvorený neskôr")
	
	print("[ChunkManager] Inicializovaný")


func _process(_delta: float) -> void:
	if not is_active:
		return
	
	# Aktualizujeme chunky každý frame
	# V reálnej hre by sme to robili menej často (napr. každých 0.5s)
	_update_chunks()


## ---------------------------------------------------------------------------
## VEREJNÉ FUNKCIE
## ---------------------------------------------------------------------------

## Aktivuje chunk systém
func activate(container: Node2D) -> void:
	chunk_container = container
	is_active = true
	print("[ChunkManager] Aktivovaný")


## Deaktivuje chunk systém
func deactivate() -> void:
	is_active = false
	unload_all_chunks()
	print("[ChunkManager] Deaktivovaný")


## Nastaví pozíciu hráča (volané z Player skriptu)
func update_player_position(world_pos: Vector2) -> void:
	var new_chunk_pos = _world_to_chunk(world_pos)
	
	# Ak sa hráč presunul do iného chunku
	if new_chunk_pos != player_chunk_pos:
		player_chunk_pos = new_chunk_pos
		_update_chunks()


## Vynúti aktualizáciu chunkov (užitočné pri teleportácii)
func force_update() -> void:
	_update_chunks()


## Odstráni všetky chunky
func unload_all_chunks() -> void:
	for chunk_pos in loaded_chunks.keys():
		_unload_chunk(chunk_pos)
	loaded_chunks.clear()
	print("[ChunkManager] Všetky chunky odstránené")


## Získa chunk na daných koordinátoch (ak existuje)
func get_chunk(chunk_coords: Vector2i) -> Node:
	return loaded_chunks.get(chunk_coords, null)


## Získa tile dáta na world pozícii
func get_tile_at_world_pos(world_pos: Vector2) -> Dictionary:
	var chunk_coords = _world_to_chunk(world_pos)
	var chunk = get_chunk(chunk_coords)
	
	if chunk and chunk.has_method("get_tile_at_world"):
		return chunk.get_tile_at_world(world_pos)
	
	return {}


## ---------------------------------------------------------------------------
## PRIVÁTNE FUNKCIE
## ---------------------------------------------------------------------------

## Hlavná aktualizačná funkcia
func _update_chunks() -> void:
	# 1. Nájdeme chunky, ktoré by mali byť načítané
	var chunks_to_load = _get_chunks_in_range(player_chunk_pos, LOAD_DISTANCE)
	
	# 2. Načítame chýbajúce chunky
	for chunk_pos in chunks_to_load:
		if not loaded_chunks.has(chunk_pos):
			_load_chunk(chunk_pos)
	
	# 3. Odstránime vzdialené chunky
	var chunks_to_unload: Array[Vector2i] = []
	for chunk_pos in loaded_chunks.keys():
		if _chunk_distance(chunk_pos, player_chunk_pos) > UNLOAD_DISTANCE:
			chunks_to_unload.append(chunk_pos)
	
	for chunk_pos in chunks_to_unload:
		_unload_chunk(chunk_pos)
	
	if chunks_to_load.size() > 0 or chunks_to_unload.size() > 0:
		chunks_updated.emit()


## Získa zoznam chunk pozícií v okruhu od stredu
func _get_chunks_in_range(center: Vector2i, distance: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	
	for x in range(-distance, distance + 1):
		for y in range(-distance, distance + 1):
			var pos = Vector2i(center.x + x, center.y + y)
			# Používame kruhový výber namiesto štvorcového
			if _chunk_distance(pos, center) <= distance:
				result.append(pos)
	
	return result


## Vypočíta vzdialenosť medzi dvoma chunk pozíciami
func _chunk_distance(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a - b).length()


## Načíta chunk na daných koordinátoch
func _load_chunk(chunk_coords: Vector2i) -> void:
	if loaded_chunks.has(chunk_coords):
		return  # Už načítaný
	
	if not chunk_scene:
		# Ak nemáme scénu, vytvoríme placeholder
		_create_placeholder_chunk(chunk_coords)
		return
	
	# Vytvoríme novú inštanciu chunku
	var chunk = chunk_scene.instantiate()
	chunk.chunk_coords = chunk_coords
	
	# Pozicionujeme chunk vo svete
	chunk.position = _chunk_to_world(chunk_coords)
	
	# Pridáme do stromu
	if chunk_container:
		chunk_container.add_child(chunk)
	else:
		add_child(chunk)
	
	# Uložíme referenciu
	loaded_chunks[chunk_coords] = chunk
	
	chunk_loaded.emit(chunk_coords)
	#print("[ChunkManager] Načítaný chunk: ", chunk_coords)


## Vytvorí placeholder chunk (keď nemáme scénu)
func _create_placeholder_chunk(chunk_coords: Vector2i) -> void:
	var chunk = Node2D.new()
	chunk.name = "Chunk_%d_%d" % [chunk_coords.x, chunk_coords.y]
	chunk.position = _chunk_to_world(chunk_coords)
	
	if chunk_container:
		chunk_container.add_child(chunk)
	else:
		add_child(chunk)
	
	loaded_chunks[chunk_coords] = chunk
	chunk_loaded.emit(chunk_coords)


## Odstráni chunk
func _unload_chunk(chunk_coords: Vector2i) -> void:
	if not loaded_chunks.has(chunk_coords):
		return
	
	var chunk = loaded_chunks[chunk_coords]
	
	# Tu by sme uložili chunk dáta pred odstránením
	# (implementujeme v budúcnosti)
	
	# Odstránime z pamäte
	if is_instance_valid(chunk):
		chunk.queue_free()
	
	loaded_chunks.erase(chunk_coords)
	
	chunk_unloaded.emit(chunk_coords)
	#print("[ChunkManager] Odstránený chunk: ", chunk_coords)


## Konverzia world pozície na chunk koordináty
func _world_to_chunk(world_pos: Vector2) -> Vector2i:
	var chunk_pixel_size = GameManager.CHUNK_SIZE * GameManager.TILE_WIDTH
	return Vector2i(
		floori(world_pos.x / chunk_pixel_size),
		floori(world_pos.y / chunk_pixel_size)
	)


## Konverzia chunk koordinátov na world pozíciu
func _chunk_to_world(chunk_coords: Vector2i) -> Vector2:
	var chunk_pixel_size = GameManager.CHUNK_SIZE * GameManager.TILE_WIDTH
	return Vector2(
		chunk_coords.x * chunk_pixel_size,
		chunk_coords.y * chunk_pixel_size
	)
