extends RefCounted
## Original mono clips, edited for the stock 3D effect bus. Each model keeps
## its own effect and all copies of that model share one decoded sample.
const LEVELS := {
	"rook":-2.0,"hush":-3.0,"regent":0.0,"lynx":-3.5,"swift":-5.0,
	"vector":-4.0,"kestrel":-2.0,"jackal":-2.0,"warden":-3.0,
	"atlas":-2.5,"argus":-1.5,"falcon":-1.0,"pike":-0.5,
	"bison":-2.8,"sable":-1.5,"claw":-8.0,"aks":-1.0,"mp":-2.0
}
const QUIET := ["aks","mp","kestrel","lynx","swift"]

static func apply(gun: Weapon, key: String, suppressed: bool = false) -> void:
	if not LEVELS.has(key) or (suppressed and key not in QUIET):return
	var voice := key + ("_can" if suppressed else "")
	var id := "fk_shot_" + voice
	if not Globals.effect_list.has(id):
		var path: String = new().get_script().resource_path.get_base_dir().path_join("reports").path_join(voice+".wav")
		var clip := AudioStreamWAV.load_from_file(path)
		if not clip:
			push_warning("[Field Kit] Missing report " + voice)
			return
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
		var stream := AudioStreamRandomizer.new()
		stream.random_pitch = 1.035
		stream.random_volume_offset_db = 0.8
		stream.add_stream(0, clip)
		var player := DynamicAudioPlayer.new()
		player.name = "Report"
		player.stream = stream
		# Give the Regent the top of the mix. Reserve digital headroom
		# for per-shot variation instead of driving a clipped signal.
		player.volume_db = float(LEVELS[key]) - (12.0 if suppressed else 0.0)
		player.max_db = player.volume_db
		player.unit_size = 3.0 if suppressed or key == "claw" else (12.0 if key=="regent" else 10.0)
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
