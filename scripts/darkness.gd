extends CanvasLayer
## The Shadow Realm's darkness (a theme with "dark": true). A layer of black
## over the level (under the HUD) with holes of light: a small one round the
## skull (about 2 tiles clear, gone by 5), and one round every glowing thing
## on screen. Anything in the level with a `light()` method that returns
## Vector3(world x, world y, radius) glows (lamps, lanterns, gems, portals,
## shades' eyes, the Phantom Rider's saber). A radius of 0 = no light.
##
## A boss can lift the dark a little for its fight (`lift`, 0 = full dark).

const MAX_LIGHTS := 32
const SKULL_LIGHT := 150.0  # px: clear to about 45% of this, black at the edge
const DARK := Color(0.025, 0.0, 0.05, 0.965)

const SHADER := """
shader_type canvas_item;
uniform vec2 view_size = vec2(960.0, 540.0);
uniform vec3 lights[32];
uniform int light_count = 0;
uniform vec4 dark : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void fragment() {
	vec2 p = UV * view_size;
	float lit = 0.0;
	for (int i = 0; i < 32; i++) {
		if (i >= light_count) { break; }
		vec3 l = lights[i];
		float d = distance(p, l.xy);
		lit = max(lit, 1.0 - smoothstep(l.z * 0.42, l.z, d));
	}
	COLOR = vec4(dark.rgb, dark.a * (1.0 - lit));
}
"""

var level: Node2D
var lift := 0.0  # 0 = full darkness, 1 = gone
var _lift := 0.0
var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = 5  # over the level, under the touch buttons (9) and the HUD (10)
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_rect.material = _mat
	add_child(_rect)


func _process(delta: float) -> void:
	if level == null or level.player == null:
		return
	_lift = move_toward(_lift, lift, delta * 0.8)
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	var xf: Transform2D = vp.get_canvas_transform()
	var zoom := xf.get_scale().x
	var lights := PackedVector3Array()
	var p: Node2D = level.player
	var pc: Vector2 = xf * (p.global_position + Vector2(0, -4))
	lights.append(Vector3(pc.x, pc.y, SKULL_LIGHT * zoom))
	var view := Rect2(Vector2.ZERO, size)
	for o in level.objects.get_children():
		if lights.size() >= MAX_LIGHTS:
			break
		if not (o.has_method("light") or o.has_method("lights")) or not (o as CanvasItem).is_visible_in_tree():
			continue
		# `lights()` = several lights from one thing (the Whispering Willow's roots, pits and sap)
		var ls: Array = o.lights() if o.has_method("lights") else []
		if o.has_method("light"):
			ls.push_front(o.light())
		for l: Vector3 in ls:
			if l.z <= 0.0 or lights.size() >= MAX_LIGHTS:
				continue
			var c: Vector2 = xf * Vector2(l.x, l.y)
			var r := l.z * zoom
			if view.grow(r).has_point(c):
				lights.append(Vector3(c.x, c.y, r))
	var pad := lights.size()
	lights.resize(MAX_LIGHTS)
	_mat.set_shader_parameter("view_size", size)
	_mat.set_shader_parameter("lights", lights)
	_mat.set_shader_parameter("light_count", pad)
	var d := DARK
	d.a = DARK.a * (1.0 - _lift)
	_mat.set_shader_parameter("dark", d)
