extends Node

# All match sounds are synthesised at start-up, so no audio files are needed.
const RATE = 22050
const SOUNDS = {
	"whistle": [0.55, -12.0], "kick": [0.14, -5.0], "net": [0.5, -8.0], "save": [0.2, -4.0],
	"tackle": [0.22, -9.0], "post": [0.6, -8.0], "cheer": [3.5, -6.0],
}
static var cache = {}

var players = {}
var crowd: AudioStreamPlayer
var roll: AudioStreamPlayer

func _ready():
	for kind in SOUNDS:
		players[kind] = _player(_stream(kind, SOUNDS[kind][0]), SOUNDS[kind][1], "SFX")
	crowd = _player(_stream("crowd", 4.0, true), -18.0, "Crowd")
	players.cheer.bus = "Crowd"
	roll = _player(_stream("roll", 1.0, true), -60.0, "SFX")
	crowd.play()
	roll.play()

func _player(stream, db, bus):
	var p = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.bus = bus
	add_child(p)
	return p

func _stream(kind, seconds, loop = false):
	if not cache.has(kind):
		cache[kind] = _make(kind, seconds, loop)
	return cache[kind]

func _make(kind, seconds, loop):
	var count = int(seconds * RATE)
	var data = PackedByteArray()
	data.resize(count * 2)
	var smooth = 0.0
	for i in count:
		var t = float(i) / RATE
		var noise = randf_range(-1.0, 1.0)
		var v = 0.0
		if kind == "crowd":
			smooth = lerpf(smooth, noise, 0.12)
			v = smooth * (0.75 + 0.2 * sin(TAU * 0.5 * t))
		elif kind == "cheer":
			smooth = lerpf(smooth, noise, 0.3)
			v = smooth * minf(t * 6.0, 1.0) * exp(-maxf(0.0, t - 1.2) * 1.3)
		elif kind == "roll":
			smooth = lerpf(smooth, noise, 0.05)
			v = smooth
		elif kind == "whistle":
			v = sin(TAU * 2350.0 * t + sin(TAU * 28.0 * t) * 2.0) * 0.5
		elif kind == "net":
			smooth = lerpf(smooth, noise, 0.5)
			v = smooth * exp(-t * 9.0)
		elif kind == "post":
			v = (sin(TAU * 820.0 * t) + sin(TAU * 1310.0 * t) * 0.5) * 0.5 * exp(-t * 7.0)
		elif kind == "save":
			v = (sin(TAU * 170.0 * t) * 0.6 + noise * 0.7) * exp(-t * 28.0)
		elif kind == "tackle":
			smooth = lerpf(smooth, noise, 0.2)
			v = (smooth + sin(TAU * 70.0 * t) * 0.5) * exp(-t * 18.0)
		else:
			v = (sin(TAU * 110.0 * t) + noise * 0.4) * exp(-t * 35.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = count
	return w

func play(kind):
	players[kind].play()

func rolling(speed):
	roll.volume_db = lerpf(-50.0, -14.0, clampf(speed / 20.0, 0.0, 1.0)) if speed > 0.5 else -60.0

func excite(amount):
	crowd.volume_db = lerpf(-20.0, -4.0, clampf(amount, 0.0, 1.0))
