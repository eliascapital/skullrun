extends RefCounted
## Calvin the Comic's PIXEL STUDIO (scripts/ui/pixel_studio.gd): the player
## repaints the blocks, enemies and things of the game as pixel art. Each
## painting is a small PNG in DIR, one per map character. While the skull wears
## Calvin, levels draw the paintings instead of the game's own drawings
## (`level._apply_paintings`, `TileChunk.paint`).

const Icons = preload("res://scripts/ui/editor_icons.gd")

const DIR := "user://calvin_art/"
const SKIN := "team_calvin"
## The most pixels a painting has on its longest side (bigger things get
## chunkier pixels).
const MAX_PIXELS := 48
## Map characters that can't be painted: the start, the chase markers, signs,
## portals other than the first, invisible blocks, gravity zones, vanishing
## blocks and hidden magma (it looks like ground, so it uses the ground's).
## Red and blue blocks are left out too (switch_blocks.gd draws them).
const SKIP := "PYZbcdefgh*:?m1{}"
## Enemies that turn up during a level (hatched, zombified, THE HORDE...):
## script file name -> the map character whose painting they wear.
const KIND_CHAR := {
	"skeleton": "S", "skeleton_guard": "D", "ghost": "G", "bat": "B", "spider": "s", "wraith": "R",
	"witch": "Q", "snake": "N", "olive": "U", "troll": "t", "horse_rider": "k", "zombie": "z",
	"gremlin": "i", "spider_egg": "0", "black_widow": "y", "skull_spitter": "T", "cog": "l",
}

static var _cache := {}


## True while the skull wears Calvin the Comic.
static func active() -> bool:
	return str(Game.current_skin().get("id", "")) == SKIN


## Every map character the studio offers, in tabs: [tab name, [[char, name], ...]].
static func tabs() -> Array:
	var out: Array = []
	for tab in Icons.TABS:
		var items: Array = []
		for item in tab[1]:
			if not SKIP.contains(item[0]):
				items.append([item[0], item[1]])
		if not items.is_empty():
			out.append([tab[0], items])
	return out


static func file(ch: String) -> String:
	return DIR + "c%d.png" % ch.unicode_at(0)


static func has_art(ch: String) -> bool:
	return _cache.has(ch) or FileAccess.file_exists(file(ch))


## How big a painting of `ch` is in pixels, and how many game pixels each one covers.
static func grid_size(ch: String) -> Vector2i:
	var b := Icons.bounds(ch)
	var s := pixel_scale(ch)
	return Vector2i(ceili(b.size.x / s), ceili(b.size.y / s))


static func pixel_scale(ch: String) -> float:
	var b := Icons.bounds(ch)
	return maxf(2.0, ceilf(maxf(b.size.x, b.size.y) / MAX_PIXELS))


## The painting of `ch` (null if there's none).
static func texture(ch: String) -> Texture2D:
	if _cache.has(ch):
		return _cache[ch]
	if not FileAccess.file_exists(file(ch)):
		return null
	var img := Image.new()
	if img.load(file(ch)) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_cache[ch] = tex
	return tex


static func image(ch: String) -> Image:
	var tex := texture(ch)
	return tex.get_image() if tex else null


static func save(ch: String, img: Image) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	img.save_png(file(ch))
	_cache[ch] = ImageTexture.create_from_image(img)


## Back to the game's own drawing.
static func clear(ch: String) -> void:
	_cache.erase(ch)
	if FileAccess.file_exists(file(ch)):
		DirAccess.remove_absolute(file(ch))


## Every map character that has a painting.
static func painted() -> Array:
	var out: Array = []
	for tab in tabs():
		for item in tab[1]:
			if has_art(item[0]):
				out.append(item[0])
	return out


## A painting stuck on an object in a level, standing in for its own drawing
## (`run` > 1 = a row of cells, like spikes or lava).
class Sticker extends Node2D:
	var tex: Texture2D
	var rect := Rect2()
	var run := 1
	var _start_dir := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = 1
		_start_dir = _dir()
		set_process(_start_dir != 0.0)

	## Which way the thing faces (0 = it doesn't say).
	func _dir() -> float:
		for prop in ["dir", "facing", "direction"]:
			var v = get_parent().get(prop)
			if v is float or v is int:
				return signf(float(v))
		return 0.0

	func _process(_delta: float) -> void:
		var d := _dir()
		scale.x = -1.0 if d != 0.0 and d != _start_dir else 1.0

	func _draw() -> void:
		for i in run:
			draw_texture_rect(tex, Rect2(rect.position + Vector2(i * 32.0, 0.0), rect.size), false)
