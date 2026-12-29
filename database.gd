extends RefCounted

const PATH = "res://data/teams.json"

static var teams = []

static func load_all():
	if not teams.is_empty():
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed == null:
		push_error("Could not read " + PATH)
		return
	teams = parsed.teams

# A copy that squad screens and substitutions may reorder freely.
static func team(i):
	return teams[i].duplicate(true)

# True when two shirt colours are too close to tell apart on the pitch.
static func clash(a, b):
	var x = Color(a)
	var y = Color(b)
	return Vector3(x.r - y.r, x.g - y.g, x.b - y.b).length() < 0.45
