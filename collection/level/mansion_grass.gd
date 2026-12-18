extends Node3D
## (Pete, 18 Dec, the review's G9) the Valley's grass tufts, thinly, on the Mansion's lawns: next to the Valley's tufted
## meadow its lawns were flat drawn stripes. The same seven-blade tuft (valley_features.gd), one MultiMesh, swaying in
## the wind and parting round whoever runs through it (wind.gd), only where the house's own floor map says lawn
## (audio/surfaces.gd: mansion.glb's "grass" pieces at ground level, under no path, terrace or rug), inside the
## grounds (the layout's bounds: the lawn piece runs on well past them), and where nothing solid stands on the grass
## (a ray down finds the shops, pads, the fountain, the hedge and the house, all built by now). A look only: nothing
## solid, no shadow, gone past 60 m.

const Surfaces := preload("res://audio/surfaces.gd")
const Wind := preload("res://level/wind.gd")

const DENSITY := 0.07        # tufts a square metre (the Valley's meadow has about 0.16)
const MAX_TUFTS := 2400
const COLS := ["#4f8a2c", "#6aa83c", "#7fbf48", "#5a9634"]   # the Valley's own

var tufts := 0               # (the checks)
var grass_mats: Array = []
var _rng := RandomNumberGenerator.new()

func build(level: Node) -> void:
	name = "MansionGrass"
	_rng.seed = 18122026
	var look: Node = level.get("dressing")
	if look == null:
		return
	var bd: Dictionary = level.layout.get("bounds", {}) if level.get("layout") is Dictionary else {}
	if bd.is_empty():
		return
	var grounds := Rect2(float(bd.x0), float(bd.z0), float(bd.x1) - float(bd.x0), float(bd.z1) - float(bd.z0))
	var floors: Array = Surfaces.mansion_floors(look)
	var lawns: Array = []
	var area := 0.0
	for f in floors:
		if String(f.kind) == "grass" and absf(float(f.y)) < 0.35:
			var r: Rect2 = (f.rect as Rect2).intersection(grounds)
			if r.has_area():
				var g: Dictionary = f.duplicate()
				g.rect = r
				g.area = r.get_area()
				lawns.append(g)
				area += r.get_area()
	if lawns.is_empty():
		return
	var want := mini(MAX_TUFTS, int(area * DENSITY))
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	var xs: Array[Transform3D] = []
	var cols := PackedColorArray()
	var tries := 0
	while xs.size() < want and tries < want * 10:
		tries += 1
		var f: Dictionary = _pick(lawns, area)
		var r: Rect2 = f.rect
		var xz := Vector2(r.position.x + _rng.randf() * r.size.x, r.position.y + _rng.randf() * r.size.y)
		if not Surfaces._covers(f, xz) or _covered(floors, f, xz):
			continue
		ray.from = Vector3(xz.x, float(f.y) + 3.0, xz.y)
		ray.to = Vector3(xz.x, float(f.y) - 0.2, xz.y)
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and (hit.position as Vector3).y > float(f.y) + 0.06:
			continue
		var b := Basis.from_euler(Vector3((_rng.randf() - 0.5) * 0.5, _rng.randf() * TAU, (_rng.randf() - 0.5) * 0.5))
		b = b.scaled(Vector3.ONE * (0.85 + _rng.randf() * 0.7) * 1.3)
		xs.append(Transform3D(b, Vector3(xz.x, float(f.y) - 0.02, xz.y)))
		cols.append(Color(COLS[_rng.randi() % COLS.size()]))
	tufts = xs.size()
	if xs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _swaying(_tuft_mesh())
	mm.instance_count = xs.size()
	for k in xs.size():
		mm.set_instance_transform(k, xs[k])
		mm.set_instance_color(k, cols[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Tufts"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.visibility_range_end = 60.0          # thin grass far off is lost in the lawn's own stripes anyway
	mmi.visibility_range_end_margin = 8.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)

## (collection_game.gd, every frame) the tufts part round whoever is walking through them
func tick(fighters: Array) -> void:
	if not grass_mats.is_empty():
		Wind.walk(grass_mats, fighters)

## a lawn piece at random, by its area
func _pick(lawns: Array, total: float) -> Dictionary:
	var t := _rng.randf() * total
	for f in lawns:
		t -= float(f.area)
		if t <= 0.0:
			return f
	return lawns[lawns.size() - 1]

## a path, terrace, rug or anything else flat lying over the lawn here
func _covered(floors: Array, lawn: Dictionary, xz: Vector2) -> bool:
	for f in floors:
		if f == lawn or float(f.y) <= float(lawn.y) + 0.005 or float(f.y) > float(lawn.y) + 1.2:
			continue
		if Surfaces._covers(f, xz):
			return true
	return false

func _swaying(mesh: Mesh) -> ArrayMesh:
	var out := Wind.sway_mesh(mesh, 0.42, 0.07, 0.012, 0.32)
	for s in out.get_surface_count():
		grass_mats.append(out.surface_get_material(s))
	return out

## seven leaning blades (valley_features.gd's tuft)
func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var a := k / 7.0 * TAU + _rng.randf() * 0.5
		var l := 0.22 + _rng.randf() * 0.2
		var lean := 0.12 + _rng.randf() * 0.14
		var w := 0.035
		var cx := cos(a)
		var cz := sin(a)
		var p0 := Vector3(-cz * w, 0, cx * w)
		var p1 := -p0
		var tip := Vector3(cx * lean, l, cz * lean)
		var n := (p1 - p0).cross(tip - p0).normalized()
		if n.dot(Vector3(cx, 0, cz)) < 0.0:
			n = -n
		var nn := (n + Vector3.UP).normalized()
		for v in [p0, p1, tip]:
			st.set_normal(nn)
			st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.roughness = 0.9
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()
