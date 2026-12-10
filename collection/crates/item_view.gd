extends SubViewport
## A picture of a pickup's item (a gun in its skin, the bat, a mine, a stun grenade or a speed boost), drawn in its own
## little lit world on a clear background (Pete, 4 Dec: pickups come in crates with "item picture on side of the box
## too", and the item "spinning round on screen briefly" when the crate bursts):
## - still: a side view, rendered for a few frames and then frozen (the crates' pictures; costs nothing after)
## - spinning: turning slowly round, drawn every frame (the HUD's reveal; freed when the reveal ends)
## Its texture is get_texture().

const WeaponModel := preload("res://weapons/weapon_model.gd")
const GadgetModel := preload("res://gadgets/gadget_model.gd")
const FRAMES := 4           # still: how long it renders before it freezes

var spin := false
var turn := 0.0             # spinning: radians a second
var _pivot: Node3D
var _world: Node3D
var _n := 0

## kind: "gun", "bat", or a gadget ("mine", "stun", "boost"); id: which gun
## (called again on the same view, it swaps what's in it: item_reveal.gd keeps one, as a new one each time cost
## 8 MB of render targets and up to 110 ms)
func build(kind: String, id: String, skin := "classic", px := 192, spinning := false) -> void:
	if _world:
		remove_child(_world)
		_world.queue_free()
	_n = 0
	set_process(true)
	if size != Vector2i(px, px):
		size = Vector2i(px, px)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	spin = spinning
	turn = 2.6 if spinning else 0.0
	var world := Node3D.new()
	_world = world
	add_child(world)
	_pivot = Node3D.new()
	world.add_child(_pivot)
	var model: Node3D
	if kind in ["mine", "stun", "boost"]:
		model = GadgetModel.make(kind)
	else:
		model = WeaponModel.make("bat" if kind == "bat" else id, skin)
	_pivot.add_child(model)
	if kind == "bat":
		model.rotation.x = 1.05
	# centre it on the pivot and fit it: the model's own box, measured from its meshes
	var box := _bounds(model, Transform3D.IDENTITY)
	var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if big <= 0.0:
		big = 0.5
	model.position = -(model.transform * box.get_center())
	var gadget := kind in ["mine", "stun", "boost"]
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = big * (1.1 if gadget else 0.98)   # (seen a touch from above, a tall gadget ran off the picture's foot)
	cam.near = 0.01
	cam.far = big * 8.0
	# guns point down -z: a side view looks along x, a touch from above
	var from := Vector3(big * 3.0, big * 0.55, big * 0.25 if not spinning else 0.0)
	cam.position = from
	world.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.82, 0.88)
	env.ambient_light_energy = 0.45 if gadget else 0.55
	# the gadgets keep their full colour (Pete, 10 Dec: "much brighter/fun/stronger colours that stand out"): AgX
	# pulled their bright paint towards white, so they looked pastel on the wood
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if gadget else Environment.TONE_MAPPER_AGX
	cam.environment = env
	var key := DirectionalLight3D.new()
	key.light_energy = 1.0 if gadget else 1.25
	key.light_color = Color(1.0, 0.96, 0.9)
	world.add_child(key)
	key.look_at_from_position(Vector3(2, 3, 1.5), Vector3.ZERO, Vector3.UP)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.48 if gadget else 0.6
	rim.light_color = Color(0.85, 0.9, 1.0)
	world.add_child(rim)
	rim.look_at_from_position(Vector3(-2, 1.5, -2), Vector3.ZERO, Vector3.UP)

static func _bounds(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	for c in n.get_children():
		if not (c is Node3D):
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		var b := AABB()
		var has := false
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			b = cx * (c as MeshInstance3D).mesh.get_aabb()
			has = true
		var sub := _bounds(c, cx)
		if sub.size != Vector3.ZERO:
			b = b.merge(sub) if has else sub
			has = true
		if has:
			out = b if first else out.merge(b)
			first = false
	return out

func _process(dt: float) -> void:
	if spin:
		_pivot.rotation.y += turn * dt
		return
	_n += 1
	if _n > FRAMES:
		render_target_update_mode = SubViewport.UPDATE_DISABLED   # keep the last picture
		set_process(false)
