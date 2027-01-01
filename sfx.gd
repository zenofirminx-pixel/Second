extends Node
# Sons synthétisés : aucun fichier audio nécessaire.

const RATE := 22050
var sounds := {}
var players: Array[AudioStreamPlayer] = []
var next := 0

func _ready() -> void:
	sounds["shot"] = _make(0.14, 0.9, 110.0, 22.0)
	sounds["enemy"] = _make(0.16, 0.7, 70.0, 18.0)
	sounds["hit"] = _make(0.06, 0.0, 900.0, 40.0)
	sounds["hurt"] = _make(0.22, 0.25, 90.0, 12.0)
	sounds["reload"] = _make(0.09, 0.6, 300.0, 35.0)
	sounds["boom"] = _make(0.8, 0.8, 45.0, 5.0)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

func _make(length: float, noise: float, freq: float, decay: float) -> AudioStreamWAV:
	var count := int(RATE * length)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var v := randf_range(-1.0, 1.0) * noise + sin(TAU * freq * t) * (1.0 - noise * 0.5)
		data.encode_s16(i * 2, int(clampf(v * exp(-decay * t), -1.0, 1.0) * 20000.0))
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
	p.play()
