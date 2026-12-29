extends Node

# Text commentary from data/commentary.json, read aloud by the device's
# text-to-speech voice when one is installed. Add lines to the file to extend it.
const PATH = "res://data/commentary.json"
const Settings = preload("res://scripts/core/settings.gd")
const URGENT = ["goal", "penalty", "red", "halftime", "fulltime"]

signal spoke(text)

var lines = {}
var voice = ""
var quiet = 0.0

func _ready():
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed != null:
		lines = parsed
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices = DisplayServer.tts_get_voices_for_language("en")
		if not voices.is_empty():
			voice = voices[0]

func _process(delta):
	quiet -= delta

func say(event, player, team):
	var urgent = event in URGENT
	if not lines.has(event) or (quiet > 0.0 and not urgent):
		return
	var options = lines[event]
	var text = String(options[randi() % options.size()]).replace("{player}", player).replace("{team}", team)
	quiet = 3.5
	spoke.emit(text)
	if voice != "" and Settings.data.vol_voice > 0.01:
		DisplayServer.tts_speak(text, voice, int(Settings.data.vol_voice * Settings.data.vol_master * 100.0), 1.0, 1.1, 0, urgent)

func _exit_tree():
	if voice != "":
		DisplayServer.tts_stop()
