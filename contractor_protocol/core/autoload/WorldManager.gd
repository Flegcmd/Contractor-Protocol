extends Node
## =============================================================================
## WorldManager.gd - Správca sveta
## =============================================================================
## Zodpovednosti:
## - Správa seedu pre procedurálnu generáciu
## - Noise generátory pre terén
## - Biomy a ich distribúcia
## - Koordinácia s ChunkManagerom
## =============================================================================

## ---------------------------------------------------------------------------
## SIGNÁLY
## ---------------------------------------------------------------------------

signal world_initialized(world_seed: int)
signal world_cleaned


## ---------------------------------------------------------------------------
## PREMENNÉ
## ---------------------------------------------------------------------------

## Seed sveta - rovnaký seed = rovnaký svet
var world_seed: int = 0

## Noise generátory pre rôzne účely
## FastNoiseLite je vstavaná trieda v Godote pre procedurálny noise
var terrain_noise: FastNoiseLite      # Základná výška terénu
var moisture_noise: FastNoiseLite     # Vlhkosť (pre biomy)
var temperature_noise: FastNoiseLite  # Teplota (pre biomy)
var detail_noise: FastNoiseLite       # Detailný noise pre variácie

## Či je svet inicializovaný
var is_initialized: bool = false


## ---------------------------------------------------------------------------
## NOISE NASTAVENIA
## ---------------------------------------------------------------------------
## Tieto hodnoty ovplyvňujú ako vyzerá generovaný terén

const TERRAIN_SETTINGS = {
	"frequency": 0.005,      # Ako "zoomnutý" je noise (menšie = väčšie kopce)
	"octaves": 4,            # Počet vrstiev detailov
	"lacunarity": 2.0,       # Ako rýchlo sa zmenšuje frekvencia
	"gain": 0.5              # Ako rýchlo sa zmenšuje amplitúda
}

const MOISTURE_SETTINGS = {
	"frequency": 0.008,
	"octaves": 3,
	"lacunarity": 2.0,
	"gain": 0.5
}

const TEMPERATURE_SETTINGS = {
	"frequency": 0.003,
	"octaves": 2,
	"lacunarity": 2.0,
	"gain": 0.5
}


## ---------------------------------------------------------------------------
## LIFECYCLE FUNKCIE
## ---------------------------------------------------------------------------

func _ready() -> void:
	print("[WorldManager] Inicializovaný")


## ---------------------------------------------------------------------------
## VEREJNÉ FUNKCIE
## ---------------------------------------------------------------------------

## Inicializuje svet s daným seedom
func initialize_world(seed_value: int) -> void:
	world_seed = seed_value
	
	# Vytvoríme noise generátory
	_setup_noise_generators()
	
	is_initialized = true
	world_initialized.emit(world_seed)
	
	print("[WorldManager] Svet inicializovaný so seedom: ", world_seed)


## Vyčistí svet (pri návrate do menu)
func cleanup_world() -> void:
	is_initialized = false
	
	# Vyčistíme chunky
	if ChunkManager:
		ChunkManager.unload_all_chunks()
	
	world_cleaned.emit()
	print("[WorldManager] Svet vyčistený")


## Získa výšku terénu na daných súradniciach
## Vracia hodnotu 0.0 - 1.0
func get_terrain_height(world_x: float, world_y: float) -> float:
	if not is_initialized:
		return 0.5
	
	# Získame základnú výšku z noise
	var base_height = terrain_noise.get_noise_2d(world_x, world_y)
	
	# Noise vracia -1 až 1, normalizujeme na 0 až 1
	base_height = (base_height + 1.0) / 2.0
	
	# Pridáme detail noise pre zaujímavejší terén
	var detail = detail_noise.get_noise_2d(world_x * 2, world_y * 2)
	detail = (detail + 1.0) / 2.0 * 0.1  # Malý vplyv
	
	return clamp(base_height + detail, 0.0, 1.0)


## Získa biom na daných súradniciach
## Vracia Dictionary s informáciami o biome
func get_biome_at(world_x: float, world_y: float) -> Dictionary:
	if not is_initialized:
		return _get_default_biome()
	
	# Získame vlhkosť a teplotu
	var moisture = (moisture_noise.get_noise_2d(world_x, world_y) + 1.0) / 2.0
	var temperature = (temperature_noise.get_noise_2d(world_x, world_y) + 1.0) / 2.0
	
	# Určíme biom podľa kombinácie vlhkosti a teploty
	return _determine_biome(moisture, temperature)


## Získa všetky terénne dáta pre tile na pozícii
func get_tile_data(world_x: float, world_y: float) -> Dictionary:
	var height = get_terrain_height(world_x, world_y)
	var biome = get_biome_at(world_x, world_y)
	
	return {
		"height": height,
		"biome": biome,
		"tile_type": _determine_tile_type(height, biome)
	}


## ---------------------------------------------------------------------------
## PRIVÁTNE FUNKCIE
## ---------------------------------------------------------------------------

## Nastaví noise generátory
func _setup_noise_generators() -> void:
	# Terrain noise
	terrain_noise = FastNoiseLite.new()
	terrain_noise.seed = world_seed
	terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	terrain_noise.frequency = TERRAIN_SETTINGS.frequency
	terrain_noise.fractal_octaves = TERRAIN_SETTINGS.octaves
	terrain_noise.fractal_lacunarity = TERRAIN_SETTINGS.lacunarity
	terrain_noise.fractal_gain = TERRAIN_SETTINGS.gain
	
	# Moisture noise (iný seed pre variáciu)
	moisture_noise = FastNoiseLite.new()
	moisture_noise.seed = world_seed + 1000
	moisture_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	moisture_noise.frequency = MOISTURE_SETTINGS.frequency
	moisture_noise.fractal_octaves = MOISTURE_SETTINGS.octaves
	
	# Temperature noise
	temperature_noise = FastNoiseLite.new()
	temperature_noise.seed = world_seed + 2000
	temperature_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	temperature_noise.frequency = TEMPERATURE_SETTINGS.frequency
	temperature_noise.fractal_octaves = TEMPERATURE_SETTINGS.octaves
	
	# Detail noise
	detail_noise = FastNoiseLite.new()
	detail_noise.seed = world_seed + 3000
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	detail_noise.frequency = 0.02
	detail_noise.fractal_octaves = 2


## Určí biom podľa vlhkosti a teploty
func _determine_biome(moisture: float, temperature: float) -> Dictionary:
	# Jednoduchá biom mapa:
	#
	#  Teplota →
	#  ↑        COLD         TEMPERATE       HOT
	#  |  DRY   Tundra       Plains          Desert
	#  V  WET   Taiga        Forest          Jungle
	#  Vlhkosť
	
	var biome_name: String
	var biome_color: Color
	
	if temperature < 0.33:  # Studené
		if moisture < 0.5:
			biome_name = "tundra"
			biome_color = Color(0.8, 0.85, 0.9)  # Bielo-sivá
		else:
			biome_name = "taiga"
			biome_color = Color(0.2, 0.4, 0.3)  # Tmavo zelená
	elif temperature < 0.66:  # Mierne
		if moisture < 0.5:
			biome_name = "plains"
			biome_color = Color(0.6, 0.8, 0.4)  # Svetlo zelená
		else:
			biome_name = "forest"
			biome_color = Color(0.2, 0.6, 0.2)  # Zelená
	else:  # Horúce
		if moisture < 0.5:
			biome_name = "desert"
			biome_color = Color(0.9, 0.85, 0.6)  # Piesková
		else:
			biome_name = "jungle"
			biome_color = Color(0.1, 0.5, 0.2)  # Tmavo zelená
	
	return {
		"name": biome_name,
		"color": biome_color,
		"moisture": moisture,
		"temperature": temperature
	}


## Predvolený biom (keď svet nie je inicializovaný)
func _get_default_biome() -> Dictionary:
	return {
		"name": "plains",
		"color": Color(0.6, 0.8, 0.4),
		"moisture": 0.5,
		"temperature": 0.5
	}


## Určí typ tile podľa výšky a biomu
func _determine_tile_type(height: float, biome: Dictionary) -> String:
	# Voda (nízke oblasti)
	if height < 0.3:
		return "water_deep" if height < 0.2 else "water_shallow"
	
	# Pláž (tesne nad vodou)
	if height < 0.35:
		return "sand"
	
	# Hory (vysoké oblasti)
	if height > 0.8:
		return "rock" if height < 0.9 else "snow"
	
	# Zvyšok závisí od biomu
	match biome.name:
		"desert":
			return "sand"
		"tundra":
			return "snow" if height > 0.6 else "dirt"
		"taiga", "forest":
			return "grass_forest"
		"jungle":
			return "grass_jungle"
		_:
			return "grass"
