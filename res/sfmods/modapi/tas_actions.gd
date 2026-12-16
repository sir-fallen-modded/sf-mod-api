extends RefCounted
## The TAS action ids, for the game scripts Mod API extends (the fork read them
## from TASInputRecord, a TAS Tools class). Same values as
## addons/tas/src/tas_input_record.gd's Actions; keep the two in step.

enum Actions {
	LEFT,
	RIGHT,
	DOWN,
	JUMP,
	PAUSE,
	ACTION,
	RESET_LEVEL,
	RESET_PLATFORMS,
}
