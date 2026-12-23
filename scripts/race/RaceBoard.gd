class_name RaceBoard
extends StaticBody3D

## A board by a track that [E] works: it asks its track what to say and do.

var prompt: Callable
var act: Callable

func interact_prompt() -> String:
	return String(prompt.call())

func interact(player: Node) -> String:
	return String(act.call(player))
