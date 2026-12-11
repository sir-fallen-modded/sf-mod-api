extends Node
## Leaderboards kept on this PC, for levels that mods add (SFCore.claim_local_boards).
## Steam's find_leaderboard() is find-OR-CREATE, so a modded level's board must
## never reach it: this answers them from user://sfmods_local_scores.json (in the
## modded save folder) instead. Your best time per board; your row carries your
## Steam id so the "this is you" highlight works.

const PATH := "user://sfmods_local_scores.json"

var prefixes: Array = []
var _scores := {}


func _ready() -> void:
	if FileAccess.file_exists(PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			_scores = d


func claims(board: String) -> bool:
	for p in prefixes:
		if board == p or board.begins_with(str(p) + "_"):
			return true
	return false


func request_board(board: String) -> void:
	var gs = get_node("/root/GlobalSteam")
	var rows := _rows(board)
	(func(): gs.board_result.emit(board, rows)).call_deferred()


func download(board: String) -> void:
	var gs = get_node("/root/GlobalSteam")
	var rows := _rows(board)
	(func(): gs.received_results.emit(rows)).call_deferred()


func upload(board: String, ms: int) -> void:
	var best := int(_scores.get(board, 0))
	if best == 0 or ms < best:
		_scores[board] = ms
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(_scores, "\t"))
			f.close()


func _rows(board: String) -> Array:
	if not _scores.has(board):
		return []
	var me := int(get_node("/root/GlobalSteam").get("logged_in_id"))
	return [{"score": int(_scores[board]), "steam_id": me, "details": [], "global_rank": 1}]
