class_name Frontier
extends RefCounted

## What the newer places are and where: the ground each wants (Groundwork
## finds the exact spot), kept apart from World so the list is one page.


const ISLES: Array[Dictionary] = [
	# Places to come across.
	{"name": "Abandoned Mine Camp", "kind": "site", "around": Vector2(545, -330), "within": 110.0, "radius": 22.0, "spur": true},
	{"name": "Redsand Oasis", "kind": "pool", "around": Vector2(-745, 500), "within": 130.0, "radius": 34.0, "pool": 17.0, "depth": 1.6, "spur": true},
	{"name": "Ranger Station", "kind": "site", "around": Vector2(-200, -1900), "within": 110.0, "radius": 18.0, "spur": true},
	{"name": "Buried Caravan", "kind": "site", "around": Vector2(1660, 330), "within": 110.0, "radius": 16.0},
	{"name": "Summit Shrine", "kind": "site", "around": Vector2(690, -720), "within": 130.0, "radius": 12.0, "high": true},
	{"name": "Smugglers' Dock", "kind": "site", "around": Vector2(-1040, -120), "within": 150.0, "radius": 12.0, "shore": true},
	{"name": "Star Crater Dig", "kind": "site", "around": Vector2(1080, 1100), "within": 90.0, "radius": 14.0},
	# Good wood, each behind its own trouble.
	{"name": "Raven's Table", "kind": "moat", "around": Vector2(-800, -760), "within": 170.0, "inner": 34.0, "channel": 24.0,
		"depth": 11.0, "bank": 0.25, "spur": true},
	{"name": "Beaver Eyot", "kind": "moat", "around": Vector2(620, 320), "within": 160.0, "inner": 30.0, "channel": 24.0,
		"depth": 2.3, "bank": 0.4, "water": true, "feed": 60.0, "spur": true},
	{"name": "Old Root Island", "kind": "moat", "around": Vector2(-800, -170), "within": 150.0, "inner": 28.0, "channel": 54.0,
		"depth": 3.2, "bank": 0.2, "water": true, "spur": true},
	{"name": "Cinder Ledge", "kind": "site", "around": Vector2(625, -585), "within": 90.0, "radius": 24.0, "high": true},
	{"name": "The Needle's Eye", "kind": "wall", "around": Vector2(-940, 480), "within": 170.0, "inner": 32.0, "channel": 24.0,
		"height": 20.0, "spur": true},
	# The old south road, and its bridge down in the river.
	{"name": "Collapsed Bridge", "kind": "abutments", "over": Vector2(60, 559), "across": Vector2(0.962, -0.272), "half": 24.0},
	# Race tracks.
	{"name": "Redsand Raceway", "kind": "track", "race": true, "loop": true, "points": [Vector2(-330, 384), Vector2(-250, 380), Vector2(-206, 430),
		Vector2(-222, 510), Vector2(-280, 560), Vector2(-360, 575), Vector2(-440, 565), Vector2(-520, 580), Vector2(-556, 525),
		Vector2(-505, 480), Vector2(-430, 490), Vector2(-385, 440)]},
	{"name": "Frostreach Ice Run", "kind": "track", "style": "ice", "race": true, "loop": true, "points": [Vector2(84, -1890), Vector2(110, -1970), Vector2(180, -2005),
		Vector2(255, -1965), Vector2(285, -1880), Vector2(240, -1810), Vector2(275, -1730), Vector2(240, -1640), Vector2(160, -1640),
		Vector2(140, -1720), Vector2(100, -1800)]},
	{"name": "Greenwood Sprint", "kind": "track", "race": true, "points": [Vector2(470, 610), Vector2(400, 690), Vector2(310, 750), Vector2(270, 850),
		Vector2(340, 930), Vector2(450, 900), Vector2(560, 860), Vector2(650, 770), Vector2(760, 720), Vector2(850, 650)]},
	{"name": "Spine Hillclimb", "kind": "climb", "race": true, "style": "track", "route": [Vector2(560, -90), Vector2(520, -160), Vector2(640, -260), Vector2(800, -390)]},
	{"name": "Rockfall Road", "kind": "climb", "style": "dirt", "from": "Abandoned Mine Camp", "route": [Vector2(560, -480)], "to": "Cinder Ledge"},
	# The old south road, up to its bridge from both sides, and the ways in.
	{"name": "South Road West", "kind": "link", "to": "Collapsed Bridge West"},
	{"name": "Raceway Lane", "kind": "link", "to": "Redsand Raceway"},
	{"name": "Ice Run Lane", "kind": "link", "to": "Frostreach Ice Run",
		"via": [Vector2(20, -2090), Vector2(62, -2055), Vector2(105, -2015)]},
	{"name": "Sprint Lane", "kind": "link", "to": "Greenwood Sprint"},
	{"name": "Sprint Far Lane", "kind": "link", "to": "Greenwood Sprint", "last": true},
	{"name": "Hillclimb Lane", "kind": "link", "to": "Spine Hillclimb"},
	{"name": "South Road East", "kind": "climb", "style": "dirt", "from": "Collapsed Bridge East", "route": [Vector2(250, 600), Vector2(460, 600)]},
]
