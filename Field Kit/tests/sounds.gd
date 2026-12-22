extends "../../Game Modes/tests/ladder.gd"
## Disposable SP Pack Lab, MP_RESULTS, optional -- wav. Native playback is
## muted by the base probe. Capture decoded samples before the mute point.
const Voices = preload("../Armory/sounds.gd")
const Stock = preload("../Armory/catalog.gd")
var waveforms := {}
var energies := {}

func run_matches():
	uid = Network.steam_id
	if not check(Network.is_host and Network.is_offline_lobby and Network.lobby_members == [uid],"solo offline sound test"):return
	if not await choose_mode("GUN GAME"):return
	if not await _street({"order":["pm","pb"],"length":2}):return
	var keys := Stock.WEAPONS.keys()
	if not keys.has("claw"):keys.append("claw")
	for key in keys + ["aks","mp"]:
		var donor: String = Stock.WEAPONS[key].base if key in Stock.WEAPONS else ("pm" if key=="claw" else key)
		var gun: Weapon = Globals.object_list[donor].instantiate()
		var original := gun.muzzle_flash_effect
		var original_scene = Globals.effect_list[original]
		if key in keys:
			await _voice(gun,key,false)
		if not failed and key in ["kestrel","swift","lynx","aks","mp"]:
			await _voice(gun,key,true)
		check(original_scene == Globals.effect_list[original],"stock effect preserved "+donor)
		gun.free()
		if failed:break
	check(waveforms.size()==21,"16 weapons plus five suppressor sounds")
	if not failed:
		var loudest_other := 0.0
		for id in energies:
			if id!="fk_shot_regent":loudest_other=maxf(loudest_other,energies[id])
		check(energies.fk_shot_regent>loudest_other*2.0,"Regent loudest by at least 3 dB in total shot energy")
	mode.return_to_lobby()
	await frames(65)

func _voice(gun: Weapon, key: String, quiet: bool):
	var id := "fk_shot_" + key + ("_can" if quiet else "")
	Voices.apply(gun,key,quiet)
	if not check(gun.muzzle_flash_effect==id and Globals.effect_list.has(id),"registered "+id):return
	var packed = Globals.effect_list[id]
	Voices.apply(gun,key,quiet)
	if not check(packed==Globals.effect_list[id],"effect cache "+id):return
	var fx: Effect = Globals.spawn_local_effect(id,human.hips.global_position+Vector3.UP)
	if not check(is_instance_valid(fx) and fx.has_node("Report"),"native effect "+id):return
	var player := fx.get_node("Report") as DynamicAudioPlayer
	var audio_count := fx.find_children("*","AudioStreamPlayer3D",true,false).size()
	if not check(audio_count==1 and player.stream is AudioStreamRandomizer and player.stream.streams_count==1,"single spatial report "+id):return
	var clip := player.stream.get_stream(0) as AudioStreamWAV
	if not check(is_instance_valid(clip) and clip.mix_rate==24000 and clip.get_length()>=0.15 and fx.time_limit>clip.get_length(),"complete waveform "+id):return
	var pcm := clip.data
	var fingerprint := hash(pcm)
	if not check(not waveforms.has(fingerprint),"distinct waveform "+id):return
	waveforms[fingerprint] = id
	var peak := 0
	var power := 0.0
	for i in range(0,pcm.size(),2):
		var sample := pcm.decode_s16(i)
		peak = maxi(peak,absi(sample))
		power += float(sample)*sample
	var rms := sqrt(power*2.0/pcm.size())
	energies[id] = power*pow(10.0,player.volume_db/10.0)
	if not check(peak*db_to_linear(player.max_db+player.stream.random_volume_offset_db)<32767,"individual voice has headroom "+id):return
	if not check(peak>7500 and peak<32000 and rms>500.0 and pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0,"signal and fade %s peak %d RMS %d"%[id,peak,roundi(rms)]):return
	if quiet or key=="claw":
		if not check(fx.find_children("*","GPUParticles3D",true,false).is_empty() and player.volume_db<=-6.0,"reduced flash and gain "+id):return
	if args.has("wav"):check(clip.save_to_wav(root.path_join(id+".wav"))==OK,"export "+id)
	await frames(1)
	check(player.playing and player.bus=="Diegetic","playing on spatial bus "+id)
