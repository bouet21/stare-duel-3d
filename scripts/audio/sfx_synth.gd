class_name SfxSynth
extends RefCounted

## Generates realistic multi-layered procedural AudioStreamWAV sound effects:
## - Layered CS2-style pistol shot (supersonic crack + muzzle thump + slide clack + arena tail)
## - Crisp metallic headshot dink, ricochet ping, multi-stage reload, wall impact thud, melee & freeze

const SAMPLE_RATE: int = 44100
const CUSTOM_SOUND_MAP: Dictionary = {
	"pistol": "res://assets/audio/silent-short-shot.mp3",
	"pistol_distant": "res://assets/audio/silent-short-shot.mp3",
	"reload": "res://assets/audio/tactical-pistol-reloading.mp3",
	"reload_start": "res://assets/audio/tactical-pistol-reloading.mp3",
	"hit": "res://assets/audio/hitmarker_1.mp3",
	"headshot": "res://assets/audio/hedshot.mp3",
	"kill": "res://assets/audio/kill.mp3",
}
static var _cache: Dictionary = {}


static func has_custom_reload() -> bool:
	return ResourceLoader.exists(str(CUSTOM_SOUND_MAP.get("reload", "")))


static func prewarm_all() -> void:
	for sname in ["pistol", "pistol_distant", "deagle", "shotgun", "shotgun_pump", "shotgun_shell", "knife_slash", "knife_draw", "gaze_freeze_chime", "ping_chime", "footstep_stone", "footstep_wood", "footstep_metal", "reload_start", "reload_finish", "hit", "headshot", "kill", "ricochet", "wall_impact", "melee", "freeze", "walljump", "walljump_strafe", "ability_dash", "ability_jump", "ability_cloak", "ability_pulse", "ability_blink", "spring_bounce"]:
		get_sound(sname)


static func get_sound(sound_name: String) -> AudioStream:
	if _cache.has(sound_name):
		return _cache[sound_name]

	# 1. Explicit mapped custom user audio files in res://assets/audio/
	if CUSTOM_SOUND_MAP.has(sound_name):
		var mapped_path := str(CUSTOM_SOUND_MAP[sound_name])
		if ResourceLoader.exists(mapped_path):
			var loaded := load(mapped_path)
			if loaded is AudioStream:
				if loaded is AudioStreamMP3:
					(loaded as AudioStreamMP3).loop = false
				_cache[sound_name] = loaded
				return loaded

	# 2. Auto-load matching filename from res://assets/audio/ if dropped in
	for ext in ["ogg", "wav", "mp3"]:
		var custom_path := "res://assets/audio/%s.%s" % [sound_name, ext]
		if ResourceLoader.exists(custom_path):
			var loaded := load(custom_path)
			if loaded is AudioStream:
				if loaded is AudioStreamMP3:
					(loaded as AudioStreamMP3).loop = false
				_cache[sound_name] = loaded
				return loaded

	var stream: AudioStream
	match sound_name:
		"pistol":
			stream = _gen_pistol_realistic()
		"pistol_distant":
			stream = _gen_pistol_distant()
		"headshot":
			stream = _gen_headshot()
		"hit":
			stream = _gen_hit_marker()
		"ricochet":
			stream = _gen_ricochet()
		"wall_impact":
			stream = _gen_wall_impact()
		"reload", "reload_start":
			stream = _gen_reload_start()
		"reload_finish":
			stream = _gen_reload_finish()
		"melee":
			stream = _gen_melee()
		"freeze":
			stream = _gen_freeze_pulse()
		"walljump":
			stream = _gen_walljump(false)
		"walljump_strafe":
			stream = _gen_walljump(true)
		"ability_dash":
			stream = _gen_ability_dash()
		"ability_jump":
			stream = _gen_ability_jump()
		"ability_cloak":
			stream = _gen_ability_cloak()
		"ability_pulse":
			stream = _gen_ability_pulse()
		"ability_blink":
			stream = _gen_ability_blink()
		"spring_bounce":
			stream = _gen_spring_bounce()
		"deagle":
			stream = _gen_deagle()
		"shotgun":
			stream = _gen_shotgun()
		"shotgun_pump":
			stream = _gen_shotgun_pump()
		"shotgun_shell":
			stream = _gen_shotgun_shell()
		"gaze_freeze_chime":
			stream = _gen_gaze_freeze_chime()
		"knife_slash":
			stream = _gen_knife_slash()
		"knife_draw":
			stream = _gen_knife_draw()
		"death_thud":
			stream = _gen_death_thud()
		"ping_chime":
			stream = _gen_ping_chime()
		"footstep_stone":
			stream = _gen_footstep(0)
		"footstep_wood":
			stream = _gen_footstep(1)
		"footstep_metal":
			stream = _gen_footstep(2)
		_:
			stream = _gen_hit_marker()

	_cache[sound_name] = stream
	return stream


static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false

	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		# Soft-clip saturation for punchy firearm loudness without harsh digital distortion
		var s := tanh(samples[i] * 1.15)
		var pcm := int(clampf(s, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, pcm)
	wav.data = bytes
	return wav


static func _gen_pistol_realistic() -> AudioStreamWAV:
	# Authentic CS2 USP-S suppressed shot: tight pressurized "pft-thwack!" + crisp mechanical bolt click
	var dur := 0.24
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4477

	var lp1: float = 0.0
	var lp2: float = 0.0
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	var air_lp: float = 0.0

	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)

		# High-pass noise for suppressed gas puff
		hp_out = 0.74 * (hp_out + white - hp_prev)
		hp_prev = white
		# Band-limit the gas puff so it sounds like pressurized air escaping a suppressor baffle
		air_lp += 0.28 * (hp_out - air_lp)
		var puff_env := exp(-t * 58.0) * (1.0 - exp(-t * 2800.0))
		var puff := air_lp * puff_env * 1.85

		# Tight damped suppressor body "thwack" (low-pass sweeping 1400Hz -> 190Hz in 22ms)
		var cutoff := 190.0 + 1250.0 * exp(-t * 115.0)
		var alpha := clampf((TAU * cutoff) / (TAU * cutoff + float(SAMPLE_RATE)), 0.01, 0.85)
		lp1 += alpha * (white - lp1)
		lp2 += alpha * (lp1 - lp2)
		var thwack := lp2 * exp(-t * 68.0) * 2.5

		# Iconic crisp USP-S bolt/slide mechanical "tck" at 11ms
		var bolt := 0.0
		var bt := t - 0.011
		if bt > 0.0 and bt < 0.025:
			bolt = hp_out * exp(-bt * 240.0) * 0.55

		samples[i] = puff + thwack + bolt

	# Subtle dry close reflection (keeps it tight & punchy)
	var d1 := int(0.032 * SAMPLE_RATE)
	for i in range(d1, count):
		samples[i] += samples[i - d1] * 0.12

	return _make_wav(samples)


static func _gen_pistol_distant() -> AudioStreamWAV:
	# Distant muffled pop with outdoor slapback for other players' gunshots
	var dur := 0.42
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9092
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var cutoff := 280.0 + 2400.0 * exp(-t * 65.0)
		var alpha := clampf((TAU * cutoff) / (TAU * cutoff + float(SAMPLE_RATE)), 0.01, 0.85)
		lp1 += alpha * (white - lp1)
		lp2 += alpha * (lp1 - lp2)
		samples[i] = lp2 * exp(-t * 22.0) * 2.2
	var d1 := int(0.058 * SAMPLE_RATE)
	var d2 := int(0.118 * SAMPLE_RATE)
	for i in range(d1, count):
		samples[i] += samples[i - d1] * 0.22
	for i in range(d2, count):
		samples[i] += samples[i - d2] * 0.12
	return _make_wav(samples)


static func _gen_headshot() -> AudioStreamWAV:
	# Iconic Fortnite-style critical headshot: crisp crunch/shatter + bright sparkling bell DING + punch!
	var dur := 0.34
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		hp_out = 0.84 * (hp_out + white - hp_prev)
		hp_prev = white

		# 1) Crisp shield/helmet crunch crackle (0..65ms)
		var crunch_env := exp(-t * 48.0) * (1.0 - exp(-t * 3200.0))
		var crunch := hp_out * crunch_env * 0.95

		# 2) Low tactile punch
		var punch := sin(TAU * (150.0 * exp(-t * 25.0) + 55.0) * t) * exp(-t * 38.0) * 0.55

		# 3) Sparkling Fortnite-like bright critical chime (A6 / E7 / A7 harmonics)
		var ding_env := exp(-maxf(0.0, t - 0.008) * 11.5) * smoothstep(0.0, 0.012, t)
		var ding := (
			sin(TAU * 1760.0 * t) * 0.48
			+ sin(TAU * 2637.0 * t) * 0.32
			+ sin(TAU * 3520.0 * t) * 0.18
			+ sin(TAU * 5274.0 * t) * 0.08
		) * ding_env

		samples[i] = (crunch + punch + ding) * 0.92
	return _make_wav(samples)


static func _gen_hit_marker() -> AudioStreamWAV:
	# Iconic Fortnite-style body hitmarker: snappy woody-tactile "thwip-tick!"
	var dur := 0.095
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		hp_out = 0.80 * (hp_out + white - hp_prev)
		hp_prev = white

		# Tactile crisp tick transient (0..18ms)
		var tick := hp_out * exp(-t * 165.0) * 0.75
		# Snappy downward pitch pop (480Hz -> 185Hz) gives that satisfying Fortnite hit feel
		var pop_freq := 185.0 + 340.0 * exp(-t * 95.0)
		var pop := sin(TAU * pop_freq * t) * exp(-t * 48.0) * 0.65
		# Subtle high confirmation ping
		var ping := sin(TAU * 2150.0 * t) * exp(-t * 72.0) * 0.25

		samples[i] = (tick + pop + ping) * 0.92
	return _make_wav(samples)


static func _gen_ricochet() -> AudioStreamWAV:
	var dur := 0.28
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 12.0)
		var freq := 3100.0 * exp(-t * 5.5) + 420.0
		var ping := sin(TAU * freq * t) * 0.55 + sin(TAU * (freq * 1.47) * t) * 0.25
		samples[i] = ping * env * 0.72
	return _make_wav(samples)


static func _gen_wall_impact() -> AudioStreamWAV:
	var dur := 0.11
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.25)
		var env := exp(-t * 42.0)
		var chip := sin(TAU * 620.0 * exp(-t * 25.0) * t) * exp(-t * 60.0) * 0.45
		samples[i] = (lp * env * 0.75 + chip) * 0.7
	return _make_wav(samples)


static func _gen_reload_start() -> AudioStreamWAV:
	# Realistic mechanical mag-release latch click + dry mag slide-out friction (pure filtered noise, no beeps!)
	var dur := 0.28
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 516
	var lp: float = 0.0
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var n := rng.randf_range(-1.0, 1.0)
		hp_out = 0.72 * (hp_out + n - hp_prev)
		hp_prev = n
		lp = lerpf(lp, n, 0.20)

		# Crisp latch click at 15ms
		var latch_t := t - 0.015
		var latch := 0.0
		if latch_t > 0.0:
			latch = (hp_out * 0.75 + lp * 0.45) * exp(-latch_t * 220.0)

		# Dry plastic/steel mag slide scrape (55ms..220ms)
		var scrape_env := smoothstep(0.055, 0.095, t) * (1.0 - smoothstep(0.17, 0.25, t))
		var scrape := (hp_out * 0.25 + lp * 0.22) * scrape_env * 0.48

		samples[i] = (latch + scrape) * 0.85
	return _make_wav(samples)


static func _gen_reload_finish() -> AudioStreamWAV:
	# Realistic mag-in thud + crisp metallic slide rack ("chk-CLACK!")
	var dur := 0.38
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 517
	var lp: float = 0.0
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var n := rng.randf_range(-1.0, 1.0)
		hp_out = 0.78 * (hp_out + n - hp_prev)
		hp_prev = n
		lp = lerpf(lp, n, 0.16)

		# 1) Solid mag insertion thud at 15ms
		var thud_t := t - 0.015
		var thud := 0.0
		if thud_t > 0.0:
			thud = (lp * 0.85 + sin(TAU * 135.0 * thud_t) * 0.35 + hp_out * 0.35) * exp(-thud_t * 95.0)

		# 2) Slide pullback mechanical scrape ("chk") at 150ms
		var pull_t := t - 0.15
		var pull := 0.0
		if pull_t > 0.0:
			pull = (hp_out * 0.65 + lp * 0.3) * exp(-pull_t * 85.0) * 0.65

		# 3) Crisp steel slide snap forward ("CLACK!") at 230ms
		var snap_t := t - 0.23
		var snap := 0.0
		if snap_t > 0.0:
			snap = (hp_out * 0.95 + lp * 0.55) * exp(-snap_t * 145.0) * 0.95

		samples[i] = (thud + pull + snap) * 0.88
	return _make_wav(samples)


static func _gen_melee() -> AudioStreamWAV:
	var dur := 0.28
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.18)
		var env := sin(minf(t / dur, 1.0) * PI) * exp(-t * 7.5)
		var sub := sin(TAU * maxf(45.0, 145.0 - t * 320.0) * t)
		samples[i] = (sub * 0.6 + lp * 0.65) * env * 0.95
	return _make_wav(samples)


static func _gen_freeze_pulse() -> AudioStreamWAV:
	var dur := 0.16
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 20.0)
		samples[i] = (sin(TAU * 115.0 * t) * 0.55 + sin(TAU * 172.0 * t) * 0.35 + sin(TAU * 68.0 * t) * 0.3) * env * 0.75
	return _make_wav(samples)


static func _gen_walljump(is_strafe_boost: bool) -> AudioStreamWAV:
	# Tactile boot-plant kick off concrete + crisp air-boost whoosh when strafe-chaining into bhop
	var dur := 0.21 if is_strafe_boost else 0.16
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 808 if is_strafe_boost else 707
	var lp: float = 0.0
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.14)
		hp_out = 0.82 * (hp_out + n - hp_prev)
		hp_prev = n

		# 1) Boot heel slap against wall
		var kick_env := exp(-t * 42.0)
		var kick := (sin(TAU * maxf(55.0, 150.0 - t * 900.0) * t) * 0.65 + lp * 0.55) * kick_env

		# 2) Kinetic air push-off whoosh
		var air_env := sin(minf(t / dur, 1.0) * PI) * exp(-t * 11.0)
		var air := (hp_out * 0.32 + lp * 0.28) * air_env

		# 3) Subtle rising velocity cue on strafe-bhop walljump
		var chirp := 0.0
		if is_strafe_boost:
			var f := 340.0 + t * 2200.0
			chirp = sin(TAU * f * t) * exp(-t * 22.0) * 0.24

		samples[i] = (kick + air + chirp) * 0.82
	return _make_wav(samples)


static func _gen_ability_dash() -> AudioStreamWAV:
	var dur := 0.26
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 901
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.16)
		var env := sin(minf(t / dur, 1.0) * PI) * exp(-t * 6.5)
		var sweep := sin(TAU * (220.0 + t * 1400.0) * t) * 0.45
		samples[i] = (lp * 0.85 + sweep) * env * 0.88
	return _make_wav(samples)


static func _gen_ability_jump() -> AudioStreamWAV:
	var dur := 0.30
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 9.5)
		var f := 180.0 + t * 2400.0
		samples[i] = (sin(TAU * f * t) * 0.55 + sin(TAU * (f * 0.5) * t) * 0.4) * env * 0.82
	return _make_wav(samples)


static func _gen_ability_cloak() -> AudioStreamWAV:
	var dur := 0.38
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(minf(t / dur, 1.0) * PI) * exp(-t * 4.5)
		var f := maxf(120.0, 620.0 - t * 950.0)
		samples[i] = (sin(TAU * f * t) * 0.5 + sin(TAU * (f * 1.5) * t) * 0.35) * env * 0.78
	return _make_wav(samples)


static func _gen_ability_pulse() -> AudioStreamWAV:
	var dur := 0.36
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 904
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.12)
		var env := exp(-t * 8.5)
		var sub := sin(TAU * maxf(48.0, 260.0 - t * 560.0) * t) * 0.75
		var ring := sin(TAU * 880.0 * t) * exp(-t * 22.0) * 0.35
		samples[i] = (sub + ring + lp * 0.55) * env * 0.90
	return _make_wav(samples)


static func _gen_ability_blink() -> AudioStreamWAV:
	var dur := 0.24
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 14.0)
		var warp := sin(TAU * (980.0 - t * 2800.0) * t) * 0.55 + sin(TAU * 165.0 * t) * 0.45
		samples[i] = warp * env * 0.86
	return _make_wav(samples)


static func _gen_spring_bounce() -> AudioStreamWAV:
	# Tactile kinetic pneumatic spring pad launch ("boing-whoosh!")
	var dur := 0.34
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 919
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
		var env := exp(-t * 8.2)
		var f := 145.0 + t * 1850.0 + sin(TAU * 28.0 * t) * 42.0
		var coil := sin(TAU * f * t) * 0.58 + sin(TAU * (f * 0.5) * t) * 0.32
		var piston := sin(TAU * maxf(55.0, 210.0 - t * 650.0) * t) * exp(-t * 28.0) * 0.55
		var air := lp * sin(minf(t / dur, 1.0) * PI) * 0.35
		samples[i] = (coil * env + piston + air) * 0.88
	return _make_wav(samples)


static func _gen_deagle() -> AudioStreamWAV:
	# Heavy .50 AE Desert Eagle cannon crack + sharp supersonic transient + resonant metallic slide snap
	var dur := 0.42
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5050
	var lp: float = 0.0
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		hp_out = 0.78 * (hp_out + w - hp_prev)
		hp_prev = w
		lp += clampf(0.48 * exp(-t * 16.0) + 0.045, 0.03, 0.65) * (w - lp)
		var punch := sin(TAU * maxf(46.0, 215.0 - t * 680.0) * t) * exp(-t * 20.0) * 1.65
		var crack := hp_out * exp(-t * 52.0) * 1.35
		var tail := lp * exp(-t * 9.5) * 1.15
		var slide := 0.0
		var st := t - 0.022
		if st > 0.0 and st < 0.032:
			slide = hp_out * exp(-st * 190.0) * 0.50
		samples[i] = (punch + crack + tail + slide) * 0.94
	var d1 := int(0.048 * SAMPLE_RATE)
	for i in range(d1, count):
		samples[i] += samples[i - d1] * 0.18
	return _make_wav(samples)


static func _gen_shotgun() -> AudioStreamWAV:
	# Deep booming 12-gauge Pump Shotgun blast + wide arena chest thump
	var dur := 0.48
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8701
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		lp += 0.13 * (w - lp)
		var boom := sin(TAU * maxf(38.0, 148.0 - t * 440.0) * t) * exp(-t * 12.5) * 1.75
		var blast := w * exp(-t * 24.0) * 1.25
		var rumble := lp * exp(-t * 7.0) * 1.4
		samples[i] = (boom + blast + rumble) * 0.95
	var d1 := int(0.055 * SAMPLE_RATE)
	for i in range(d1, count):
		samples[i] += samples[i - d1] * 0.22
	return _make_wav(samples)


static func _gen_shotgun_pump() -> AudioStreamWAV:
	# Iconic two-stage pump-action rack ("chk-CHK!"): rearward bolt pull + crisp forward chamber lock
	var dur := 0.30
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8742
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		hp_out = 0.78 * (hp_out + w - hp_prev)
		hp_prev = w
		lp += 0.26 * (hp_out - lp)
		var s := 0.0
		# Stage 1: pull back (0.00..0.11s)
		if t < 0.11:
			var e1 := exp(-t * 36.0) * (1.0 - exp(-t * 1600.0))
			var clack1 := sin(TAU * 680.0 * t) * exp(-t * 65.0) * 0.32
			s += (lp * 1.1 + clack1) * e1
		# Stage 2: rack forward & lock (0.13..0.28s)
		var t2 := t - 0.135
		if t2 > 0.0:
			var e2 := exp(-t2 * 32.0) * (1.0 - exp(-t2 * 2200.0))
			var lock := sin(TAU * 920.0 * t2) * exp(-t2 * 75.0) * 0.42 + sin(TAU * 280.0 * t2) * exp(-t2 * 50.0) * 0.38
			s += (hp_out * 0.85 + lp * 0.75 + lock) * e2
		samples[i] = s * 0.88
	return _make_wav(samples)


static func _gen_shotgun_shell() -> AudioStreamWAV:
	# Tactile brass/plastic shotgun shell click into loading gate
	var dur := 0.14
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8799
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		hp_out = 0.80 * (hp_out + w - hp_prev)
		hp_prev = w
		var slide := hp_out * exp(-t * 44.0) * 0.48
		var click_t := maxf(0.0, t - 0.042)
		var latch := 0.0
		if t >= 0.042:
			latch = (sin(TAU * 1120.0 * click_t) * 0.36 + sin(TAU * 340.0 * click_t) * 0.42 + hp_out * 0.45) * exp(-click_t * 85.0)
		samples[i] = (slide + latch) * 0.82
	return _make_wav(samples)


static func _gen_gaze_freeze_chime() -> AudioStreamWAV:
	# Clean, subtle non-jumpscare crystalline feedback pulse when locking eyes on the Entity
	var dur := 0.24
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 15.0) * (1.0 - exp(-t * 450.0))
		var tone := sin(TAU * 784.0 * t) * 0.45 + sin(TAU * 1174.66 * t) * 0.28 + sin(TAU * 1568.0 * t) * 0.12
		samples[i] = tone * env * 0.62
	return _make_wav(samples)


static func _gen_knife_slash() -> AudioStreamWAV:
	var dur := 0.20
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3133
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		hp_out = 0.74 * (hp_out + w - hp_prev)
		hp_prev = w
		lp += 0.24 * (hp_out - lp)
		var env := sin(minf(t / dur, 1.0) * PI) * exp(-t * 10.5)
		var blade := sin(TAU * (1380.0 + t * 2600.0) * t) * exp(-t * 28.0) * 0.28
		samples[i] = (lp * 1.15 + hp_out * 0.45 + blade) * env * 0.92
	return _make_wav(samples)


static func _gen_knife_draw() -> AudioStreamWAV:
	# Crisp metallic M9 Bayonet unsheathe ("shhh-tink!")
	var dur := 0.22
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3199
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		hp_out = 0.82 * (hp_out + w - hp_prev)
		hp_prev = w
		var scrape := hp_out * sin(minf(t / 0.14, 1.0) * PI) * 0.42 if t < 0.14 else 0.0
		var ring_t := maxf(0.0, t - 0.045)
		var shing := 0.0
		if t >= 0.045:
			shing = (sin(TAU * (2150.0 + ring_t * 2400.0) * ring_t) * 0.42 + sin(TAU * 4280.0 * ring_t) * 0.22) * exp(-ring_t * 24.0)
		samples[i] = (scrape + shing) * 0.78
	return _make_wav(samples)


static func _gen_ping_chime() -> AudioStreamWAV:
	var dur := 0.22
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 18.0)
		var p1 := sin(TAU * 1320.0 * t) * 0.55
		var p2 := sin(TAU * 1980.0 * t) * exp(-maxf(0.0, t - 0.045) * 20.0) * (0.45 if t >= 0.045 else 0.0)
		samples[i] = (p1 + p2) * env * 0.75
	return _make_wav(samples)


static func _gen_footstep(surface_kind: int) -> AudioStreamWAV:
	# Subtle, directional 3D footstep (0 = stone/concrete, 1 = wood, 2 = metal)
	var dur := 0.11
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6100 + surface_kind * 37
	var lp: float = 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		var alpha := 0.18 if surface_kind == 0 else (0.12 if surface_kind == 1 else 0.34)
		lp += alpha * (w - lp)
		var env := exp(-t * 36.0) * (1.0 - exp(-t * 950.0))
		var body_f := 115.0 if surface_kind == 0 else (165.0 if surface_kind == 1 else 420.0)
		var thud := sin(TAU * body_f * t) * exp(-t * 48.0) * (0.45 if surface_kind != 2 else 0.35)
		var clank := sin(TAU * 980.0 * t) * exp(-t * 55.0) * (0.28 if surface_kind == 2 else 0.0)
		samples[i] = (lp * 1.15 + thud + clank) * env * 0.72
	return _make_wav(samples)


static func _gen_death_thud() -> AudioStreamWAV:
	# Clean, non-jumpscare low-pass cinematic elimination thud + subtle downward chime
	var dur := 0.42
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 6.5) * (1.0 - exp(-t * 90.0))
		var freq := 135.0 * exp(-t * 5.2) + 42.0
		var sub := sin(TAU * freq * t) * 0.65
		var chime := sin(TAU * (320.0 - 110.0 * t) * t) * exp(-t * 11.0) * 0.22
		samples[i] = (sub + chime) * env
	return _make_wav(samples)
