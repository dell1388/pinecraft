class_name Crew
extends RefCounted

## Whose is what in co-op. The purse is shared, but every piece belongs to one
## player: whoever cut it, or first took hold of it, wherever it lies and
## whatever a bin or a machine has done to it since. Others leave it alone until
## its owner gives them permission ([F6] at that player, or the journal); a
## locked truck is its owner's until they unlock it or leave. Asked on the host
## only, which is where everything is picked up, driven and sold.

## Somebody of this name, other than `p`, is in the game.
static func here(p: Player, who: String) -> Player:
	if who == "" or p == null or not p.is_inside_tree():
		return null
	for q in p.get_tree().get_nodes_in_group(&"players"):
		if q != p and q is Player and not q.is_queued_for_deletion() and (q as Player).known_as() == who:
			return q
	return null

## "", or why `p` must leave `item` alone.
static func may_take(p: Player, item: LooseItem) -> String:
	if p == null or item == null or (p.manager != null and p.manager.mirror):
		return ""
	var truck := item.carrier as Hauler
	if truck != null and is_instance_valid(truck):
		var shut := may_use(p, truck)
		if shut != "":
			return shut
	if item.claim == p.known_as():
		return ""
	var owner := here(p, item.claim)
	# Somebody who is not in the game cannot be asked, and an owner with hold of
	# the piece is glad of a hand with the other end.
	if owner == null or allows(item.claim, p.known_as()) or item.holders.has(owner):
		return ""
	return "that is %s's - they can let you with [F6] at you, or in their journal" % item.claim

## Has `owner` given `who` permission to take their pieces?
static func allows(owner: String, who: String) -> bool:
	return (Economy.lent.get(owner, []) as Array).has(who)

## Gives `who` permission to take `owner`'s pieces, or takes it back.
static func lend(owner: String, who: String, on: bool) -> void:
	if owner == "" or who == "" or owner == who:
		return
	var names: Array = (Economy.lent.get(owner, []) as Array).duplicate()
	names.erase(who)
	if on:
		names.append(who)
	Economy.lent[owner] = names

## "", or why `p` must leave this vehicle alone.
static func may_use(p: Player, v: Hauler) -> String:
	if p == null or v == null or (p.manager != null and p.manager.mirror):
		return ""
	var lead := v.lead()
	if not lead.locked or lead.locked_by == p.known_as() or here(p, lead.locked_by) == null:
		return ""
	return "%s has locked the %s" % [lead.locked_by, lead.display_name.to_lower()]

## Taking hold of a piece nobody has claimed makes it yours.
static func claim(p: Player, item: LooseItem) -> void:
	if p != null and item != null and item.claim == "" and item.owned:
		item.claim = p.known_as()

## What a name at the front of a line looks like: "Ann's", or "" when it says
## nothing new.
static func label(p: Player, item: LooseItem) -> String:
	if item.claim == "" or (p != null and item.claim == p.known_as()) or Net.mode == Net.Mode.OFFLINE:
		return ""
	return "%s's   ·   " % item.claim
