extends Node
## =============================================================================
## ChunkManager.gd - Správca chunkov pre IZOMETRICKÚ PROJEKCIU
## =============================================================================

signal chunk_loaded(chunk_coords: Vector2i)
signal chunk_unloaded(chunk_coords: Vector2i)
signal chunks_updated

const LOAD_DISTANCE: int = 3
const UNLOAD_DISTANCE: int = 5

## Izometrické konštanty
const TILE_WIDTH: int = 64
const TILE_HEIGHT: int = 32
const CHUNK_SIZE: int = 32

var loaded_chunks: Dictionary = {}
var player_chunk_pos: Vector2i = Vector2i.ZERO
var chunk_scene: PackedScene
var chunk_container: Node2D
var is_active: bool = false


func _ready() -> void:
	chunk_scene = load("res://scenes/Chunk.tscn")
	if not chunk_scene:
		push_warning("[ChunkManager] Chunk.tscn nenájdený")
	print("[ChunkManager] Inicializovaný - IZOMETRICKÁ VERZIA")


func _process(_delta: float) -> void:
	if not is_active:
		return
	_update_chunks()


func activate(container: Node2D) -> void:
	chunk_container = container
	is_active = true
	print("[ChunkManager] Aktivovaný")


func deactivate() -> void:
	is_active = false
	unload_all_chunks()
	print("[ChunkManager] Deaktivovaný")


func update_player_position(world_pos: Vector2) -> void:
	# Konvertujeme izometrickú pozíciu späť na chunk koordináty
	var cart_pos = _iso_to_cart(world_pos.x, world_pos.y)
	var new_chunk_pos = Vector2i(
		floori(cart_pos.x / CHUNK_SIZE),
		floori(cart_pos.y / CHUNK_SIZE)
	)
	
	if new_chunk_pos != player_chunk_pos:
		player_chunk_pos = new_chunk_pos
		_update_chunks()


func force_update() -> void:
	_update_chunks()


func unload_all_chunks() -> void:
	for chunk_pos in loaded_chunks.keys():
		_unload_chunk(chunk_pos)
	loaded_chunks.clear()
	print("[ChunkManager] Všetky chunky odstránené")


func get_chunk(chunk_coords: Vector2i) -> Node:
	return loaded_chunks.get(chunk_coords, null)


func _update_chunks() -> void:
	var chunks_to_load = _get_chunks_in_range(player_chunk_pos, LOAD_DISTANCE)
	
	for chunk_pos in chunks_to_load:
		if not loaded_chunks.has(chunk_pos):
			_load_chunk(chunk_pos)
	
	var chunks_to_unload: Array[Vector2i] = []
	for chunk_pos in loaded_chunks.keys():
		if _chunk_distance(chunk_pos, player_chunk_pos) > UNLOAD_DISTANCE:
			chunks_to_unload.append(chunk_pos)
	
	for chunk_pos in chunks_to_unload:
		_unload_chunk(chunk_pos)
	
	if chunks_to_load.size() > 0 or chunks_to_unload.size() > 0:
		chunks_updated.emit()


func _get_chunks_in_range(center: Vector2i, distance: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	
	for x in range(-distance, distance + 1):
		for y in range(-distance, distance + 1):
			var pos = Vector2i(center.x + x, center.y + y)
			if _chunk_distance(pos, center) <= distance:
				result.append(pos)
	
	return result


func _chunk_distance(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a - b).length()


func _load_chunk(chunk_coords: Vector2i) -> void:
	if loaded_chunks.has(chunk_coords):
		return
	
	if not chunk_scene:
		_create_placeholder_chunk(chunk_coords)
		return
	
	var chunk = chunk_scene.instantiate()
	chunk.chunk_coords = chunk_coords
	
	# Izometrická pozícia chunku
	var base_x = chunk_coords.x * CHUNK_SIZE
	var base_y = chunk_coords.y * CHUNK_SIZE
	chunk.position = _cart_to_iso(base_x, base_y)
	
	if chunk_container:
		chunk_container.add_child(chunk)
	else:
		add_child(chunk)
	
	loaded_chunks[chunk_coords] = chunk
	chunk_loaded.emit(chunk_coords)


func _create_placeholder_chunk(chunk_coords: Vector2i) -> void:
	var chunk = Node2D.new()
	chunk.name = "Chunk_%d_%d" % [chunk_coords.x, chunk_coords.y]
	
	var base_x = chunk_coords.x * CHUNK_SIZE
	var base_y = chunk_coords.y * CHUNK_SIZE
	chunk.position = _cart_to_iso(base_x, base_y)
	
	if chunk_container:
		chunk_container.add_child(chunk)
	else:
		add_child(chunk)
	
	loaded_chunks[chunk_coords] = chunk
	chunk_loaded.emit(chunk_coords)


func _unload_chunk(chunk_coords: Vector2i) -> void:
	if not loaded_chunks.has(chunk_coords):
		return
	
	var chunk = loaded_chunks[chunk_coords]
	if is_instance_valid(chunk):
		chunk.queue_free()
	
	loaded_chunks.erase(chunk_coords)
	chunk_unloaded.emit(chunk_coords)


## Konverzia kartézskych súradníc na izometrické
func _cart_to_iso(cart_x: float, cart_y: float) -> Vector2:
	var iso_x = (cart_x - cart_y) * (TILE_WIDTH / 2.0)
	var iso_y = (cart_x + cart_y) * (TILE_HEIGHT / 2.0)
	return Vector2(iso_x, iso_y)


## Konverzia izometrických súradníc na kartézske
func _iso_to_cart(iso_x: float, iso_y: float) -> Vector2:
	var cart_x = (iso_x / (TILE_WIDTH / 2.0) + iso_y / (TILE_HEIGHT / 2.0)) / 2.0
	var cart_y = (iso_y / (TILE_HEIGHT / 2.0) - iso_x / (TILE_WIDTH / 2.0)) / 2.0
	return Vector2(cart_x, cart_y)
