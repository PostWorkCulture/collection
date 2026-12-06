extends Node
## The match's numbers for the results screen (AAA phase 6): for each player, the stars they found and lost, the most
## they held at once, the players they put down, their damage and headshots (kills and deaths are on the fighters).
## It only listens: to each fighter's hurt and went_down signals, and to their star count each physics frame (a rise
## is a star found, a fall is stars dropped), so the game's own code doesn't change for it.

var game: Node
var shop_moves := 0
var _s := {}         # fighter -> {found, lost, peak, downs, damage, heads}
var _last := {}      # fighter -> stars last frame

func setup(g: Node) -> void:
	game = g
	for f in game.fighters:
		_s[f] = {"found": 0, "lost": 0, "peak": 0, "downs": 0, "damage": 0, "heads": 0}
		_last[f] = int(f.stars)
		f.hurt.connect(_on_hurt)
		f.went_down.connect(_on_down)
	game.shop_moved.connect(func(_i: int): shop_moves += 1)

func of(f: Node) -> Dictionary:
	return _s.get(f, {"found": 0, "lost": 0, "peak": 0, "downs": 0, "damage": 0, "heads": 0})

func _on_hurt(dmg: int, src: Node, head: bool) -> void:
	if src and _s.has(src):
		_s[src].damage += dmg
		if head:
			_s[src].heads += 1

func _on_down(src: Node) -> void:
	if src and _s.has(src):
		_s[src].downs += 1

func _physics_process(_dt: float) -> void:
	if game == null or game.state != "fight":
		return
	var king: Node = game.get("king")
	for f in _s:
		if king:   # King of the Hill: the longest reign (seconds) and crowns knocked off, for the awards
			_s[f].reign = int(king.reign_best.get(f, 0.0) if king.holder != f else maxf(float(king.reign_best.get(f, 0.0)), float(king._reign_t)))
			_s[f].knocks = int(king.knocks.get(f, 0))
		var now: int = f.stars
		var was: int = _last[f]
		if now > was:
			_s[f].found += now - was
		elif now < was:
			_s[f].lost += was - now
		_s[f].peak = maxi(int(_s[f].peak), now)
		_last[f] = now

## the best at something: [fighter, value], or [] if nobody did any of it
func best(key: String) -> Array:
	var who: Node = null
	var top := 0
	for f in _s:
		var v: int = int(_s[f][key]) if key in _s[f] else int(f.get(key))
		if v > top:
			top = v
			who = f
	return [who, top] if who else []
