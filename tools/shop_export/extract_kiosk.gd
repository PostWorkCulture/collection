extends SceneTree
## Saves the Mansion's shop kiosk (the web Mansion's, lifted out of level/mansion.glb, merged and finished by
## level/level_builder.gd as in a match) to shop/kiosk.scn, so the Valley's four shops are the very same kiosk instead
## of grey boxes (Pete, 4 Dec: tie the maps together, "the same game pieces on both maps"). Saved facing +z, its feet
## at the origin. Re-run it if the kiosk's look changes on the Mansion.
## Run it from inside the project (copy it to collection/, run, then delete the copy):
##   godot --headless --path collection --script res://extract_kiosk.gd

const LevelBuilder := preload("res://level/level_builder.gd")
const OUT := "res://shop/kiosk.scn"

var _started := false
var _done := false

func _process(_dt: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done

## (the build takes a few frames since 9 Dec, so this runs as a coroutine and _process quits once it's done)
func _run() -> void:
	var lb: Node3D = LevelBuilder.new()
	lb.map = "mansion"
	root.add_child(lb)
	paused = true   # (nothing in the half-built house moves, as in the game)
	await lb.build()
	paused = false
	var shop: Node3D = lb.shop_spots[0].look
	var inv := shop.global_transform.affine_inverse()
	var out := Node3D.new()
	out.name = "Kiosk"
	var n := 0
	for c in shop.get_children():
		if not c is Node3D:
			continue
		var d := (c as Node3D).duplicate() as Node3D
		d.transform = inv * (c as Node3D).global_transform
		out.add_child(d)
		_own(d, out)
		n += 1
	var ps := PackedScene.new()
	ps.pack(out)
	var err := ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print("KIOSK %s: %d parts from %s, err=%d" % [OUT, n, shop.name, err])
	_done = true

func _own(n: Node, owner_node: Node) -> void:
	n.owner = owner_node
	for c in n.get_children():
		_own(c, owner_node)
