extends Node2D
## A LOCKED DOOR (`[`) and the door it leads to (`]`). The first `[` from the
## left goes with the first `]` from the left, and so on. Bring a key (key.gd)
## to the locked door and it opens... and so does its partner, wherever it is.
## The skull stops while the key turns in the lock and the door swings open,
## then goes through. From then on the two doors work like a pair of warp
## portals: walk into one and you come out of the other, both ways. Open doors stay open, even after
## the skull dies.

## Door pair colours (the gem over the arch and the swirl inside).
const PAIR_COLORS := [Color("ffd166"), Color("4ff0d0"), Color("ff8fd8"), Color("8cff5a")]
const HALF := Vector2(16.0, 26.0)  # the doorway (from the door's middle)
const OPEN_TIME := 0.5

## Set by the level.
var locked := true  # `[` has the padlock; `]` is the far end
var partner: Node2D
var player: Node2D
var level: Node
var color := Color("ffd166")

var is_open := false
var _open_k := 0.0
var _t := 0.0
var _cooldown := 0.0
var _was_inside := false
var _rattle := 0.0
var _rattle_wait := 0.0
var _waiting_for_key := false
var _pull := false  # the skull waits while its key opens this door, then goes in


func _ready() -> void:
	_t = fmod(position.x * 0.013, TAU)


func _physics_process(delta: float) -> void:
	_t += delta
	_cooldown -= delta
	_rattle = maxf(0.0, _rattle - delta * 3.0)
	_rattle_wait -= delta
	if is_open and _open_k < 1.0:
		_open_k = minf(1.0, _open_k + delta / OPEN_TIME)
		if _open_k >= 1.0:
			_was_inside = false  # standing in the doorway as it opens: in you go
			if _pull and player:
				_pull = false
				player.frozen = false
				_go_through()
				return
	queue_redraw()
	if player == null:
		return
	var inside := _player_inside()
	if not is_open:
		if inside and not _waiting_for_key:
			var key: Node2D = level.take_key() if locked and level else null
			if key:
				key.use_on(self)
				_waiting_for_key = true
				_pull = true
				player.frozen = true
			elif _rattle_wait <= 0.0:
				# locked! (or the far end, which only opens from the other side)
				_rattle = 1.0
				_rattle_wait = 0.9
				Sfx.play("click", 0.5)
	elif _open_k >= 1.0 and inside and not _was_inside and _cooldown <= 0.0:
		_go_through()
	_was_inside = inside


func _go_through() -> void:
	if partner == null or player.dead:
		return
	partner.arrive()
	player.warp_to(global_position + Vector2(0, -6), partner.global_position)
	Sfx.play("warp")


func _player_inside() -> bool:
	if player.dead or player.is_warping() or player.frozen:
		return false
	var d: Vector2 = player.global_position - (global_position + Vector2(0, -10))
	return absf(d.x) < HALF.x and absf(d.y) < HALF.y


## Where a key flies to (the padlock).
func lock_point() -> Vector2:
	return global_position + Vector2(0, -4)


## The key reached the padlock: this door and its partner open.
func unlock() -> void:
	_waiting_for_key = false
	open()
	if partner:
		partner.open()


func open() -> void:
	if is_open:
		return
	is_open = true
	Sfx.play("warp", 0.7)


## The skull is about to pop out of this door: don't send it straight back.
func arrive() -> void:
	_cooldown = 0.7


func _draw() -> void:
	draw_door(self, Vector2(0, 16), _t, _open_k, locked and not is_open, color, sin(_t * 50.0) * _rattle * 2.0)


## A stone arch with a wooden door, standing on the floor at `base`.
## `open_k` 0 = shut, 1 = swung open with the pair's swirl inside. Also used
## for the picture on the website.
static func draw_door(ci: CanvasItem, base: Vector2, t: float, open_k: float, padlock: bool, col: Color,
		shake: float = 0.0) -> void:
	var stone := Color("5a5f6e")
	var stone_dark := Color("343845")
	var wood := Color("7a4e2c")
	var wood_dark := Color("4a2e1a")
	var iron := Color("2a2a32")
	var top := base + Vector2(0, -56)
	# the arch: stones round a dark doorway
	var arch := PackedVector2Array()
	var hole := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		arch.append(base + Vector2(0, -38) + Vector2(cos(a) * 22.0, sin(a) * 22.0))
		hole.append(base + Vector2(0, -38) + Vector2(cos(a) * 15.0, sin(a) * 15.0))
	arch.append(base + Vector2(22, 0))
	arch.append(base + Vector2(-22, 0))
	hole.append(base + Vector2(15, 0))
	hole.append(base + Vector2(-15, 0))
	ci.draw_colored_polygon(arch, stone_dark)
	for i in 7:
		var a := PI + PI * (i + 0.5) / 7.0
		var p := base + Vector2(0, -38) + Vector2(cos(a) * 18.5, sin(a) * 18.5)
		ci.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), stone)
	for s in [-1.0, 1.0]:
		for k in 3:
			ci.draw_rect(Rect2(base + Vector2(s * 18.5 - 3.0, -34.0 + k * 11.0), Vector2(6, 9)), stone)
	ci.draw_colored_polygon(hole, Color("0c0a12"))
	# the gem over the arch says which doors go together
	var gem := top + Vector2(0, 0)
	ci.draw_colored_polygon(PackedVector2Array([gem + Vector2(0, -6), gem + Vector2(5, 0), gem + Vector2(0, 6),
		gem + Vector2(-5, 0)]), col)
	ci.draw_circle(gem, 9.0, Color(col, 0.18 + 0.1 * sin(t * 3.0)))
	# the swirl in the doorway once it's open
	if open_k > 0.0:
		var c := base + Vector2(0, -24)
		for i in 3:
			var r := (13.0 - i * 4.0) * open_k
			var start := -t * (3.0 + i) + i * 1.7
			ci.draw_arc(c, r, start, start + PI * 1.4, 16, col.lerp(Color.WHITE, i * 0.25), 3.0)
		ci.draw_circle(c, 4.0 * open_k, Color(col.lightened(0.5), 0.9))
		for i in 3:
			var f := fmod(t * 0.8 + i / 3.0, 1.0)
			ci.draw_rect(Rect2(c + Vector2((i - 1) * 6.0, 14.0 - f * 34.0) - Vector2(1, 1), Vector2(2, 2)),
				Color(col.lightened(0.4), 1.0 - f))
	# the door itself, swinging open (it gets narrower as it turns)
	var w := 30.0 * (1.0 - open_k * 0.85)
	if w > 1.0:
		var left := base.x - 15.0 + shake
		var door := PackedVector2Array()
		for i in 7:
			var a := PI + PI * i / 6.0
			door.append(Vector2(left + w * 0.5 + cos(a) * w * 0.5, base.y - 38.0 + sin(a) * 15.0))
		door.append(Vector2(left + w, base.y))
		door.append(Vector2(left, base.y))
		ci.draw_colored_polygon(door, wood_dark)
		var inner := PackedVector2Array()
		for p in door:
			inner.append(Vector2(left + w * 0.5 + (p.x - left - w * 0.5) * 0.86, minf(p.y + 1.5, base.y)))
		ci.draw_colored_polygon(inner, wood)
		# planks and iron bands
		for k in 2:
			var px := left + w * (k + 1) / 3.0
			ci.draw_line(Vector2(px, base.y - 50.0), Vector2(px, base.y), wood_dark, 1.5)
		for by in [-40.0, -12.0]:
			ci.draw_rect(Rect2(left, base.y + by, w, 4), iron)
			ci.draw_circle(Vector2(left + 3.0, base.y + by + 2.0), 1.5, Color("6a6a78"))
		if padlock and open_k <= 0.0:
			var pl := Vector2(base.x + shake, base.y - 20)
			ci.draw_arc(pl + Vector2(0, -6), 5.0, PI, TAU, 10, Color("c0c4d0"), 2.5)
			ci.draw_rect(Rect2(pl + Vector2(-7, -6), Vector2(14, 12)), Color("c99a2e"))
			ci.draw_rect(Rect2(pl + Vector2(-7, -6), Vector2(14, 3)), Color("ffd166"))
			ci.draw_circle(pl + Vector2(0, -0.5), 2.0, iron)
			ci.draw_rect(Rect2(pl + Vector2(-1, 0), Vector2(2, 4)), iron)
		elif open_k <= 0.0:
			# the far end: a little barred window and a ring handle, no lock
			var wn := Vector2(base.x + shake, base.y - 34)
			ci.draw_rect(Rect2(wn - Vector2(5, 4), Vector2(10, 8)), Color("0c0a12"))
			for k in 2:
				ci.draw_line(wn + Vector2(-2 + k * 4, -4), wn + Vector2(-2 + k * 4, 4), iron, 1.5)
			ci.draw_arc(Vector2(base.x + 8 + shake, base.y - 20), 3.0, 0, TAU, 8, iron, 1.5)
