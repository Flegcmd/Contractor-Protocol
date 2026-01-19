extends Node2D
class_name Chunk
## =============================================================================
## Chunk.gd - Jednotlivý chunk sveta s IZOMETRICKOU PROJEKCIOU
## =============================================================================
## Izometrická projekcia transformuje štvorce na kosoštvorce (diamanty)
## 
## Kartézske (x,y) → Izometrické (iso_x, iso_y):
##   iso_x = (x - y) * TILE_WIDTH / 2
##   iso_y = (x + y) * TILE_HEIGHT / 4
## =============================================================================

signal generation_complete

@export var chunk_coords: Vector2i = Vector2i.ZERO:
	set(value):
		chunk_coords = value
		name = "Chunk_%d_%d" % [value.x, value.y]

## 2D pole tile dát
var tiles: Array = []
var is_generated: bool = false

## Child nodes pre rendering
var terrain_layer: Node2D

## Izometrické konštanty
const TILE_WIDTH: int = 64   # Šírka TILE v IZOMETRICKEJ projekcii
const TILE_HEIGHT: int = 32  # Výška TILE v IZOMETRICKEJ projekcii (polovica šírky)
const CHUNK_SIZE: int = 32   # Počet tiles v chunku


func _ready() -> void:
	_create_layers()
	_generate_terrain()


func _create_layers() -> void:
	terrain_layer = Node2D.new()
	terrain_layer.name = "TerrainLayer"
	# Y-sort zapneme na vrstve - Godot automaticky triedi deti podľa Y pozície
	terrain_layer.y_sort_enabled = true
	add_child(terrain_layer)


func _generate_terrain() -> void:
	tiles = []
	tiles.resize(CHUNK_SIZE)
	
	for x in range(CHUNK_SIZE):
		tiles[x] = []
		tiles[x].resize(CHUNK_SIZE)
		
		for y in range(CHUNK_SIZE):
			# World pozícia pre noise sampling
			var world_x = (chunk_coords.x * CHUNK_SIZE + x) * TILE_WIDTH
			var world_y = (chunk_coords.y * CHUNK_SIZE + y) * TILE_WIDTH
			
			# Získame dáta od WorldManagera
			var tile_data = WorldManager.get_tile_data(world_x, world_y)
			tiles[x][y] = tile_data
			
			# Vytvoríme vizuálnu reprezentáciu
			_create_tile_visual(x, y, tile_data)
	
	is_generated = true
	generation_complete.emit()


## Vytvorí izometrický tile
func _create_tile_visual(local_x: int, local_y: int, tile_data: Dictionary) -> void:
	# Vypočítame izometrickú pozíciu
	var iso_pos = _cart_to_iso(local_x, local_y)
	
	# Vytvoríme Polygon2D v tvare diamantu
	var tile = Polygon2D.new()
	
	# Diamantový tvar (izometrický štvorec)
	var half_w = TILE_WIDTH / 2.0
	var half_h = TILE_HEIGHT / 2.0
	tile.polygon = PackedVector2Array([
		Vector2(0, -half_h),      # Hore
		Vector2(half_w, 0),       # Vpravo
		Vector2(0, half_h),       # Dole
		Vector2(-half_w, 0)       # Vľavo
	])
	
	# Pozícia - stred diamantu
	tile.position = iso_pos
	
	# Farba podľa biomu a výšky
	var base_color = tile_data.biome.color
	var height = tile_data.height
	
	# Upravíme farbu podľa výšky
	var height_modifier = lerp(0.6, 1.2, height)
	tile.color = Color(
		clamp(base_color.r * height_modifier, 0, 1),
		clamp(base_color.g * height_modifier, 0, 1),
		clamp(base_color.b * height_modifier, 0, 1)
	)
	
	# Pre Y-sorting nastavíme z_index podľa pozície
	# Tiles ďalej od kamery (vyššie Y) sa renderujú skôr
	tile.z_index = local_x + local_y
	
	terrain_layer.add_child(tile)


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


## Získa tile na lokálnych koordinátoch
func get_tile(local_x: int, local_y: int) -> Dictionary:
	if local_x < 0 or local_x >= CHUNK_SIZE:
		return {}
	if local_y < 0 or local_y >= CHUNK_SIZE:
		return {}
	return tiles[local_x][local_y]


## Získa výšku na world pozícii
func get_height_at_world(world_pos: Vector2) -> float:
	var local = _iso_to_cart(world_pos.x - position.x, world_pos.y - position.y)
	var tile = get_tile(int(local.x), int(local.y))
	return tile.get("height", 0.5)


## Aktualizuje chunk pozíciu pre izometrickú projekciu
func update_position_for_camera_rotation(direction: int) -> void:
	# Toto sa volá keď sa kamera otočí
	# Prepočítame pozíciu chunku podľa nového smeru
	var base_x = chunk_coords.x * CHUNK_SIZE
	var base_y = chunk_coords.y * CHUNK_SIZE
	
	match direction:
		0:  # NORTH - normálne
			position = _cart_to_iso(base_x, base_y)
		1:  # EAST - otočené o 90°
			position = _cart_to_iso(-base_y, base_x)
		2:  # SOUTH - otočené o 180°
			position = _cart_to_iso(-base_x, -base_y)
		3:  # WEST - otočené o 270°
			position = _cart_to_iso(base_y, -base_x)
