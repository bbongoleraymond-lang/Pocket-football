extends RefCounted

const PATH = "user://settings.cfg"
const DEFAULTS = {
	"difficulty": "Semi-Pro", "half_minutes": 4, "game_speed": 1.0, "assist": true,
	"match_lighting": "Night Floodlights", "dynamic_lighting": true,
	"camera": 0, "zoom": 1.0, "height": 1.0,
	"quality": -1, "shadows": true, "msaa": true, "render_scale": 1.0, "crowd": true, "effects": true, "fullscreen": false,
	"vol_master": 0.9, "vol_music": 0.5, "vol_crowd": 0.7, "vol_voice": 0.8, "vol_sfx": 0.8,
	"touch_scale": 1.0, "touch_opacity": 0.8, "left_handed": false, "stick_size": 1.0, "vibration": true,
	"bound_keys": {}, "bound_pad": {}, "lineups": {}, "record": {}, "cup": {},
}

static var data = {}

static func load_all():
	data = DEFAULTS.duplicate(true)
	var file = ConfigFile.new()
	if file.load(PATH) == OK:
		for key in DEFAULTS:
			data[key] = file.get_value("settings", key, data[key])
	if data.quality < 0:
		var mobile = OS.has_feature("mobile")
		data.quality = 0 if mobile else 2
		data.render_scale = 0.8 if mobile else 1.0

static func save_all():
	var file = ConfigFile.new()
	for key in data:
		file.set_value("settings", key, data[key])
	file.save(PATH)

# Applies the settings that are not tied to a running match.
static func apply(viewport):
	viewport.msaa_3d = Viewport.MSAA_2X if data.msaa else Viewport.MSAA_DISABLED
	viewport.scaling_3d_scale = data.render_scale
	if not OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if data.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	for bus in ["Music", "Crowd", "Voice", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		_volume(bus, data["vol_" + bus.to_lower()])
	_volume("Master", data.vol_master)

static func _volume(bus, amount):
	var i = AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(amount, 0.001)))
	AudioServer.set_bus_mute(i, amount <= 0.01)

static func vibrate(ms):
	if data.get("vibration", false) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
