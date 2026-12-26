extends Node
## All of the original indices stay in place. The game owns selection, saving,
## spawning and lobby transmission. The only new data are visual references.
var folder: String = get_script().resource_path.get_base_dir()
var rack
var icons=[]
var fabrics = {}
var finishes = {}
var cuts = {}
var base_counts = [[0,0,0],[3,18,7],[9,13,3]]
var tables = []
var picker
var initialized = false

func _ready():
	if not has_node("/root/GameModes"):
		ProjectSettings.set_setting("application/config/version", "1.0.8-stitch2")
	tables = [CosmeticLayerManager.accessory_type_lookup, CosmeticLayerManager.top_type_lookup, CosmeticLayerManager.pants_type_lookup]
	for team in [1,2]:
		for slot in 3:
			if tables[slot][team].is_read_only() or tables[slot][team].size()!=base_counts[team][slot]:
				push_error("Double Stitch needs the launcher and unmodified 1.0.8 tables.")
				get_tree().quit(1)
				return
	rack=load(folder.path_join("collection.gd"))
	fabrics=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("fabric/colors.json")))
	# SMOG's fixed trousers would make the entire pants row decorative.
	# Clone the references, never change a shared resource used by another scene.
	for slot in [1,2]:
		for i in tables[slot][2].size():
			var independent=tables[slot][2][i].duplicate()
			independent.forced_pants_resource=null
			independent.pattern_top_locked=false
			tables[slot][2][i]=independent
	for row in rack.STREET + rack.AFTER + rack.MISCHIEF: garment(1,1,row)
	for row in rack.DENIM + rack.LOUNGE: garment(1,2,row)
	for row in rack.FIELD + rack.RESPONSE + rack.PARADE: garment(2,1,row)
	for row in rack.BOOTS + rack.PARADE_PANTS: garment(2,2,row)
	var disguise=load(folder.path_join("incognito.gd")).new().disguise()
	for t in [1,2]:
		var designer=load(folder.path_join("millinery.gd" if t==1 else "headgear.gd")).new()
		var rows=rack.HATS if t==1 else rack.HELMETS
		for i in rows.size():
			headwear(t,i,rows[i],designer.build(i))
		var comic=load(folder.path_join("novelty.gd" if t==1 else "mascots.gd")).new()
		var gags=rack.GAGS if t==1 else rack.MASCOTS
		for i in gags.size():
			headwear(t,i,gags[i],comic.build(i),true)
		if t==1:
			tables[0][1][-1].set_meta("ds_rotor",comic.rotor())
			tables[0][1][-1].set_meta("ds_hub",comic.hub())
		# Append after all existing indices, including Whirlybird's rotor.
		headwear(t,0,["Incognito","15151b","211e25","Bushy brows, thick glasses and a very convincing fake nose."],disguise,false,true)
		print("[Double Stitch] Team ",t," tops ",tables[1][t].size()," pants ",tables[2][t].size()," accessories ",tables[0][t].size())
	icons=load(folder.path_join("candy_icon.gd")).new().install()
	Globals.object_list["ds_lollipop"]=load(folder.path_join("lollipop.tscn"))
	Signalbuffer.human_spawned.connect(give_candy)
	get_tree().node_added.connect(equip)
	while not is_instance_valid(Globals.main) or not Globals.main.is_node_ready():
		await get_tree().process_frame
	var menu=Globals.main.main_menu.MenuTabContainer
	var host=menu.get_tab_control(MainMenu.MENUTAB.HOST)
	for box in [host.modded_checkbutton,host.hidden_checkbutton]:
		box.button_pressed=true
		box.disabled=true
	picker=load(folder.path_join("picker.gd")).new()
	picker.install(menu.get_tab_control(MainMenu.MENUTAB.CUSTOMIZE),base_counts)
	initialized=true
	print("[Double Stitch] Ready")

func equip(node):
	if node is CosmeticLayer and node.cosmetic_reference and node.cosmetic_reference.has_meta("ds_mesh"):
		var mesh=node.mesh_instance
		mesh.mesh=node.cosmetic_reference.get_meta("ds_mesh")
		for s in mesh.mesh.get_surface_count():
			if mesh.get_surface_override_material(s)!=null:
				mesh.set_surface_override_material(s,null)
		if node.cosmetic_reference.type==0:
			node.hide_clientside=true
		if node.cosmetic_reference.has_meta("ds_rotor"):
			node.ready.connect(spin.bind(node),CONNECT_ONE_SHOT)

func spin(layer):
	var ref=layer.cosmetic_reference
	var anchor=BoneAttachment3D.new()
	anchor.name="Propeller"
	layer.skeleton.add_child(anchor)
	anchor.bone_name="head"
	# CosmeticLayer reparents bone attachments to the live skeleton on the
	# next frame and removes them with the garment, including gas mask swaps.
	var pivot=Node3D.new()
	anchor.add_child(pivot)
	var skin=layer.mesh_instance.skin
	for i in skin.get_bind_count():
		if skin.get_bind_name(i)==&"head":
			pivot.transform=skin.get_bind_pose(i)*Transform3D(Basis.IDENTITY,ref.get_meta("ds_hub"))
			break
	var rotor=load(folder.path_join("spinner.gd")).new()
	rotor.mesh=ref.get_meta("ds_rotor")
	rotor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if layer.human and layer.human.id==Network.steam_id: rotor.layers=8
	pivot.add_child(rotor)
	layer.set_meta("ds_blades",rotor)

func give_candy(human):
	if not Network.is_host or human.team!=1 or human.is_in_cosmetic_selector: return
	# The player assignment and standard kit follow human_spawned. Wait for
	# both here so the gift never replaces a normal item or a starting gun.
	for frame in 12: await get_tree().physics_frame
	if not is_instance_valid(human) or human.is_queued_for_deletion() or not human.alive or not Network.is_host: return
	var player=Globals.get_player_by_id(human.id)
	if not is_instance_valid(player) or player.avatar!=human or human.team!=1 or human.has_meta("ds_gift"): return
	var index=human.visual_layer_manager.accessory_type
	if index<0 or index>=tables[0][1].size() or not tables[0][1][index].has_meta("ds_rotor"): return
	human.set_meta("ds_gift",true)
	# Respawn modes keep loose items around. Retire our previous loose
	# gift, but leave it alone if someone has picked it up.
	if player.has_meta("ds_sweet"):
		var old=player.get_meta("ds_sweet").get_ref()
		if is_instance_valid(old) and not old.is_attached and not old.is_queued_for_deletion():
			Globals.remove_object(old)
	var item=Globals.spawn_and_equip_object("ds_lollipop",human.id,human.get_path(),-1)
	if is_instance_valid(item): player.set_meta("ds_sweet",weakref(item))

func finish(code:String) -> StandardMaterial3D:
	if finishes.has(code): return finishes[code]
	var result=StandardMaterial3D.new()
	result.roughness=0.82
	if fabrics.has(code):
		var image=Image.load_from_file(folder.path_join("fabric/"+code+".png"))
		image.generate_mipmaps()
		result.albedo_texture=ImageTexture.create_from_image(image)
		result.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	else:
		result.albedo_color=Color(code)
	result.resource_name="DS "+code
	finishes[code]=result
	return result

func swatches(ref,channel,codes):
	var options:Array[StandardMaterial3D]=[]
	for code in codes:
		var mat=finish(code)
		if not options.has(mat): options.append(mat)
	ref["pattern_list_%d"%channel]=options

func garment(team:int,slot:int,row):
	var cut:String=row[0]
	var faction="hostage" if cut.get_file().begins_with("h_") else ("bandit" if team==1 else "police")
	var kind="tops" if slot==1 else "pants"
	var source=load("res://human/cosmetic_layers/%s/%s/%s_REF.tres"%[faction,kind,cut])
	var ref=source.duplicate()
	ref.name=row[1]
	ref.description=row[4]
	ref.pattern_top_locked=false
	if team==2 or cut in ["h_formal_shirt","h_formal_jacket","h_formal_jacket_db"]:
		ref.forced_pants_resource=null
	var primary=[row[2],"354052","894635","728275","ded0af"] if team==1 else [row[2],"forest","snow","city","night","dune","rescue","414537"]
	var accent=[row[3],"302d31","a7764b","d8cfb5","405474","623945"]
	if team==2: accent=[row[3],"272c30","474d35","756449","364651","adaca0"]
	style_cut(ref,cut+("#reverse" if row in rack.PARADE else ""),primary,accent,slot)
	if ref.forced_pants_resource!=null:
		var bottom=ref.forced_pants_resource.duplicate()
		var lining=primary.duplicate()
		if cut.begins_with("vip/"):
			lining[0]="481727" if cut.ends_with("_a") else "382e32"
		style_cut(bottom,cut+"_bottom",lining,accent,2)
		ref.forced_pants_resource=bottom
	tables[slot][team].append(ref)

# Use the same pattern scale around the leg as across the front. Reflect
# the seam at the side of the leg, so a thin stripe cannot run across the
# entire side face of a trouser leg. The hip panel joins above the crotch.
func tailor(p:Vector3,pants:bool) -> Vector2:
	var x=absf(p.x)
	var u=x
	var v=p.y
	if pants and p.y<1.21:
		var shin=0.115+0.122*atan2(x-0.115,absf(p.z)+0.009)
		var hip=0.215*atan2(x,absf(p.z)+0.014)
		u=lerpf(maxf(0,shin),hip,smoothstep(0.83,1.12,p.y))
		u=lerpf(x,u,smoothstep(0.112,0.196,x))
		u=lerpf(u,x,smoothstep(1.12,1.21,p.y))
	elif x>0.25 and p.y>1.16:
		# The arms slope down at rest. Unroll the sleeve from the elbow
		# axis so camouflage spots wrap around the outside of each arm.
		var center=1.636-0.51*x
		var depth=absf(p.z+0.065)+0.016
		var arc=0.095*atan2(p.y-center,depth)
		v=lerpf(p.y,center+arc,smoothstep(0.25,0.4,x))
	return Vector2(0.5+signf(p.x)*u/1.8,1.0-v/1.8)

func style_cut(ref,cut,primary,accent,slot):
	if not cuts.has(cut):
		var scene=ref.visual_layer.instantiate()
		var m=scene.mesh_instance
		var shell=ArrayMesh.new()
		var skin=m.skin
		var pose=skin.get_bind_pose(4)
		for s in m.mesh.get_surface_count():
			var label=m.mesh.surface_get_name(s)
			if label=="skin_1": label="skin"
			if label=="canvas": label="custom2"
			if cut.ends_with("#reverse"):
				# On these vests the emblem belongs on the outer layer.
				if label=="custom2": label="custom1"
				elif label=="custom1": label="custom2"
			if label=="boots" and slot==2: label="custom2"
			var a=m.mesh.surface_get_arrays(s)
			if cut.get_file().begins_with("p_top_"):
				var vertices=a[Mesh.ARRAY_VERTEX]
				for i in vertices.size():
					var point=vertices[i]
					if cut.begins_with("p_top_kaskad_big"):
						# Fold the high collar under the rear lip of the helmet.
						point.y-=0.056*smoothstep(1.65,1.74,point.y)*(1.0-smoothstep(0.1,0.19,absf(point.x)))
					elif label=="custom1" and point.z<0.02:
						point.y-=0.025*smoothstep(1.60,1.69,point.y)*(1.0-smoothstep(0.12,0.22,absf(point.x)))*(1.0-smoothstep(-0.06,0.02,point.z))
					elif cut.get_file().begins_with("p_top_vera") and label=="custom1" and point.z>0.04:
						# Tuck shirt corners under the sides of the vest.
						var amt=(1.0-smoothstep(0.155,0.231,absf(point.x)))*smoothstep(1.35,1.46,point.y)*(1.0-smoothstep(1.56,1.64,point.y))
						point.z-=0.025*amt
						point.x*=1.0-0.045*amt
					vertices[i]=point
				a[Mesh.ARRAY_VERTEX]=vertices
			if label=="custom1":
				# Project in bind space once so patterns stay sewn to the
				# original rig, even where imported UV layouts differ.
				var uv=PackedVector2Array()
				for v in a[Mesh.ARRAY_VERTEX]:
					var p=pose*v+Vector3(0,1.703,-0.006)
					uv.append(tailor(p,slot==2))
				a[Mesh.ARRAY_TEX_UV]=uv
			surface(shell,a,label,m.get_active_material(s))
		if slot==1 and (cut.begins_with("h_") or cut.get_file().begins_with("p_")):
			collar(shell,skin)
		cuts[cut]=shell
		scene.free()
	var mesh=cuts[cut]
	ref.set_meta("ds_mesh",mesh)
	ref.set_meta("ds_dye",fabrics.get(primary[0],primary[0]))
	var channels=[]
	for s in mesh.get_surface_count():
		channels.append(mesh.surface_get_name(s))
	for i in range(1,5):
		var options=[primary,accent,["dfb962","912d39","ebe1ce","315060"],["394554","86423b","b19575"]][i-1]
		if i==1 and ref.forced_pants_resource!=null: channels.append("custom1")
		swatches(ref,i,options if channels.has("custom%d"%i) else [])

func headwear(team,index,row,extra,comic=false,face=false):
	var is_hat=team==1 or face
	var base=tables[0][2][1 if is_hat or comic else index%9]
	var ref=base.duplicate()
	ref.name=row[0]
	if comic: ref.set_meta("ds_tall",true)
	ref.description=row[3]
	if is_hat or (not comic and index in [0,6,11,12,15]): ref.remove_with_gasmask=true
	var target=ArrayMesh.new()
	var scene=ref.visual_layer.instantiate()
	var m=scene.mesh_instance
	if not is_hat:
		for s in m.mesh.get_surface_count():
			var key=m.mesh.surface_get_name(s)
			if key in ["vityaz_steel","helmet_steel_6b62","helmet_steel","kolpak_1"]: key="custom1"
			surface(target,m.mesh.surface_get_arrays(s),key,m.get_active_material(s))
	var bind=0
	for i in m.skin.get_bind_count():
		if m.skin.get_bind_name(i)==&"head": bind=i
	for s in extra.get_surface_count():
		var a=extra.surface_get_arrays(s)
		var bones=PackedInt32Array()
		var weights=PackedFloat32Array()
		var count=a[Mesh.ARRAY_VERTEX].size()
		bones.resize(4*count)
		weights.resize(4*count)
		for j in count:
			bones[j*4]=bind
			weights[j*4]=1.0
		a[Mesh.ARRAY_BONES]=bones
		a[Mesh.ARRAY_WEIGHTS]=weights
		surface(target,a,extra.surface_get_name(s),extra.surface_get_material(s))
	scene.free()
	ref.set_meta("ds_mesh",target)
	ref.set_meta("ds_dye",row[1])
	swatches(ref,1,[row[1],"282730","813040","c87939","2d5947","dad2b9","365885"] if is_hat else [row[1],"262931","485137","626d79","ab9566","d4d6cf"])
	swatches(ref,2,[row[2],"252528","c9c4aa","985435","56716b"])
	tables[0][team].append(ref)

func surface(target,arrays,label,material):
	var s=target.get_surface_count()
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	target.surface_set_name(s,label)
	target.surface_set_material(s,material)

# Some alternate tops were made for a different neck. Close the opening
# with an inner knit collar that follows the shoulder and head joints.
func collar(target,skin):
	var shoulder=3
	var head=4
	for i in skin.get_bind_count():
		if skin.get_bind_name(i)==&"shoulders": shoulder=i
		if skin.get_bind_name(i)==&"head": head=i
	var back=skin.get_bind_pose(head).affine_inverse()
	var verts=PackedVector3Array()
	var normals=PackedVector3Array()
	var weights=PackedFloat32Array()
	var bones=PackedInt32Array()
	var indices=PackedInt32Array()
	var segments=16
	var rings=[
		[1.44,0.135,0.136,0.0],[1.54,0.122,0.116,0.04],
		[1.586,0.109,0.104,0.12],[1.632,0.088,0.091,0.32],
		[1.658,0.076,0.079,0.67],[1.714,0.061,0.069,0.96]
	]
	for j in rings.size():
		var row=rings[j]
		for i in segments:
			var rad=TAU*i/segments
			var p=Vector3(row[1]*cos(rad),row[0]-1.703,row[2]*sin(rad))
			verts.append(back*p)
			normals.append(back.basis*Vector3(cos(rad),0.25,sin(rad)).normalized())
			bones.append_array(PackedInt32Array([shoulder,head,0,0]))
			weights.append_array(PackedFloat32Array([1.0-row[3],row[3],0,0]))
			if j>0:
				var v=i+j*segments
				var next=(i+1)%segments+j*segments
				indices.append_array(PackedInt32Array([v-segments,next-segments,v,v,next-segments,next]))
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=verts
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_WEIGHTS]=weights
	a[Mesh.ARRAY_BONES]=bones
	a[Mesh.ARRAY_INDEX]=indices
	var mat=finish("211e20")
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface(target,a,"inner_collar",mat)


