extends RefCounted
## A character's look from the "_look" block of its json (the generic template, 1 Dec; characters/README.md): its
## colours by slot, a swapped colour texture and things attached to its bones, all without touching the rig.
## character_model.gd calls apply() once its materials are its own and before the blink reads the texture.
##
##   "_look": {
##     "regions": "res://characters/template/template_regions.png",   which texel is which slot (make_template.py)
##     "colours": {"skin": "#c89a78", "hair": "#2b2b2b", "top": [0.1, 0.3, 0.6], ...},   any of SLOTS but "keep"
##     "texture": "res://characters/<id>/<id>_paint.png",   painted on the template's layout (<id>_guide.png)
##     "attach": [{"bone": "Head", "scene": "res://props/.../cap.glb", "pos": [0, 0.12, 0.02], "rot": [0, 0, 0],
##                 "scale": 1.0},
##                {"bone": "Spine2", "mesh": "box", "size": [0.3, 0.3, 0.12], "colour": "#333333", "pos": [0, 0, -0.18]}]
##   }
## A colour paints over its slot of the texture (the swapped one if there is one), keeping that texel's light and
## dark; slots without a colour keep the texture. tools/characters/bake_look.py does that ahead and adds
## "baked": {"texture", "colours", "from"}; the baked texture is worn while the colours and swapped texture match.
## "pos" is game metres from the bone, along the body as it stands (x to its left, y up, z forward), "rot" degrees in the same frame, "scale" a multiplier; "mesh" is box, sphere,
## cylinder or capsule ("size" in metres) for when there is no model yet.

const SLOTS := ["keep", "skin", "hair", "top", "bottom", "shoes", "accent", "trim"]
const MESHES := ["box", "sphere", "cylinder", "capsule"]

static var _cache := {}   # id and look -> texture, so eight of one character recolour once

static func apply(m: Node3D) -> void:
	var look: Dictionary = m.meta.get("_look", {})
	if look.is_empty() or m._mats.is_empty():
		return
	var tex := texture_for(String(m.id), look, m._mats[0].albedo_texture)
	if tex != null:
		for mat in m._mats:
			mat.albedo_texture = tex
	for a in look.get("attach", []):
		if a is Dictionary:
			attach(m, a)

## the colour texture for this look, or null to keep the model's own
static func texture_for(cid: String, look: Dictionary, own: Texture2D) -> Texture2D:
	var cols: Dictionary = look.get("colours", {})
	var tpath := String(look.get("texture", ""))
	if cols.is_empty() and tpath == "":
		return null
	var key := "%s:%d" % [cid, look.hash()]
	if _cache.has(key):
		return _cache[key]
	# (18 Dec) baked by tools/characters/bake_look.py: worn as it is while the colours and swapped texture still match,
	# so the line-up's twenty don't take 0.6 s a template character to load
	var baked: Dictionary = look.get("baked", {})
	if not cols.is_empty() and not baked.is_empty():
		var bpath := String(baked.get("texture", ""))
		if baked.get("colours", {}) == cols and String(baked.get("from", "")) == tpath and ResourceLoader.exists(bpath):
			_cache[key] = load(bpath) as Texture2D
			return _cache[key]
		push_warning("%s: _look colours changed since the bake: recolouring at load (run tools/characters/bake_look.py %s)" % [cid, cid])
	var base_tex: Texture2D = own
	if tpath != "":
		if not ResourceLoader.exists(tpath):
			push_warning("%s: _look texture %s not found" % [cid, tpath])
		else:
			base_tex = load(tpath) as Texture2D
	var out: Texture2D = base_tex
	if not cols.is_empty():
		var img := recolour(cid, look, base_tex)
		if img != null:
			out = ImageTexture.create_from_image(img)
	_cache[key] = out
	return out

## the base texture with each coloured slot painted over, or null if it can't be read (no regions, no image)
static func recolour(cid: String, look: Dictionary, base_tex: Texture2D) -> Image:
	var rpath := String(look.get("regions", ""))
	if rpath == "" or not ResourceLoader.exists(rpath):
		push_warning("%s: _look colours need \"regions\" (tools/characters/make_template.py)" % cid)
		return null
	var reg := _image(load(rpath))
	var base := _image(base_tex)
	if reg == null or base == null:
		return null
	if reg.get_size() != base.get_size():
		reg.resize(base.get_width(), base.get_height(), Image.INTERPOLATE_NEAREST)
	# per slot: r, g, b (0..255) or -1 to keep the texture there
	var pal := PackedFloat32Array()
	pal.resize(SLOTS.size() * 3)
	pal.fill(-1.0)
	for name in (look.get("colours", {}) as Dictionary):
		var s := SLOTS.find(String(name))
		if s <= 0:
			push_warning("%s: _look colour slot \"%s\" isn't one of %s" % [cid, name, str(SLOTS.slice(1))])
			continue
		var c := parse_colour(look.colours[name])
		pal[s * 3] = c.r * 255.0
		pal[s * 3 + 1] = c.g * 255.0
		pal[s * 3 + 2] = c.b * 255.0
	var src := base.get_data()
	var rd := reg.get_data()
	var n := base.get_width() * base.get_height()
	for i in n:
		var s: int = rd[i * 3] >> 5
		var p := s * 3
		if pal[p] < 0.0:
			continue
		var sh: float = rd[i * 3 + 1] / 127.5
		var o := i * 3
		src[o] = clampi(int(pal[p] * sh + 0.5), 0, 255)
		src[o + 1] = clampi(int(pal[p + 1] * sh + 0.5), 0, 255)
		src[o + 2] = clampi(int(pal[p + 2] * sh + 0.5), 0, 255)
	var out := Image.create_from_data(base.get_width(), base.get_height(), false, Image.FORMAT_RGB8, src)
	out.generate_mipmaps()
	return out

## an uncompressed RGB8 copy of a texture's or image's pixels, or null
static func _image(r: Resource) -> Image:
	var img: Image = null
	if r is Image:
		img = (r as Image).duplicate() as Image
	elif r is Texture2D:
		img = (r as Texture2D).get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGB8)
	return img

## "#rrggbb", a colour name ("tomato"), or [r, g, b] in 0..1
static func parse_colour(v: Variant) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	if v is Color:
		return v
	return Color.from_string(String(v), Color.MAGENTA)

static func _v3(v: Variant, d := Vector3.ZERO) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return d

## one thing on a bone; returns its holder (under a BoneAttachment3D) or null
static func attach(m: Node3D, a: Dictionary) -> Node3D:
	var cid := String(m.id)
	var bone := String(a.get("bone", "Head"))
	var skel: Skeleton3D = m.skel
	var bi := skel.find_bone(bone)
	if bi < 0:
		push_warning("%s: _look attach bone \"%s\" not in the skeleton" % [cid, bone])
		return null
	var thing: Node3D = null
	if a.has("scene"):
		var path := String(a.scene)
		if ResourceLoader.exists(path) and load(path) is PackedScene:
			thing = (load(path) as PackedScene).instantiate() as Node3D
		else:
			push_warning("%s: _look attach scene %s not found" % [cid, path])
	elif String(a.get("mesh", "")) in MESHES:
		thing = _primitive(a)
	if thing == null:
		return null
	var k: float = m.k
	var ba := BoneAttachment3D.new()
	ba.name = "Look_%s_%d" % [bone, skel.get_child_count()]
	ba.bone_name = bone
	skel.add_child(ba)
	# the offset is in game metres along the body as it stands (the bone's rest place, not its own axes)
	var rest := skel.get_bone_global_rest(bi)
	var want := Transform3D(Basis.from_euler(_v3(a.get("rot")) * PI / 180.0), rest.origin + _v3(a.get("pos")) / k)
	var holder := Node3D.new()
	holder.name = "Holder"
	ba.add_child(holder)
	holder.transform = Transform3D(rest.basis.orthonormalized(), rest.origin).affine_inverse() * want
	holder.scale = Vector3.ONE * float(a.get("scale", 1.0)) / k
	holder.add_child(thing)
	var parts: Array = thing.find_children("*", "MeshInstance3D", true, false)
	if thing is MeshInstance3D:
		parts.append(thing)
	for mi: MeshInstance3D in parts:
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:   # its own copy, so being marked shows it through walls with the body
				var c := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				c.rim_enabled = true   # the body's soft rim (character_model.gd), so a board or a pack keeps its shape
				c.rim = m._mats[0].rim if not m._mats.is_empty() else 0.5   # against a dark background as the clothes do (17 Dec)
				c.rim_tint = 0.6
				mi.set_surface_override_material(s, c)
				m._mats.append(c)
		m.meshes.append(mi)
	return holder

static func _primitive(a: Dictionary) -> MeshInstance3D:
	var size := _v3(a.get("size"), Vector3(0.2, 0.2, 0.2))
	var pm: PrimitiveMesh
	match String(a.mesh):
		"box":
			var b := BoxMesh.new()
			b.size = size
			pm = b
		"sphere":
			var s := SphereMesh.new()
			s.radius = size.x * 0.5
			s.height = size.y
			pm = s
		"cylinder":
			var c := CylinderMesh.new()
			c.top_radius = size.x * 0.5
			c.bottom_radius = size.x * 0.5
			c.height = size.y
			pm = c
		_:
			var p := CapsuleMesh.new()
			p.radius = size.x * 0.5
			p.height = maxf(size.y, size.x)
			pm = p
	var mat := StandardMaterial3D.new()
	mat.albedo_color = parse_colour(a.get("colour", "#808080"))
	mat.roughness = float(a.get("roughness", 0.6))
	mat.metallic = float(a.get("metallic", 0.0))
	pm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.name = String(a.mesh)
	return mi
