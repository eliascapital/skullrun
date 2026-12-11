extends Area2D
## A sticky spider web (`x` in a level, or where one of King Goliath's web
## shots lands). Touching it sticks the skull in the web: it moves at a quarter
## of its speed, jumps lower and can't dash (player.gd `web()`), until a moment
## after it gets out. Webs in a level stay; webs King Goliath shoots melt away
## after `life` seconds.

const STICK := 0.35  # how long the skull stays slow after it leaves the web

var size := Vector2(32, 32)  # the web's box, from its top-left corner (position)
var life := 0.0  # seconds left (0 = it stays for good)
var _left := 0.0
var _t := 0.0
var _seed := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size - Vector2(4, 4)
	shape.shape = rect
	shape.position = size * 0.5
	add_child(shape)
	_left = life
	_seed = fmod(position.x * 0.37 + position.y * 0.11, 7.0)
	z_index = 2


func _physics_process(delta: float) -> void:
	_t += delta
	if life > 0.0:
		_left -= delta
		if _left <= 0.0:
			queue_free()
			return
		queue_redraw()
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and not body.dead and body.has_method("web"):
			if not body.is_webbed():
				Sfx.play("bounce", 0.5)
			body.web(STICK)


func _draw() -> void:
	var a := 1.0
	if life > 0.0:
		a = clampf(_left / 0.8, 0.0, 1.0)  # melts away at the end
		var k := clampf((life - _left) / 0.15, 0.0, 1.0)  # and splats open at the start
		draw_set_transform(size * 0.5 * (1.0 - k), 0.0, Vector2(k, k))
	draw_web(self, Rect2(Vector2.ZERO, size), _seed, a)
	draw_set_transform(Vector2.ZERO)


## A round spider web filling `box`: strands from the middle out to the
## corners and sides, with sagging rings between them. Also used by the
## editor and the website.
static func draw_web(ci: CanvasItem, box: Rect2, seed: float = 0.0, a: float = 1.0) -> void:
	var c := box.get_center() + Vector2(sin(seed) * 2.0, cos(seed * 1.3) * 2.0)
	var silk := Color(0.94, 0.94, 1.0, 0.8 * a)
	var faint := Color(0.94, 0.94, 1.0, 0.45 * a)
	ci.draw_rect(box, Color(0.85, 0.85, 1.0, 0.07 * a))
	var spokes: Array[Vector2] = []
	for i in 8:
		var ang := i * TAU / 8.0 + seed * 0.1
		var d := Vector2(cos(ang), sin(ang))
		# to the edge of the box
		var tx := INF if is_zero_approx(d.x) else ((box.end.x if d.x > 0.0 else box.position.x) - c.x) / d.x
		var ty := INF if is_zero_approx(d.y) else ((box.end.y if d.y > 0.0 else box.position.y) - c.y) / d.y
		var end := c + d * minf(tx, ty)
		spokes.append(end)
		ci.draw_line(c, end, silk, 1.2)
	for ring in [0.3, 0.55, 0.8]:
		var pts := PackedVector2Array()
		for i in 9:
			var e: Vector2 = spokes[i % 8]
			pts.append(c.lerp(e, ring))
		ci.draw_polyline(pts, faint, 1.0)
	ci.draw_circle(c, 2.0, silk)
