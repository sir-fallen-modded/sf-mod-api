extends Node
## Core's stand-in for SFUncappedFps when the Uncapped FPS mod is off. Core's
## player, level and book extensions ask it things; this answers "60, as
## shipped". Keep the members in step with mods/uncapped_fps's uncapped_fps.gd.


## Is sub-tick running (a frame rate above 60)?
func active() -> bool:
	return false


## Engine ticks per 60 Hz tick (1 = the game's own 60 ticks a second).
func slices() -> int:
	return 1


## slices() while active(), else 1: what per-tick counts and amounts divide by.
func tick_mult() -> int:
	return 1


## How many drawn frames level_base waits between run saves (60 at the game's 60 FPS).
func render_save_threshold() -> int:
	return 60
