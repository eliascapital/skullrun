extends RefCounted
## Reads a level text file (see levels/README.md for the format) and turns
## it into a grid of characters plus some settings.

const LevelPack = preload("res://scripts/level_pack.gd")

const MIN_HEIGHT := 20  # levels shorter than this get empty sky added on top

## Map characters that are a boss (a level with one is a boss level, for
## ACHIEVEMENTS). Add a new boss here too. `r` is the Reaper's fight.
const BOSS_CHARS := "KLAOunjp(_`\\$☾☠❄"
const REAPER_FIGHT := "r"

const KNOWN_CHARS := ".#-X^v~IoPECGBSMVJKLWRHTFYZabcdefgh:mQ<>DANU%t!Or&k?=qu*+[]z@inswjxy0123456789/{}l|p\"()'_,`\\$☾☠✦❄ "


static func list_level_files(dir: String = Config.LEVELS_DIR) -> PackedStringArray:
	var packed := LevelPack.level_paths(dir)
	if not packed.is_empty():
		return packed
	var files := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		# In exported games files can show up with a ".remap" suffix.
		var name := f.trim_suffix(".remap")
		if name.begins_with("level_") and name.ends_with(".txt") and not files.has(name):
			files.append(name)
	# by number, so level_100 comes after level_99 (not before level_11)
	var sorted: Array = Array(files)
	sorted.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	var paths := PackedStringArray()
	for f in sorted:
		paths.append(dir.path_join(f))
	return paths


## A level file's text (some levels are packed into the game: scripts/level_pack.gd).
static func read_text(path: String) -> String:
	var packed := LevelPack.text_of(path)
	return packed if not packed.is_empty() else FileAccess.get_file_as_string(path)


## Reads the settings at the top of the file (fast, for the level menu), and
## looks through the map for a boss: "boss" / "reaper" are true if there is one.
static func read_header(path: String) -> Dictionary:
	var info := {"name": path.get_file().get_basename(), "theme": Config.DEFAULT_THEME}
	var text := read_text(path)
	var in_map := false
	var bosses := BOSS_CHARS + LevelPack.boss_chars()
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if in_map:
			if line.begins_with(";"):
				continue
			for ch in bosses:
				if line.contains(ch):
					info["boss"] = true
			if line.contains(REAPER_FIGHT):
				info["reaper"] = true
		elif line == "---":
			in_map = true
		else:
			_parse_header_line(line, info)
	return info


static func load_level(path: String) -> Dictionary:
	var data := {
		"name": path.get_file().get_basename(),
		"theme": Config.DEFAULT_THEME,
		"abilities": "jump double dash wall slam",
		"banner": "",
		"signs": {},
		"grid": [],
		"width": 0,
		"height": 0,
	}
	var text := read_text(path)
	if text.is_empty():
		push_error("Could not read level file: " + path)
		return data

	var lines := text.replace("\r", "").split("\n")
	var i := 0
	# --- header -------------------------------------------------------
	while i < lines.size():
		var line := lines[i].strip_edges()
		i += 1
		if line == "---":
			break
		_parse_header_line(line, data)

	# --- map blocks (separated by blank lines, placed left to right) ---
	var blocks: Array = []
	var current: Array = []
	while i < lines.size():
		var row := lines[i].strip_edges(false, true)
		i += 1
		if row.is_empty():
			if not current.is_empty():
				blocks.append(current)
				current = []
			continue
		if row.begins_with(";"):  # comment line inside the map
			continue
		current.append(row)
	if not current.is_empty():
		blocks.append(current)

	var height := MIN_HEIGHT
	for b in blocks:
		height = maxi(height, b.size())

	var grid: Array = []
	for y in height:
		grid.append("")
	for b in blocks:
		var w := 0
		for row in b:
			w = maxi(w, row.length())
		var pad_top: int = height - b.size()
		for y in height:
			var row: String = ""
			if y >= pad_top:
				row = b[y - pad_top]
			row = row.replace(" ", ".").rpad(w, ".")
			grid[y] += row

	var width := 0
	for row in grid:
		width = maxi(width, row.length())
	for y in height:
		grid[y] = (grid[y] as String).rpad(width, ".")
		for c in grid[y]:
			if not KNOWN_CHARS.contains(c) and not LevelPack.chars().has(c):
				push_warning("%s: unknown map character '%s' (treated as empty)" % [path.get_file(), c])

	data["grid"] = grid
	data["width"] = width
	data["height"] = height
	return data


static func _parse_header_line(line: String, info: Dictionary) -> void:
	if line.is_empty() or line.begins_with(";") or not line.contains(":"):
		return
	var key := line.get_slice(":", 0).strip_edges().to_lower()
	var value := line.substr(line.find(":") + 1).strip_edges()
	if key.begins_with("sign") and key.length() == 5 and key[4].is_valid_int():
		if not info.has("signs"):
			info["signs"] = {}
		info["signs"][key[4]] = value.replace("\\n", "\n")
	elif key in ["name", "theme", "abilities", "banner", "guide"]:
		info[key] = value.replace("\\n", "\n")
	elif key == "guide_intro":
		info[key] = value.split("|", false)
	elif key in ["beat", "gravity"] and value.is_valid_float():
		info[key] = value.to_float()
	elif key == "s_time" and value.is_valid_float():
		info[key] = value.to_float()


## Writes a level back out as text (the level editor saves your levels with
## this). `info` holds name, theme, abilities, banner and signs; `grid` is the
## map, one String per row.
static func to_text(info: Dictionary, grid: Array) -> String:
	var lines := PackedStringArray()
	lines.append("name: " + _one_line(str(info.get("name", "My Level"))))
	lines.append("theme: " + str(info.get("theme", Config.DEFAULT_THEME)))
	lines.append("abilities: " + str(info.get("abilities", "jump double dash wall slam")))
	var banner := str(info.get("banner", ""))
	if banner.strip_edges() != "":
		lines.append("banner: " + _one_line(banner))
	var signs: Dictionary = info.get("signs", {})
	var nums := signs.keys()
	nums.sort()
	for n in nums:
		lines.append("sign%s: %s" % [n, _one_line(str(signs[n]))])
	if str(info.get("guide", "")) != "":
		lines.append("guide: " + str(info["guide"]))  # Griselda on the moon (Master Builder copies keep her)
	lines.append("---")
	for row in grid:
		lines.append(row)
	return "\n".join(lines) + "\n"


static func _one_line(text: String) -> String:
	return text.strip_edges().replace("\r", "").replace("\n", "\\n")
