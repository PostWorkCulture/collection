extends RefCounted
## The Valley's own trees, planted on the Mansion too (Pete, 4 Dec: both maps should feel like part of the same game;
## then, of the trees built here in code: "I don't really like the trees in mansion now, the ones in the valley image are
## perfect"). They are 1v1's three tree models, copied out of level/valley/valley.glb by
## tools/valley_export/extract_trees.gd into level/valley_trees/tree_<n>.res: unit high, the Valley's own texture,
## with distance LODs. Two of them are round leafy trees and one is a pine. Two kinds:
## - "broad": any of the three
## - "tall": the pine, slimmed a little, for the drive's avenue and among the belt
## Forests are MultiMeshes (one draw per model); a few single trees can cast shadows.
## They sway in the wind (Pete, 8 Dec; level/wind.gd), as the Valley's do.

const Wind := preload("res://level/wind.gd")
const MODELS := ["res://level/valley_trees/tree_0.res", "res://level/valley_trees/tree_1.res", "res://level/valley_trees/tree_2.res"]
const TALL := 1               # the pine
const TALL_SLIM := 0.72       # its width for "tall"
const VARIANTS := 3

static var _meshes := {}      # model index -> Mesh

## the unit-high mesh for `kind` ("broad" or "tall") and `variant`
static func mesh(kind: String, variant: int) -> Mesh:
	var i := TALL if kind == "tall" else posmod(variant, MODELS.size())
	if not _meshes.has(i):
		_meshes[i] = load(MODELS[i]) if ResourceLoader.exists(MODELS[i]) else null
	return _meshes[i]

## the width scale for `kind` (1 but for the slimmed "tall")
static func _slim(kind: String) -> float:
	return TALL_SLIM if kind == "tall" else 1.0

## one tree `h` m tall at `pos`, turned `turn` degrees; casts a shadow if asked
static func plant(parent: Node3D, kind: String, variant: int, pos: Vector3, h: float, turn: float, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(kind, variant)
	mi.name = "Tree_" + kind
	if mi.mesh:
		mi.material_override = Wind.tree(mi.mesh.surface_get_material(0))
	parent.add_child(mi)
	var w := h * _slim(kind)
	mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3(w, h, w)), pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

## many trees, no shadows: `trees` is an Array of [kind, pos, h, turn]; one MultiMesh per model
static func forest(parent: Node3D, trees: Array, rng: RandomNumberGenerator, name := "Trees") -> int:
	var groups := {}
	for t in trees:
		var kind := String(t[0])
		var key := "%s:%d" % [kind, rng.randi() % VARIANTS]
		if not groups.has(key):
			groups[key] = []
		var h: float = t[2]
		var w := h * _slim(kind)
		var b := Basis(Vector3.UP, deg_to_rad(float(t[3]))).scaled(Vector3(w * rng.randf_range(0.9, 1.1), h, w * rng.randf_range(0.9, 1.1)))
		groups[key].append(Transform3D(b, t[1]))
	for key in groups:
		var bits := String(key).split(":")
		var m := mesh(bits[0], int(bits[1]))
		if m == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		var list: Array = groups[key]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%s" % [name, String(key).replace(":", "_")]
		mmi.multimesh = mm
		mmi.material_override = Wind.tree(m.surface_get_material(0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		parent.add_child(mmi)
	return trees.size()
