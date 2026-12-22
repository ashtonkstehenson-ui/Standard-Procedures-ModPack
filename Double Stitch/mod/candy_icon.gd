extends RefCounted
## The stock picker checks existence with one random suffix and loads a
## second random suffix. Reserve all three names for the new item only.
## The owning node must retain the returned array for the duration of play.
const ICON := "res://assets/textures/item/inventory_icons/icon_ds_lollipop_%d.png"
const SIZE := Vector2i(128, 70)
const EDGE := Color("372738")
const PAPER := Color("fff5df")
const SHINE := Color("fffaf0")

func install() -> Array[ImageTexture]:
	var result: Array[ImageTexture] = []
	var model = load(get_script().resource_path.get_base_dir().path_join("sweets.gd"))
	var palette: Array[Color] = []
	for code in model.COLORS:
		palette.append(Color(code))
	for i in 3:
		var path := ICON % i
		var icon := ImageTexture.create_from_image(_draw((i-1)*0.058, palette, model.BREAKS, model.SPIN))
		icon.take_over_path(path)
		result.append(icon)
		if not ResourceLoader.exists(path) or ResourceLoader.load(path) != icon:
			push_warning("[Double Stitch] Inventory icon unavailable: " + path)
	return result

# Native melee thumbnails run horizontally, hilt to the left. Use the
# model's actual candy bands and gloss breaks, reduced to inventory scale.
func _draw(tilt: float, colors: Array[Color], breaks: Array, spin: float) -> Image:
	var img := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	for y in SIZE.y:
		for x in SIZE.x:
			var p := (Vector2(x+0.5,y+0.5)-Vector2(SIZE)*0.5).rotated(-tilt)
			var q := p-Vector2(29,0)
			var r := q.length()
			var c := Color.TRANSPARENT
			if r < 33.5:
				var angle := wrapf(atan2(q.x, q.y), 0, TAU)
				var phase := wrapf(angle-spin*minf(r/28.6,1.0), 0, TAU)/TAU
				var idx := 0
				while idx+1 < colors.size() and phase >= breaks[idx+1]:
					idx += 1
				var f := inverse_lerp(breaks[idx],breaks[idx+1],phase)
				var shade := 0.96+0.055*sin(PI*f)-0.0025*(q.y+q.x*0.3)
				shade -= 0.25*smoothstep(28,32.5,r)
				c = colors[idx]*shade
				var shine := 1.0-smoothstep(0.2,2.0,absf(r-24.5))
				if (angle > 1.77 and angle < 2.24) or (angle > 2.31 and angle < 2.49):
					c = c.lerp(SHINE,shine*0.93)
				if angle > 4.96 and angle < 5.39:
					c = c.lerp(SHINE,0.8*(1.0-smoothstep(0.0,1.1,absf(r-27.5))))
				c = c.lerp(EDGE,smoothstep(31.2,32.6,r))
				c.a = 1.0-smoothstep(32.3,33.5,r)
			if p.x < 0 and p.x > -63.5 and absf(p.y)<3.5:
				var top := c
				var d := (p-Vector2(maxf(p.x,-60),0)).length()
				c = PAPER.lerp(Color("ae9da1"),smoothstep(0,2.6,p.y))
				if p.x > -12 and p.x < -10:
					c = colors[0]
				elif p.x > -9 and p.x < -7:
					c = colors[5]
				c = c.lerp(EDGE,smoothstep(1.8,2.9,d))
				c.a = 1.0-smoothstep(2.5,3.45,d)
				c = c.blend(top)
			if c.a > 0:
				img.set_pixel(x,y,c)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	return img
