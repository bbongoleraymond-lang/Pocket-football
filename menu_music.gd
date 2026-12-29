extends Node

# An original eight-bar loop synthesised at start-up.
const RATE = 16000
const Style = preload("res://scripts/ui/style.gd")
static var loop: AudioStreamWAV

var player: AudioStreamPlayer

func _ready():
	if loop == null:
		loop = _compose()
	player = AudioStreamPlayer.new()
	player.stream = loop
	player.bus = "Music"
	player.volume_db = -9.0
	add_child(player)
	player.play()
	var click = AudioStreamWAV.new()
	var data = PackedByteArray()
	data.resize(1600)
	for i in 800:
		var t = float(i) / RATE
		data.encode_s16(i * 2, int(sin(TAU * 900.0 * t) * exp(-t * 90.0) * 14000.0))
	click.format = AudioStreamWAV.FORMAT_16_BITS
	click.mix_rate = RATE
	click.data = data
	var sfx = AudioStreamPlayer.new()
	sfx.stream = click
	sfx.bus = "SFX"
	add_child(sfx)
	Style.use_click(sfx)

func _compose():
	var beat = 0.5
	var chords = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]
	var count = int(RATE * beat * 16)
	var data = PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t = float(i) / RATE
		var b = fposmod(t, beat)
		var chord = chords[int(t / (beat * 4.0)) % 4]
		var v = 0.0
		for note in chord:
			v += sin(TAU * _hz(note) * t) * 0.07
		var step = int(t / (beat / 2.0))
		var arp = fposmod(t, beat / 2.0)
		v += sin(TAU * _hz(chord[step % 3] + 12) * t) * exp(-arp * 11.0) * 0.12
		v += sin(TAU * _hz(chord[0] - 24) * t) * exp(-b * 4.0) * 0.22
		v += sin(TAU * (45.0 * b + 6.0 * (1.0 - exp(-b * 25.0)))) * exp(-b * 9.0) * 0.4
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 24000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = count
	return w

func _hz(note):
	return 440.0 * pow(2.0, (note - 69) / 12.0)

func playing(on):
	if on and not player.playing:
		player.play()
	elif not on:
		player.stop()
