extends Node
## =============================================================================
## ModLoader.gd - Správca modov
## =============================================================================
## Toto je základný systém pre načítavanie modov.
## 
## Ako funguje moddovanie:
## 1. Modderi vytvárajú priečinky v res://mods/ alebo user://mods/
## 2. Každý mod má mod.json s metadátami
## 3. ModLoader načíta mody pri štarte hry
## 4. Mody môžu pridávať obsah, modifikovať dáta, pridávať skripty
##
## Pre začiatočníkov:
## - res:// = priečinok projektu (počas vývoja)
## - user:// = priečinok používateľa (po exportovaní hry)
## =============================================================================

## ---------------------------------------------------------------------------
## SIGNÁLY
## ---------------------------------------------------------------------------

signal mods_loaded(mod_count: int)
signal mod_load_error(mod_id: String, error: String)


## ---------------------------------------------------------------------------
## PREMENNÉ
## ---------------------------------------------------------------------------

## Zoznam načítaných modov
var loaded_mods: Dictionary = {}  # mod_id -> ModInfo

## Poradie načítavania modov
var load_order: Array[String] = []

## Cesty kde hľadáme mody
var mod_paths: Array[String] = [
	"res://mods/",    # Vývoj
	"user://mods/"    # Produkcia
]


## ---------------------------------------------------------------------------
## TRIEDY
## ---------------------------------------------------------------------------

## Informácie o mode
class ModInfo:
	var id: String
	var name: String
	var version: String
	var author: String
	var description: String
	var dependencies: Array
	var load_priority: int
	var path: String
	var scripts: Array
	var data_overrides: Array
	var is_loaded: bool = false


## ---------------------------------------------------------------------------
## LIFECYCLE FUNKCIE
## ---------------------------------------------------------------------------

func _ready() -> void:
	# Vytvoríme mod priečinky ak neexistujú
	_ensure_mod_directories()
	
	print("[ModLoader] Inicializovaný")
	print("[ModLoader] Mod priečinky: ", mod_paths)


## ---------------------------------------------------------------------------
## VEREJNÉ FUNKCIE
## ---------------------------------------------------------------------------

## Načíta všetky dostupné mody
func load_all_mods() -> void:
	print("[ModLoader] Hľadám mody...")
	
	var found_mods: Array[ModInfo] = []
	
	# Prejdeme všetky mod cesty
	for mod_path in mod_paths:
		var mods_in_path = _scan_directory_for_mods(mod_path)
		found_mods.append_array(mods_in_path)
	
	# Zoradíme podľa load_priority
	found_mods.sort_custom(func(a, b): return a.load_priority < b.load_priority)
	
	# Načítame mody
	for mod_info in found_mods:
		_load_mod(mod_info)
	
	mods_loaded.emit(loaded_mods.size())
	print("[ModLoader] Načítaných ", loaded_mods.size(), " modov")


## Získa informácie o mode
func get_mod_info(mod_id: String) -> ModInfo:
	return loaded_mods.get(mod_id, null)


## Získa zoznam všetkých načítaných modov
func get_loaded_mods() -> Array:
	return loaded_mods.values()


## Skontroluje či je mod načítaný
func is_mod_loaded(mod_id: String) -> bool:
	return loaded_mods.has(mod_id)


## ---------------------------------------------------------------------------
## MOD API - Funkcie pre modderov
## ---------------------------------------------------------------------------

## Registruje nový typ tile
func register_tile(tile_data: Dictionary) -> bool:
	if not tile_data.has("id"):
		push_error("[ModLoader] Tile musí mať 'id'")
		return false
	
	# Tu by sme pridali tile do systému
	# (implementujeme keď budeme mať tile systém)
	print("[ModLoader] Registrovaný tile: ", tile_data.id)
	return true


## Registruje novú štruktúru
func register_structure(structure_data: Dictionary) -> bool:
	if not structure_data.has("id"):
		push_error("[ModLoader] Štruktúra musí mať 'id'")
		return false
	
	print("[ModLoader] Registrovaná štruktúra: ", structure_data.id)
	return true


## Registruje nový biom
func register_biome(biome_data: Dictionary) -> bool:
	if not biome_data.has("id"):
		push_error("[ModLoader] Biom musí mať 'id'")
		return false
	
	print("[ModLoader] Registrovaný biom: ", biome_data.id)
	return true


## Event hook systém
var _event_hooks: Dictionary = {}

## Zaregistruje callback pre event
func on(event_name: String, callback: Callable) -> void:
	if not _event_hooks.has(event_name):
		_event_hooks[event_name] = []
	_event_hooks[event_name].append(callback)


## Vyvolá event
func emit_mod_event(event_name: String, data = null) -> void:
	if not _event_hooks.has(event_name):
		return
	
	for callback in _event_hooks[event_name]:
		if callback.is_valid():
			callback.call(data)


## ---------------------------------------------------------------------------
## PRIVÁTNE FUNKCIE
## ---------------------------------------------------------------------------

## Zabezpečí existenciu mod priečinkov
func _ensure_mod_directories() -> void:
	for path in mod_paths:
		var dir = DirAccess.open(path.get_base_dir())
		if dir:
			if not dir.dir_exists(path.get_file()):
				dir.make_dir(path.get_file())


## Skenuje priečinok pre mody
func _scan_directory_for_mods(path: String) -> Array[ModInfo]:
	var mods: Array[ModInfo] = []
	
	var dir = DirAccess.open(path)
	if not dir:
		return mods
	
	dir.list_dir_begin()
	var folder_name = dir.get_next()
	
	while folder_name != "":
		if dir.current_is_dir() and not folder_name.begins_with("."):
			var mod_path = path + folder_name + "/"
			var mod_info = _load_mod_info(mod_path)
			if mod_info:
				mods.append(mod_info)
		folder_name = dir.get_next()
	
	dir.list_dir_end()
	
	return mods


## Načíta mod.json a vytvorí ModInfo
func _load_mod_info(mod_path: String) -> ModInfo:
	var json_path = mod_path + "mod.json"
	
	if not FileAccess.file_exists(json_path):
		return null
	
	var file = FileAccess.open(json_path, FileAccess.READ)
	if not file:
		return null
	
	var json_text = file.get_as_text()
	file.close()
	
	var json = JSON.new()
	var error = json.parse(json_text)
	if error != OK:
		push_error("[ModLoader] Chyba pri parsovaní ", json_path, ": ", json.get_error_message())
		return null
	
	var data = json.data
	if not data is Dictionary:
		return null
	
	var info = ModInfo.new()
	info.id = data.get("id", "")
	info.name = data.get("name", info.id)
	info.version = data.get("version", "1.0.0")
	info.author = data.get("author", "Unknown")
	info.description = data.get("description", "")
	info.dependencies = data.get("dependencies", [])
	info.load_priority = data.get("load_order", 100)
	info.path = mod_path
	info.scripts = data.get("scripts", [])
	info.data_overrides = data.get("data_overrides", [])
	
	if info.id == "":
		push_error("[ModLoader] Mod v ", mod_path, " nemá 'id'")
		return null
	
	return info


## Načíta konkrétny mod
func _load_mod(mod_info: ModInfo) -> void:
	# Skontrolujeme závislosti
	for dep in mod_info.dependencies:
		if not loaded_mods.has(dep):
			mod_load_error.emit(mod_info.id, "Chýbajúca závislosť: " + dep)
			return
	
	# Načítame skripty
	for script_path in mod_info.scripts:
		var full_path = mod_info.path + script_path
		if FileAccess.file_exists(full_path):
			var script = load(full_path)
			if script:
				# Vytvoríme inštanciu a pridáme do stromu
				var instance = Node.new()
				instance.set_script(script)
				instance.name = "Mod_" + mod_info.id
				add_child(instance)
	
	# Načítame data overrides
	for data_path in mod_info.data_overrides:
		_load_data_override(mod_info.path + data_path)
	
	mod_info.is_loaded = true
	loaded_mods[mod_info.id] = mod_info
	load_order.append(mod_info.id)
	
	print("[ModLoader] Načítaný mod: ", mod_info.name, " v", mod_info.version)


## Načíta a aplikuje data override
func _load_data_override(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	
	# Tu by sme načítali JSON a zlúčili s existujúcimi dátami
	# (implementujeme keď budeme mať data systém)
	print("[ModLoader] Data override: ", path)
