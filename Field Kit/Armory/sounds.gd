extends RefCounted
## Original mono reports for the native 3D effect pool. One voice is baked
## when a model first appears. It is shared by all instances of that model.
const RATE := 24000
# Body Hz, pressure decay (s), brightness, mechanical return (s),
# steel resonance Hz, reflection delay (s), tail (s), output dB.
const PROFILES := {
	"rook":    [131.0, .023, .88, .039, 2570.0, .033, .24, -2.5],
	"hush":    [113.0, .028, .44, .052, 1780.0, .052, .21, -4.0],
	"regent":  [ 69.0, .076, .98, .079, 1395.0, .083, .67,  0.0],
	"lynx":    [149.0, .019, .79, .028, 2330.0, .025, .18, -3.0],
	"swift":   [104.0, .022, .30, .048, 1650.0, .043, .20, -5.0],
	"vector":  [177.0, .016, .95, .023, 3150.0, .021, .16, -4.0],
	"kestrel": [122.0, .032, .96, .050, 2160.0, .041, .31, -1.5],
	"jackal":  [ 92.0, .040, .67, .067, 1440.0, .057, .40, -1.0],
	"warden":  [ 86.0, .036, .89, .052, 2240.0, .039, .32, -1.5],
	"atlas":   [ 67.0, .049, .56, .078, 1280.0, .073, .44, -0.5],
	"argus":   [ 98.0, .043, .74, .099, 1590.0, .078, .49, -0.5],
	"falcon":  [115.0, .037, .99, .071, 2470.0, .091, .43, -1.0],
	"pike":    [ 72.0, .060, .99, .000, 1090.0, .119, .73,  0.0],
	"bison":   [ 64.0, .067, .46, .000, 1250.0, .065, .56,  0.0],
	"sable":   [ 84.0, .052, .73, .000, 1890.0, .047, .45,  0.0],
	"claw":    [219.0, .036, .22, .123, 3680.0, .040, .40, -7.0],
	# Suppressor fittings on stock guns do not edit their shared scenes.
	"aks":     [109.0, .031, .68, .066, 2100.0, .037, .29, -1.0],
	"mp":      [127.0, .023, .60, .043, 1700.0, .032, .22, -2.5]
}

static func apply(gun: Weapon, key: String, suppressed: bool = false) -> void:
	if not PROFILES.has(key):return
	var id := "fk_shot_" + key + ("_can" if suppressed else "")
	if not Globals.effect_list.has(id):
		var source := gun.muzzle_flash_effect
		var fx: Effect
		if key == "claw" or suppressed or not Globals.effect_list.has(source):
			fx = Effect.new()
		else:
			# Keep native smoke and flash geometry. The copy has its own
			# audio child so a stock weapon never picks up this report.
			fx = Globals.effect_list[source].instantiate() as Effect
			for child in fx.get_children():
				if child is AudioStreamPlayer3D or child is AudioStreamPlayer:
					child.free()
		var profile: Array = PROFILES[key]
		var stream := AudioStreamRandomizer.new()
		stream.random_pitch = 1.035
		stream.random_volume_offset_db = 0.8
		var clip := render(key, suppressed)
		stream.add_stream(0, clip)
		var player := DynamicAudioPlayer.new()
		player.name = "Report"
		player.stream = stream
		# Give the Regent the top of the mix. Reserve digital headroom
		# for per-shot variation instead of driving a clipped signal.
		player.volume_db = float(profile[7]) - (0.0 if key == "regent" else 4.5) - (10.0 if suppressed else 0.0)
		player.max_db = player.volume_db
		player.unit_size = 3.0 if suppressed or key == "claw" else (12.0 if key=="regent" else 7.0)
		player.max_distance = 64.0 if suppressed or key == "claw" else 220.0
		player.occlusion_db = -7.0
		fx.add_child(player)
		player.owner = fx
		fx.time_limit = maxf(fx.time_limit, clip.get_length() * 1.05 + 0.06)
		var packed := PackedScene.new()
		var status := packed.pack(fx)
		fx.free()
		if status != OK:
			push_error("[Field Kit] Could not build shot effect " + id)
			return
		Globals.effect_list[id] = packed
	gun.muzzle_flash_effect = id

# Spring impacts and action noise have their own envelope, so a suppressed
# shot retains crisp mechanical sounds. No global gameplay RNG is consumed.
static func _strike(samples: PackedFloat32Array, rng: RandomNumberGenerator, delay: float, hz: float, gain: float) -> void:
	var start := roundi(delay * RATE)
	for n in mini(roundi(RATE * .043), samples.size() - start):
		var t := float(n) / RATE
		var phase := TAU * hz * t
		var ring := sin(phase) + .42 * sin(phase * 1.627) + .28 * sin(phase * .474)
		samples[start+n] += gain * (ring * exp(-132.0*t) + rng.randf_range(-2.0, 2.0) * exp(-465.0*t))

static func _string(samples: PackedFloat32Array, rng: RandomNumberGenerator, hz: float) -> void:
	# A damped plucked string, a short rail scrape, then the ratchet.
	var delay := roundi(RATE / hz)
	var loop := PackedFloat32Array()
	loop.resize(delay)
	for n in delay:loop[n] = rng.randf_range(-1.0, 1.0)
	var last := 0.0
	for n in samples.size():
		var index := n % delay
		var value := loop[index]
		loop[index] = .469 * (value + last)
		last = value
		var t := float(n) / RATE
		var scrape := rng.randf_range(-.22,.22) * exp(-56.0*t)
		var limb := sin(TAU * hz * .481 * t) * .31 * exp(-31.0*t)
		samples[n] = .73 * value + scrape + limb
	_strike(samples, rng, .003, 3200.0, .27)
	_strike(samples, rng, .093, 1240.0, .12)

static func render(key: String, suppressed: bool = false) -> AudioStreamWAV:
	var p: Array = PROFILES[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash() + 7171
	var body: float = p[0]
	var decay: float = p[1]
	var bite: float = p[2]
	var latch: float = p[3]
	var steel: float = p[4]
	var echo: float = p[5]
	var length: float = p[6]
	var samples := PackedFloat32Array()
	samples.resize(ceili(RATE * length))
	if key == "claw":
		_string(samples, rng, body)
	else:
		var shot := key in ["bison","sable"]
		var heavy := key == "regent"
		var woody := 0.0
		var air := 0.0
		var low := 0.0
		var roll := 0.0
		var phase := 0.0
		var filter := .12 if suppressed else .24 + .47*bite
		var snap := .12 if suppressed else bite
		var span := .64 if suppressed else 1.0
		for n in samples.size():
			var t := float(n) / RATE
			# Fast pressure transient, descending chest tone, filtered
			# turbulence and a long dark tail. The high end dies first.
			var noise := rng.randf_range(-1.0, 1.0)
			air += filter * (noise - air)
			woody += .135 * (air - woody)
			low += .034 * (woody - low)
			roll += .009 * (low - roll)
			phase += TAU * body * (1.0 + 2.8*exp(-t*175.0)) / RATE
			var thump := .54*sin(phase) + .22*sin(phase*1.73) + (low-roll)*3.5
			if heavy:
				thump = 1.26*thump + .37*sin(phase*2.04) + .17*sin(phase*3.13)
			var blast := (air-woody)*2.6 + (woody-low)*2.3
			var crack := (noise-air) * snap * 2.0 * exp(-t * (70.0 if shot else 171.0))
			var front := (thump + blast * (1.12 if shot else .84)) * exp(-t / (span*decay))
			var tail := (woody*.67 + (low-roll)*1.21) * exp(-5.6*t / (length*span))
			samples[n] = front + crack + tail
		# Two non-periodic reflections. A backward pass keeps the two taps
		# independent and avoids resonant feedback during automatic fire.
		var early := roundi(echo * RATE)
		var late := roundi(echo * 1.79 * RATE)
		var scale := .037 if suppressed else (.37 if heavy else .19)
		for i in range(samples.size()-1, early-1, -1):
			var reflection := samples[i-early]
			if i >= late:reflection += .55 * samples[i-late]
			samples[i] += reflection * scale
		_strike(samples, rng, .004, steel, .21 if suppressed else .10)
		if key in ["warden","atlas"]:
			_strike(samples, rng, latch*.63, steel*1.43, .24)
			_strike(samples, rng, latch+.009, steel*.69, .19)
	if latch > 0.0:
		_strike(samples, rng, latch, steel, .32 if suppressed else .21)
	var data := PackedByteArray()
	data.resize(samples.size()*2)
	for i in samples.size():
		var fade := minf(1.0, minf(i/5.0, (samples.size()-1-i)/230.0))
		data.encode_s16(i*2, roundi(28200.0 * fade * tanh(1.14*samples[i])))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.stereo = false
	clip.resource_name = "Field Kit " + key + (" suppressed" if suppressed else "")
	clip.data = data
	return clip
