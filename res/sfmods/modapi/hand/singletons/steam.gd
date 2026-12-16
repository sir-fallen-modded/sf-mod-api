extends "res://singletons/steam.gd"
## Mod API's extension of GlobalSteam (written by hand; the fork's steam.gd was a
## stub, so there is nothing to convert).
##
## Chain at runtime:  SFBoot gate (outermost, blocks Steam writes)  ->  this  ->  game steam.gd
##
## steam.gd has a class_name, so the loader compiles this BEFORE anything takes
## over its path, and generates the gate on top of it. The gate leaves the two
## upload methods below to this script ("delegated"): they must never call
## super for a board no mod claims, because super is the game's Steam upload.
##
## Boards a mod claims (ModAPI.register_board_provider) never reach Steam: the
## level editor's shared levels keep their leaderboards on the Pi. Any other
## board whose name starts with "custom" (a level made with a mod) is answered
## empty here, because the game's find_leaderboard() would otherwise *create*
## a board with that name on Steam (findOrCreateLeaderboard).
##
## Signatures must match the game's exactly (GDScript refuses an override that
## doesn't); these are 3.000.007's.

func _sf_provider(board) -> Object:
	return ModAPI.board_provider(str(board))


func _sf_modded_board(board) -> bool:
	return str(board).begins_with("custom")


func find_leaderboard(handle):
	var p = _sf_provider(handle)
	if p != null or _sf_modded_board(handle):
		level_id_board = str(handle)
		(func(): leaderboard_found.emit(true)).call_deferred()
		return
	super(handle)


func request_board(board_name: String) -> void :
	var p = _sf_provider(board_name)
	if p != null:
		p.request_board(board_name)
		return
	if _sf_modded_board(board_name):
		(func(): board_result.emit(board_name, [])).call_deferred()
		return
	super(board_name)


func download_leaderboard(from = 0, to = 10000, board: = ""):
	var b := str(board) if str(board) != "" else str(level_id_board)
	var p = _sf_provider(b)
	if p != null:
		p.download(b)
		return
	if _sf_modded_board(b):
		(func(): received_results.emit([])).call_deferred()
		return
	super(from, to, board)


func upload_leaderboard_score(score) -> void :
	var p = _sf_provider(level_id_board)
	if p != null:
		p.upload(str(level_id_board), int(score))
		return
	Engine.get_meta("sfboot").blocked("upload_leaderboard_score", [score])   # never the game's upload


func upload_chained_score(board_name: String, ms: int, details: PackedInt32Array) -> void :
	var p = _sf_provider(board_name)
	if p != null:
		p.upload(board_name, int(ms))
		return
	Engine.get_meta("sfboot").blocked("upload_chained_score", [board_name, ms, details])   # never the game's upload
