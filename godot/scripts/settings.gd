extends Node

const PATH := "user://settings.cfg"
var values := {"nick": "Игрок", "car": 0, "steering": "buttons", "sfx": 0.8, "quality": 2, "sensitivity": 1.0,
	"button_scale": 1.0, "button_offset": 0.0, "swap_sides": false, "fps": 60, "show_fps": false,
	"server": "", "token": "", "avatar": 0, "friends": {}, "bot_level": 1}
const LOCAL := "ws://127.0.0.1:8910"

func _ready() -> void:
	for bus in ["SFX"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for key in values:
			values[key] = cfg.get_value("main", key, values[key])
	apply()

## Свой адрес из настроек, иначе адрес, вшитый в проект (project.godot), иначе этот компьютер
func server_url() -> String:
	var own := str(values["server"]).strip_edges()
	if own != "" and own != LOCAL:
		return own
	var built := str(ProjectSettings.get_setting("rc_arena/server_url", ""))
	return built if built != "" else LOCAL

func get_value(key: String) -> Variant:
	return values[key]

func set_value(key: String, value: Variant) -> void:
	values[key] = value
	apply()
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("main", k, values[k])
	cfg.save(PATH)

func apply() -> void:
	for pair in [["SFX", "sfx"]]:
		var index := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(values[pair[1]]), 0.0001)))
	Engine.max_fps = int(values["fps"])
