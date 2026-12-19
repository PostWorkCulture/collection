extends Node3D
## A gun pickup: the gun floats and turns slowly over a thin white ring whose brightness pulses. Walk within 1.2 m
## (and 1.6 m up or down) to take it, unless your current gun still has 10+ bullets: then, if it's a different gun,
## you can swap (interact): yours drops here with the bullets it has left and you take this one. Taken pickups come
## back somewhere new after 15 s (the match picks where); a swapped-out gun is temporary: it lies there for 20 s.
## (Bat pickups are still supported but no longer placed: everyone carries a bat.)
## Gadget pickups (Pete, 26 Nov) work the same way: a proximity mine or a stun grenade (you carry one of each at most, so
## you can't take another while you hold one) or a speed boost (taken at once: half as fast again for 10 s).
## Crates (Pete, 4 Dec: "contain pickups that explode on collection and reveal your item spinning round on screen
## briefly (item picture on side of the box too) so they're easier to see"): every placed pickup sits in a wooden crate
## (crates/crate.gd) with a picture of what's inside on each side; taking it (or swapping for it) bursts the crate
## (crates/crate_burst.gd) and the match tells the HUD (item_revealed), which spins the item on screen for a moment.
## A dropped gun lies in the open, and so does what's left when you only had room for some of a gun's bullets.

const Weapons := preload("res://weapons/weapons.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const Sfx := preload("res://audio/sfx.gd")
const GadgetModel := preload("res://gadgets/gadget_model.gd")
const Crate := preload("res://crates/crate.gd")
const CrateBurst := preload("res://crates/crate_burst.gd")
const ItemView := preload("res://crates/item_view.gd")
const GADGETS := ["mine", "stun", "boost"]
const BOX := 0.8            # the crate's size
const HOVER := 0.25         # the crate floats this far over the floor (Pete, 4 Dec: "slightly hovering above the ground/floor/roof/terrain")
const HOVER_BOB := 0.07     # and bounces up this much (Pete, 4 Dec: "gently, slightly, bounce up and down")
const LABEL := 0.7         # its picture, as a share of a side

static var _icons := {}     # "kind/id/skin" -> the item's picture (ItemView, kept in the match)
## The crate's frame is painted by what is inside (Pete, 10 Dec: "make the box colour an identifier as well"), so you
## can tell from across a room, where the picture is a speck: lime the SMGs, black the rifles, grey the crossbow, red
## the rocket launcher, purple the sniper (Pete, 11 Dec: "Yes, own colour"); plain wood the gadgets and the rest
## (pistol, revolver, shotgun, bat: Pete, leave them plain). crates/crate.gd FINISHES
const RIFLES := ["aug", "akm", "m4"]
const CRATE_FINISHES := ["pine", "lime", "black", "grey", "red", "purple", "gold"]

static func crate_finish(k: String, gid: String) -> String:
	if k != "gun":
		return "pine"
	if gid in Weapons.SMG_IDS:
		return "lime"
	if gid in RIFLES:
		return "black"
	if gid == "crossbow":
		return "grey"
	if gid == "rocket":
		return "red"
	if gid == Weapons.RAINBOW:   # (Splat Snipers' rainbow sniper: gold)
		return "gold"
	if Weapons.is_sniper(gid):   # (all six: Splat Snipers, 11 Dec)
		return "purple"
	return "pine"

const TAKE_R := 1.2
const TAKE_H := 1.6
const PICK_BACK := 15.0

var game: Node = null
var kind := "gun"           # "gun", "bat", or a gadget: "mine", "stun", "boost"
var id := ""                # which gun
var ammo := Weapons.AMMO    # bullets in it (a swapped-out gun keeps what it had left)
var skin := "classic"       # its skin (WeaponModel.SKINS): random each time it's placed, kept when it changes hands
var active := false
var temporary := false
var crated := false         # a temporary one in a crate all the same (the Valley fort's cave goodies)
## the gun someone dropped as they were eliminated: you only take it if you choose to, with interact (Pete, 7 Dec: "you
## shouldn't automatically pickup a downed enemies weapon unless you choose to"); bots still take it as they walk over
var by_choice := false
var life := 0.0
var _back := 0.0
var _spin: Node3D
var _model: Node3D
var _ring_mat: StandardMaterial3D
var _ring: MeshInstance3D   # (only under an open pickup: none under a crate, Pete 4 Dec)
var _t := randf() * 10.0
var boxed := false          # in its crate (unopened)
var bursts := 0             # (the checks) crates burst open
var _box: Node3D
var _look: MeshInstance3D   # the crate itself
var finish := ""            # its finish (crate_finish)
var _pic_mat: StandardMaterial3D

func _ready() -> void:
	_spin = Node3D.new()
	add_child(_spin)
	var ring := MeshInstance3D.new()
	_ring = ring
	var tm := TorusMesh.new()
	tm.inner_radius = 0.6
	tm.outer_radius = 0.64
	tm.rings = 48
	tm.ring_segments = 6
	ring.mesh = tm
	ring.position.y = 0.03
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(1, 1, 1, 0.55)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	visible = false

func show_at(p: Vector3, new_id: String) -> void:
	# (5 Dec) its spin and bob run at the physics tick: drawn between ticks so they stay smooth on fast screens
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	global_position = p
	reset_physics_interpolation()
	id = new_id
	if _model:
		_model.queue_free()
	if kind in GADGETS:
		_model = GadgetModel.make(kind)
		_model.scale = Vector3.ONE * (2.4 if kind == "mine" else 2.2)
	else:
		_model = WeaponModel.make("bat" if kind == "bat" else id, skin)
		_model.scale = Vector3.ONE * 1.5
	if kind == "bat":
		_model.rotation.x = 1.05   # stand the bat up
	_spin.add_child(_model)
	boxed = not temporary or crated
	if boxed:
		_crate_up()
	_spin.visible = not boxed
	_ring.visible = not boxed
	if _box:
		_box.visible = boxed
	active = true
	visible = true

## the crate round it, its sides showing what's inside
func _crate_up() -> void:
	if _box == null:
		_box = Node3D.new()
		_box.name = "Crate"
		add_child(_box)
		for each: String in CRATE_FINISHES:   # (every finish made now, so a crate changing kind mid-match builds nothing)
			Crate.look(BOX, each, false).free()
		_pic_mat = StandardMaterial3D.new()
		_pic_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_pic_mat.alpha_scissor_threshold = 0.4
		_pic_mat.roughness = 0.6
		_pic_mat.emission_enabled = true
		_pic_mat.emission_energy_multiplier = 0.3
		_pic_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var iq := QuadMesh.new()
		iq.size = Vector2.ONE * BOX * LABEL
		for side in 4:   # the picture straight on the wood (Pete, 4 Dec: no white panel behind it)
			var yaw := side * PI * 0.5
			var out := Vector3(sin(yaw), 0, cos(yaw))
			var mi := MeshInstance3D.new()
			mi.mesh = iq
			mi.material_override = _pic_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.basis = Basis(Vector3.UP, yaw)
			mi.position = out * (BOX * 0.5 + 0.014) + Vector3(0, BOX * 0.5, 0)
			_box.add_child(mi)
	var fin := crate_finish(kind, id)
	if fin != finish:
		if _look:
			_look.queue_free()
		finish = fin
		_look = Crate.look(BOX, fin, false)   # no braces: they ran across the picture (Pete, 10 Dec)
		_box.add_child(_look)
	_box.rotation.y = randf_range(-0.5, 0.5)
	_box.position.y = HOVER
	var tex: Texture2D = _icon(kind, id, skin)
	_pic_mat.albedo_texture = tex
	_pic_mat.emission_texture = tex

## the item's picture, made once per item and skin (a frozen ItemView in the match)
func _icon(k: String, gid: String, sk: String) -> Texture2D:
	var key := "%s/%s/%s" % [k, gid, sk]
	var held: Variant = _icons.get(key)   # (static: after a map switch's reload it holds the last world's, freed)
	var v: SubViewport = held as SubViewport if held != null and is_instance_valid(held) else null
	if v == null:
		v = ItemView.new()
		v.name = "Icon"
		(game if game else self).add_child(v)
		v.call("build", k, gid, sk, 192, false)
		_icons[key] = v
	return v.get_texture()

## the crate breaks open (taken, or swapped for): its bits fly, the item's left in the open for what's left of it
func _burst(f: Node) -> void:
	if not boxed:
		return
	boxed = false
	bursts += 1
	_box.visible = false
	_spin.visible = true
	_ring.visible = true
	CrateBurst.at(get_parent(), global_position, BOX, finish, _box.position.y)
	# (Pete, 10 Dec: "there's also no crate collection sounds": 1v1's crate thud read as nothing) a crack and a pop
	Sfx.play(game, "crate_open", global_position, 0.0, randf_range(0.96, 1.06), 20.0)
	if game and game.has_signal("item_revealed"):
		game.item_revealed.emit(f, kind, id, skin)

func wait(secs: float) -> void:
	active = false
	visible = false
	_back = secs

func _physics_process(dt: float) -> void:
	if game == null:
		return
	if not active:
		if temporary:
			return
		_back -= dt
		if _back <= 0.0:
			game.place_pickup(self)
		return
	_t += dt
	if boxed:   # hovering a little over whatever it's on, bouncing gently up and down
		_box.position.y = HOVER + absf(sin(_t * 2.2)) * HOVER_BOB
	else:   # the open item turning over its glowing ring. (19 Dec, the fps review) Only out of a crate: in one they're
		# hidden, and were turned and their ring's material set every step all the same
		_spin.rotation.y += dt * 0.9
		_spin.position.y = 0.35 + 0.45 + sin(_t * 2.4) * 0.08
		_ring_mat.albedo_color.a = 0.55 + sin(_t * 4.0) * 0.2
	if temporary:
		life -= dt
		if life <= 0.0:
			_remove()
			return
	var at := global_position
	for f in game.fighters:
		if not f.alive or f.downed:
			continue
		var d: Vector3 = f.global_position - at
		if d.x * d.x + d.z * d.z < TAKE_R * TAKE_R and absf(d.y) < TAKE_H:
			# offered, not taken: interact picks it up (swap). The same gun as yours isn't offered: its bullets are
			# taken as you walk over (Pete, 7 Dec)
			if by_choice and f.is_player and f.gun_id != id:
				f.swap_offer = self
				f.swap_offer_t = 0.15
				continue
			if _take(f):
				_burst(f)
				return
			if kind == "gun" and f.gun_id != "" and f.gun_id != id:   # could swap: offer it while they stand here
				f.swap_offer = self
				f.swap_offer_t = 0.15

func _take(f: Node) -> bool:
	if kind in GADGETS:
		match kind:
			"mine":
				if f.mines >= f.ITEMS_MAX:
					return false
				f.mines += 1
				f.last_item = "mine"
			"stun":
				if f.stuns >= f.ITEMS_MAX:
					return false
				f.stuns += 1
				f.last_item = "stun"
			"boost":
				f.start_boost()
		if kind == "boost":   # (6 Dec: a punchy zap, louder and further than the other pickups)
			Sfx.play(game, "pick_boost", global_position, 0.0, 1.0, 18.0, 0.04)
		else:
			Sfx.play(game, "pick_item", global_position, -4.0, 1.0, 10.0, 0.05)
	elif kind == "bat":
		if not f.can_take_bat():
			return false
		f.give_bat()
		Sfx.play(game, "pick_bat", global_position, -3.0, 1.0, 10.0, 0.05)
	elif f.gun_id == id:   # the same gun as yours: just its ammo (Pete, 4 Dec)
		if not f.can_take_ammo(id):
			return false
		var took: int = f.give_ammo(ammo)
		Sfx.play(game, "pick_ammo", global_position, -4.0, 1.0, 10.0, 0.06)
		game.feed_ammo(f, id, took)
		# the gun goes once its bullets are taken, even if you couldn't carry them all (Pete, 7 Dec: "If its the same
		# gun as yours then you get the bullets when you walk over it and gun dissapears"; the rest used to stay)
		if temporary:
			_remove()
		else:
			wait(game.pick_back())
		return true
	else:
		if not f.can_take_gun():
			return false
		f.give_gun(id, ammo, skin)
		Sfx.play(game, "pick_gun", global_position, -3.0, 1.0, 10.0, 0.05)
	game.feed_pickup(f, self)
	if temporary:
		_remove()
	else:
		wait(game.pick_back())
	return true

## swap: the fighter's gun drops here (20 s, with its bullets) and they take this one. A gun dropped by someone
## eliminated (by_choice) is taken this way too: picked up with nothing in hand or an empty gun (that one's let go),
## its ammo taken if it's the same as yours
func swap(f: Node) -> void:
	if not active or kind != "gun" or not f.alive or f.downed:
		return
	if by_choice and (f.gun_id == "" or f.gun_id == id or f.ammo <= 0):
		if f.gun_id == id:   # (its ammo, into yours)
			if not _take(f):
				return
		else:
			f.give_gun(id, ammo, skin)
			Sfx.play(game, "pick_gun", global_position, -3.0, 1.0, 10.0, 0.05)
			game.feed_pickup(f, self)
			_remove()
		f.swap_offer = null
		return
	if f.gun_id == "" or f.gun_id == id:
		return
	var old_id: String = f.gun_id
	var old_ammo: int = f.ammo
	var old_skin: String = f.gun_skin
	f.give_gun(id, ammo, skin)
	f.swap_offer = null
	Sfx.play(game, "pick_gun", global_position, -3.0, 1.0, 10.0, 0.05)
	game.feed_pickup(f, self)
	game.drop_gun(f.global_position, old_id, old_ammo, old_skin)
	_burst(f)
	if temporary:
		_remove()
	else:
		wait(game.pick_back())
	ammo = Weapons.full(id)

func _remove() -> void:
	active = false
	game.forget_pickup(self)
	queue_free()
