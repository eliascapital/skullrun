extends Node2D
## William the DJ's sound waves: rings of sound that burst up out of the
## ground (its position is the top of the ground). `hurts` = his Sound Wave ability:
## it beats any enemy a stomp or slam beats when it bursts.
## Without it, it's only for show (the shockwaves of William's ground slam).

const LIFE := 0.55
const HIT := Vector2(26.0, 64.0)  # half-width, height of the burst that hurts

var hurts := false
var level: Node
var delay := 0.0  # seconds before it bursts (waves march out one after another)
var size := 1.0
var _age := 0.0
var _hit := false


func _ready() -> void:
	z_index = 4
	visible = delay <= 0.0


func _physics_process(delta: float) -> void:
	if delay > 0.0:
		delay -= delta
		if delay <= 0.0:
			visible = true
			if hurts:
				Sfx.play("boom", 2.2)
		return
	_age += delta
	queue_redraw()
	if hurts and not _hit and _age > 0.05 and level != null and level.has_method("mobs"):
		_hit = true
		for o in level.mobs():
			if not o.has_method("slam_hit"):
				continue
			var d: Vector2 = (o as Node2D).global_position - global_position
			if absf(d.x) < HIT.x + 14.0 and d.y < 10.0 and d.y > -HIT.y - 14.0:
				o.slam_hit()
	if _age > LIFE:
		queue_free()


func _draw() -> void:
	if delay > 0.0:
		return
	var k := _age / LIFE
	var a := 1.0 - k
	var cyan := Color("39e6ff")
	var pink := Color("ff4fd8")
	# rings rising up out of the ground, wider as they go
	for i in 3:
		var t := clampf(k * 1.4 - i * 0.18, 0.0, 1.0)
		if t <= 0.0:
			continue
		var w := (10.0 + t * 18.0) * size
		var y := -t * 54.0 * size
		var col := Color(cyan if i % 2 == 0 else pink, (1.0 - t) * a)
		draw_arc(Vector2(0, y), w, PI + 0.35, TAU - 0.35, 12, col, 3.0, true)
	# a crack and a puff of dust where it came out
	draw_line(Vector2(-12, 0) * size, Vector2(12, 0) * size, Color(0.1, 0.05, 0.15, 0.7 * a), 3.0)
	for i in 4:
		var s := (i - 1.5) * 8.0 * size
		draw_rect(Rect2(Vector2(s - 2.0, -4.0 - k * 14.0 * absf(s) / 12.0), Vector2(4, 4)), Color(0.85, 0.8, 0.9, a))
