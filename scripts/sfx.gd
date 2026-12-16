extends Node
## Tiny retro sound effects generated in code (no audio files needed).
## Usage: Sfx.play("jump")

const MIX_RATE := 22050
const VOICES := 8

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	# name: [start Hz, end Hz, seconds, wave, volume]
	_streams["jump"] = _make([[320, 640, 0.12, "square", 0.25]])
	_streams["double_jump"] = _make([[480, 960, 0.12, "square", 0.22]])
	_streams["dash"] = _make([[900, 200, 0.14, "noise", 0.25]])
	_streams["gem"] = _make([[880, 880, 0.06, "square", 0.2], [1320, 1320, 0.1, "square", 0.2]])
	_streams["death"] = _make([[400, 60, 0.4, "saw", 0.3], [100, 40, 0.2, "noise", 0.3]])
	_streams["checkpoint"] = _make([[523, 523, 0.08, "triangle", 0.35], [659, 659, 0.08, "triangle", 0.35], [784, 784, 0.16, "triangle", 0.35]])
	_streams["stomp"] = _make([[300, 80, 0.12, "noise", 0.3], [220, 440, 0.08, "square", 0.2]])
	_streams["lever"] = _make([[220, 120, 0.05, "noise", 0.3], [660, 660, 0.06, "square", 0.2], [990, 990, 0.09, "square", 0.2]])
	_streams["bounce"] = _make([[200, 900, 0.2, "triangle", 0.4]])
	_streams["crumble"] = _make([[180, 60, 0.25, "noise", 0.2]])
	_streams["win"] = _make([[523, 523, 0.1, "square", 0.2], [659, 659, 0.1, "square", 0.2], [784, 784, 0.1, "square", 0.2], [1046, 1046, 0.3, "square", 0.2]])
	_streams["roar"] = _make([[140, 60, 0.7, "saw", 0.35], [70, 40, 0.4, "noise", 0.3]])
	_streams["slam"] = _make([[120, 30, 0.35, "noise", 0.45], [80, 40, 0.2, "saw", 0.3]])
	_streams["boss_hit"] = _make([[500, 120, 0.25, "square", 0.3], [200, 60, 0.25, "noise", 0.3]])
	_streams["wall_jump"] = _make([[400, 800, 0.1, "triangle", 0.3]])
	_streams["warp"] = _make([[300, 1200, 0.12, "triangle", 0.3], [1200, 500, 0.12, "triangle", 0.25]])
	_streams["flame"] = _make([[600, 200, 0.45, "noise", 0.22]])
	_streams["cast"] = _make([[200, 700, 0.18, "saw", 0.2], [700, 350, 0.12, "triangle", 0.2]])
	_streams["vanish"] = _make([[900, 150, 0.3, "triangle", 0.3]])
	_streams["laugh"] = _make([[180, 150, 0.12, "saw", 0.3], [170, 140, 0.12, "saw", 0.3], [160, 120, 0.2, "saw", 0.3]])
	_streams["glug"] = _make([[320, 140, 0.18, "triangle", 0.3], [240, 90, 0.22, "triangle", 0.28]])
	_streams["boom"] = _make([[260, 40, 0.35, "noise", 0.4], [120, 50, 0.2, "square", 0.2]])
	_streams["cannon"] = _make([[160, 40, 0.3, "noise", 0.45], [90, 50, 0.25, "square", 0.25]])
	_streams["honk"] = _make([[330, 300, 0.12, "square", 0.25], [440, 420, 0.16, "square", 0.25]])
	_streams["neigh"] = _make([[700, 1000, 0.1, "saw", 0.2], [1000, 800, 0.08, "saw", 0.2], [950, 1150, 0.08, "saw", 0.2], [1100, 500, 0.3, "saw", 0.2]])
	_streams["scream"] = _make([[700, 1300, 0.1, "saw", 0.22], [1300, 1150, 0.3, "saw", 0.22], [1150, 1500, 0.14, "saw", 0.2], [1500, 1350, 0.25, "saw", 0.2], [1350, 600, 0.3, "saw", 0.18]])
	_streams["zap"] = _make([[1600, 300, 0.25, "noise", 0.35], [900, 1800, 0.12, "square", 0.2], [1800, 400, 0.2, "saw", 0.2]])
	_streams["key"] = _make([[1320, 1320, 0.05, "triangle", 0.3], [1760, 1760, 0.05, "triangle", 0.3], [2093, 2093, 0.12, "triangle", 0.3]])
	_streams["unlock"] = _make([[300, 300, 0.05, "square", 0.3], [120, 120, 0.06, "noise", 0.3], [523, 523, 0.08, "triangle", 0.3], [784, 784, 0.18, "triangle", 0.3]])
	_streams["key_lost"] = _make([[880, 660, 0.1, "triangle", 0.3], [660, 440, 0.16, "triangle", 0.3]])
	_streams["groan"] = _make([[150, 120, 0.25, "saw", 0.25], [120, 95, 0.35, "saw", 0.25]])
	_streams["splat"] = _make([[260, 60, 0.18, "noise", 0.35], [140, 70, 0.1, "square", 0.2]])
	_streams["dig"] = _make([[90, 60, 0.15, "noise", 0.3], [110, 70, 0.15, "noise", 0.3], [140, 60, 0.2, "noise", 0.3]])
	_streams["tick"] = _make([[1500, 1100, 0.025, "triangle", 0.14]])
	_streams["click"] = _make([[660, 660, 0.04, "square", 0.15]])
	_streams["hover"] = _make([[440, 440, 0.025, "triangle", 0.12]])
	_streams["giggle"] = _make([[900, 1200, 0.06, "square", 0.16], [1000, 1300, 0.06, "square", 0.16], [1100, 1450, 0.06, "square", 0.16], [1200, 900, 0.1, "square", 0.14]])
	_streams["squeak"] = _make([[1400, 2200, 0.08, "triangle", 0.3], [2200, 600, 0.2, "triangle", 0.25]])
	_streams["skitter"] = _make([[2400, 1800, 0.03, "noise", 0.12], [2000, 1600, 0.03, "noise", 0.1], [2600, 1900, 0.03, "noise", 0.12], [2200, 1500, 0.04, "noise", 0.1]])
	_streams["bleat"] = _make([[520, 470, 0.1, "saw", 0.26], [540, 450, 0.1, "saw", 0.26], [520, 430, 0.1, "saw", 0.26], [500, 360, 0.25, "saw", 0.24]])
	_streams["nom"] = _make([[320, 160, 0.07, "square", 0.25], [240, 110, 0.12, "noise", 0.3]])
	_streams["spit"] = _make([[180, 900, 0.1, "noise", 0.3], [700, 300, 0.12, "triangle", 0.2]])
	_streams["morph"] = _make([[300, 1400, 0.15, "triangle", 0.3], [1400, 700, 0.1, "square", 0.18], [700, 1600, 0.15, "triangle", 0.25]])
	_streams["burp"] = _make([[110, 70, 0.3, "saw", 0.35], [90, 60, 0.25, "noise", 0.2]])
	_streams["thwip"] = _make([[1400, 500, 0.09, "noise", 0.18], [700, 300, 0.08, "triangle", 0.15]])
	_streams["hatch"] = _make([[1800, 900, 0.04, "noise", 0.2], [1200, 700, 0.05, "noise", 0.18], [500, 900, 0.08, "square", 0.12]])
	_streams["bark"] = _make([[520, 300, 0.07, "saw", 0.28], [600, 340, 0.09, "saw", 0.26]])
	_streams["fizz"] = _make([[3000, 2200, 0.2, "noise", 0.14], [2600, 1800, 0.2, "noise", 0.12]])
	_streams["snipe"] = _make([[2400, 300, 0.05, "noise", 0.45], [420, 60, 0.3, "noise", 0.3]])
	_streams["meow"] = _make([[520, 900, 0.09, "triangle", 0.3], [900, 560, 0.22, "triangle", 0.3]])
	_streams["hiss"] = _make([[1800, 1200, 0.25, "noise", 0.18]])
	_streams["toot"] = _make([[587, 587, 0.14, "square", 0.18], [740, 740, 0.22, "square", 0.18]])
	# William the Warp Demon (levels 76-80)
	_streams["blink"] = _make([[600, 1200, 0.12, "triangle", 0.18]])
	_streams["clap"] = _make([[2000, 400, 0.06, "noise", 0.45], [1200, 300, 0.08, "noise", 0.3]])
	_streams["snap"] = _make([[3000, 1500, 0.03, "noise", 0.4], [900, 900, 0.05, "square", 0.12]])
	_streams["void"] = _make([[90, 50, 0.8, "saw", 0.3], [60, 40, 0.6, "noise", 0.3]])
	_streams["whisper"] = _make([[2500, 2200, 0.5, "noise", 0.08], [2200, 1800, 0.6, "noise", 0.06]])
	_streams["beam"] = _make([[220, 220, 0.08, "saw", 0.16], [240, 200, 0.12, "saw", 0.2], [200, 260, 0.12, "saw", 0.2], [260, 140, 0.18, "saw", 0.18]])


func play(sound: String, pitch: float = 1.0) -> void:
	if not _streams.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[sound]
	p.pitch_scale = pitch
	p.play()


func _make(parts: Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for part in parts:
		var f0: float = part[0]
		var f1: float = part[1]
		var dur: float = part[2]
		var wave: String = part[3]
		var vol: float = part[4]
		var n := int(dur * MIX_RATE)
		for i in n:
			var t := float(i) / n
			var freq := lerpf(f0, f1, t)
			phase = fmod(phase + freq / MIX_RATE, 1.0)
			var s := 0.0
			match wave:
				"square":
					s = 1.0 if phase < 0.5 else -1.0
				"triangle":
					s = 4.0 * absf(phase - 0.5) - 1.0
				"saw":
					s = 2.0 * phase - 1.0
				"noise":
					s = rng.randf_range(-1.0, 1.0)
			# quick attack, smooth release
			var env := minf(1.0, t * 40.0) * (1.0 - t) * (1.0 - t)
			var v := int(clampf(s * vol * env, -1.0, 1.0) * 32767.0)
			data.append(v & 0xFF)
			data.append((v >> 8) & 0xFF)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream
