extends Node
## Background music (elias's tracks in assets/music/). The base track plays on the
## menus and in levels; a boss with its own track gets it while its boss bar shows.
## Tracks cross-fade, and each one carries on from where it stopped.
## Turned off with MUSIC: OFF in the pause menu (Game.music_on, saved in [settings]).
## On the website the browser plays the music instead (website/play/music.js, MP3s made
## by website/web_music.py): Godot's web export (no threads) mixes sound on the game's
## own thread, so every slow frame, in the shop or in a level, made the music stutter.

const DIR := "res://assets/music/"
const BASE := "base"
## Boss bar name (start of it) -> track. A new boss track goes here.
const BOSS_TRACKS := {
	"MORTIS THE LICH": "mortis",
	"ALETHEA THE HAPPY CLOWN": "alethea",
	"JETT THE SCARECROW": "jett",
}
const VOLUME_DB := -9.0
const SILENT_DB := -60.0
const FADE := 0.8  # seconds to fade one track out and the next in

var _players: Array[AudioStreamPlayer] = []
var _active := 0  # index in _players of the track fading in / playing
var _track := ""
var _streams := {}
var _resume := {}  # track -> seconds to carry on from
var _web := false  # the website's music.js plays the music
var _web_sent := "-"  # what music.js was last told to play


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps playing on the pause menu
	if OS.has_feature("web"):
		_web = bool(JavaScriptBridge.eval("typeof window.skullMusic === 'object'", true))
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT_DB
		# Stream, never "sample": on the website Godot's default (sample) unpacks a whole
		# track into the browser's memory (~70 MB each, more with every boss track),
		# which crashed Chrome ("Aw, Snap!") on smaller computers and phones.
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(p)
		_players.append(p)


func _process(delta: float) -> void:
	if _web:
		var track := wanted_track() if Game.music_on else ""
		if track != _web_sent:
			_web_sent = track
			JavaScriptBridge.eval("skullMusic.want('%s', %f)" % [track.c_escape(), db_to_linear(VOLUME_DB)], true)
		return
	var want := wanted_track()
	if want != _track:
		_switch(want)
	var step := delta * (VOLUME_DB - SILENT_DB) / FADE
	for i in _players.size():
		var p := _players[i]
		var target := VOLUME_DB if i == _active and _track != "" and Game.music_on else SILENT_DB
		p.volume_db = move_toward(p.volume_db, target, step)
		if i != _active and p.playing and p.volume_db <= SILENT_DB:
			p.stop()


## The track that should be playing now.
func wanted_track() -> String:
	if Game.banned:
		return ""
	var scene := get_tree().current_scene
	if scene and scene.has_method("boss_fight_on") and scene.boss_fight_on():
		var bar: String = scene.hud.boss_bar_name()
		for boss in BOSS_TRACKS:
			if bar.begins_with(boss):
				return BOSS_TRACKS[boss]
	return BASE


func _switch(track: String) -> void:
	var old := _players[_active]
	if _track != "" and old.playing:
		_resume[_track] = old.get_playback_position()
	_track = track
	_active = 1 - _active
	if track == "":
		return
	var p := _players[_active]
	p.stream = _stream(track)
	if p.stream == null:
		return
	p.volume_db = SILENT_DB
	p.play(_resume.get(track, 0.0))


func _stream(track: String) -> AudioStream:
	if not _streams.has(track):
		var s := load(DIR + track + ".ogg") as AudioStreamOggVorbis
		if s:
			s.loop = true
		_streams[track] = s
	return _streams[track]
