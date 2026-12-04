extends Node2D
## The collab picture (`$` in a level): the LEFT half of a picture on a board,
## with the first half of a web address under it. A friend's game, Hallow
## Heads, has the right half and the rest of the address. Put the two halves
## together to find the page with the collab code. The board's right edge is
## the cut, right at the `$` cell's right edge, and it stands on the `$` cell's
## floor, behind the skull: put `$` at the right end of a landing, so the
## board fills the landing and fits on screen with the skull.

const PICTURE := preload("res://assets/collab_diamond_left.png")
const ADDRESS_HALF := "https://eliascapital.github"
const SCALE := 0.45  # the picture is 172 x 321 px
const T := 32.0

var _font: Font


func _ready() -> void:
	z_index = -1
	_font = ThemeDB.fallback_font


func _draw() -> void:
	var pic := Vector2(PICTURE.get_size()) * SCALE
	# the cut edge sits on the cell's right edge, so the board grows left
	var right := T * 0.5
	var text_size := 14
	var text_w := _font.get_string_size(ADDRESS_HALF, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var board_w := maxf(pic.x, text_w) + 14.0
	var board_h := pic.y + 42.0
	var top := T * 0.5 - board_h
	var board := Rect2(right - board_w, top, board_w, board_h)
	# wooden board, open on the right where the other half joins on
	draw_rect(board.grow_individual(4, 4, 0, 4), Color("4a2e16"))
	draw_rect(board, Color.WHITE)
	draw_texture_rect(PICTURE, Rect2(right - pic.x, top, pic.x, pic.y), false)
	draw_string(_font, Vector2(right - text_w - 4, top + pic.y + 27), ADDRESS_HALF,
		HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color("1a1a3a"))
	# a nail at each top corner of the half
	for nx in [board.position.x + 7.0, right - 7.0]:
		draw_circle(Vector2(nx, top + 7.0), 2.5, Color("6a6a72"))
