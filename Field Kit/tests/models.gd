extends Node
## Offline geometry regression. Run as the last autoload of Field Kit QA.
## Pass "icons" on a rendered run to export transparent inventory sprites
## through the actual shop viewport, in the original dimensions.
var output: String
var report: FileAccess
var failures := 0
var triangles := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		report.store_line("FAIL " + message)
		failures += 1

func inspect_model(fk: Node, key: String) -> void:
	var model: Node3D = fk.preview(key,"")
	var copy: Node3D = fk.preview(key,"")
	var start := triangles
	var finishes := {}
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var tag := key + "/" + str(part.name)
		var mesh := part.mesh
		check(mesh == copy.get_node(model.get_path_to(part)).mesh,tag + " bypasses mesh cache")
		check(mesh.get_surface_count() == 1,tag + " extra surfaces")
		var arrays := mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		triangles += int((verts.size() if indices.is_empty() else indices.size())/3.0)
		if indices.is_empty():
			continue # Crossbow cables and limbs use the accessory mesh builder.
		var mat := mesh.surface_get_material(0) as StandardMaterial3D
		check(mat != null and mat.metallic_texture != null and mat.roughness_texture == mat.metallic_texture,tag + " missing finish lookup")
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		check(uv.size() == verts.size(),tag + " incomplete finish data")
		for i in range(0,indices.size(),3):
			var a := indices[i]
			var b := indices[i+1]
			var c := indices[i+2]
			var normal := (verts[c]-verts[a]).cross(verts[b]-verts[a]).normalized()
			if not normal.is_finite() or normal.dot(normals[a]+normals[b]+normals[c]) <= 0.0:
				check(false,"%s triangle %d folded or degenerate" % [tag,i/3])
				break
			if uv[a] != uv[b] or uv[a] != uv[c]:
				check(false,tag + " finish interpolation across boundary")
				break
			finishes[uv[a].x > 0.5] = true
	check(finishes.size()==2,key + " requires metal and matte faces")
	report.store_line("%s %d triangles" % [key,triangles - start])
	model.free()
	copy.free()

func export_icons(fk: Node) -> void:
	var parent := Control.new()
	add_child(parent)
	parent.hide()
	var shop = fk.Shop.new()
	parent.add_child(shop)
	shop.setup(fk,parent)
	shop._page="Weapons"
	var viewport: SubViewport = shop._viewport
	var ids: Array = fk.Catalog.WEAPONS.keys() + fk.Catalog.MELEE.keys()
	for spec in fk.Catalog.WEAPONS.values():
		if spec.mag not in ["magazine_fk_bison","magazine_fk_sable","magazine_fk_pike"]:
			ids.append(spec.mag)
	for key: String in ids:
		var dims: Vector2i = fk.icon(key).get_size()
		shop.selected_id = key
		shop._show_model()
		var pose := Vector3(10,-18,0)
		if key.begins_with("magazine_fk_"):
			pose = Vector3(10,-24,0)
		elif key=="claw":
			pose = Vector3(20,-25,0)
		elif key in fk.Catalog.MELEE:
			pose = Vector3(0,-15,-90)
		shop._pivot.rotation_degrees = pose
		shop._draw_pose()
		viewport.size = dims*4
		var frame := Transform3D(shop._pivot.basis.orthonormalized(),Vector3.ZERO)
		var span := (frame*AABB(-shop._extents*0.5,shop._extents)).size
		shop._camera.size = 1.075*shop._pivot.scale.x*maxf(span.y,span.x*float(dims.y)/dims.x)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for _i in 6:
			await RenderingServer.frame_post_draw
		var img := viewport.get_texture().get_image()
		check(img.get_size()==dims*4,key + " wrong render dimensions")
		img.resize(dims.x,dims.y,Image.INTERPOLATE_LANCZOS)
		var rect := img.get_used_rect()
		check(rect.has_area() and rect.grow(1).intersection(Rect2i(Vector2i.ZERO,dims)) == rect.grow(1),key + " empty or clipped icon")
		check(img.save_png(output.path_join(key+".png")) == OK,key + " icon export")
		report.store_line("ICON %s %s" % [key,rect])
		report.flush()
		shop._camera.size = 1.0
	shop._clear_model()
	parent.queue_free()
	await get_tree().process_frame

func _ready() -> void:
	output = OS.get_environment("FK_OUT")
	if OS.get_user_data_dir().get_file()!="Field Kit QA" or Network.lobby_id!=0 or not output.is_absolute_path():
		get_tree().quit(2)
		return
	get_window().unfocusable = true
	report = FileAccess.open(output.path_join("result.txt"),FileAccess.WRITE)
	var fk := get_node("/root/FieldKit")
	for key in fk.Catalog.WEAPONS:
		inspect_model(fk,key)
	if "icons" in OS.get_cmdline_user_args():
		check(DisplayServer.get_name()!="headless","icons requires a rendered run")
		if failures == 0:
			await export_icons(fk)
	report.store_line("FINISHED %d triangles, %d failures" % [triangles,failures])
	report.close()
	get_tree().quit(1 if failures>0 else 0)
