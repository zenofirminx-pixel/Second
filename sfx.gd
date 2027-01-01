extends Node
# Sons synthétisés : aucun fichier audio nécessaire.

const RATE := 44100
var sounds := {}
var players: Array[AudioStreamPlayer] = []
var next := 0

func _ready() -> void:
	sounds["shot"] = _gun(0.7, 1.0, 140.0, 9.0)
	sounds["sniper"] = _gun(1.6, 1.3, 95.0, 3.5)
	sounds["enemy"] = _gun(0.8, 0.8, 110.0, 7.0)
	sounds["boom"] = _gun(2.0, 2.2, 55.0, 2.5)
	sounds["hit"] = _clicks(0.08, [0.0], 1800.0)
	sounds["hurt"] = _gun(0.25, 0.4, 90.0, 20.0)
	sounds["reload"] = _clicks(0.75, [0.0, 0.32, 0.6], 2600.0)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

# Détonation : claquement, souffle, coup grave, puis échos de la rue.
func _gun(length: float, body: float, freq: float, tail: float) -> AudioStreamWAV:
	var count := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(count)
	var low := 0.0
	var rumble := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		low += (n - low) * 0.22
		rumble += (n - rumble) * 0.04
		phase += TAU * (freq * 0.35 + freq * exp(-t * 30.0)) / RATE
		var crack := (n - low) * exp(-t * 180.0) * 1.6
		var blast := low * exp(-t * 28.0) * 1.8 * body
		var thump := sin(phase) * exp(-t * 18.0) * 0.9 * body
		var air := rumble * exp(-t * tail) * 1.4 * body
		out[i] = crack + blast + thump + air
	for echo in [[0.09, 0.28], [0.21, 0.16], [0.37, 0.09]]:
		var d := int(echo[0] * RATE)
		for i in range(count - 1, d - 1, -1):
			out[i] += out[i - d] * echo[1]
	return _wav(out)

# Chocs métalliques courts (rechargement, impact).
func _clicks(length: float, times: Array, freq: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(RATE * length))
	for start in times:
		var first := int(start * RATE)
		for i in range(first, mini(first + int(RATE * 0.08), out.size())):
			var t := float(i - first) / RATE
			out[i] += (randf_range(-0.7, 0.7) + sin(TAU * freq * t) * 0.4 + sin(TAU * freq * 1.47 * t) * 0.3) * exp(-t * 90.0)
	return _wav(out)

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	var fade := int(RATE * 0.02)
	for i in samples.size():
		var v := tanh(samples[i]) * minf(1.0, float(samples.size() - i) / fade)
		data.encode_s16(i * 2, int(v * 28000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav

func play(name: String, volume_db := 0.0) -> void:
	var p := players[next]
	next = (next + 1) % players.size()
	p.stream = sounds[name]
	p.volume_db = volume_db
	# Légère variation : deux tirs ne sonnent jamais pareil.
	p.pitch_scale = randf_range(0.93, 1.07)
	p.play()
