class_name ThreeSteps
extends RefCounted

## Three Steps: a drawn country round three lakes, each lower than the last.
## The High Lake lies in the snow, 56 m up; it goes over the Top Falls to the
## Middle Lake, at 16 m beside home; and that over the Low Falls to the Low
## Lake, which is level with the sea and lets out through the bogs.
##
## The land itself is a file of heights, water levels and biomes that
## tools/maps/three_steps.py draws; this reads it, and holds the names, the
## roads and what stands where. World and Terrain use it the way they use
## Ostars: `sample`, `key`, `configure`, `region_at` and the tables.

const FILE := "res://data/maps/three_steps.bin"
const MAP_HALF := 3000.0
const CELL := 6.0
const SIDE := 1001
## Stands in the file for no standing water.
const NONE := -90.0

const HIGH_LAKE := 56.0
const MIDDLE_LAKE := 16.0

## The countries, in the order the file numbers them.
const REGIONS := [
	{"name": "Snowhead", "kind": Ostars.Kind.TUNDRA, "biome": Terrain.Biome.SNOW, "wood": 0.30,
		"mix": {"Spruce": 5.0, "Frostbark": 1.0}},
	{"name": "The Cold Shoulder", "kind": Ostars.Kind.TUNDRA, "biome": Terrain.Biome.SNOW, "wood": 0.20,
		"mix": {"Spruce": 4.0, "Frostbark": 1.0}},
	{"name": "Pineland", "kind": Ostars.Kind.OLDWOOD, "biome": Terrain.Biome.TAIGA, "wood": 0.90,
		"mix": {"Pine": 4.0, "Spruce": 2.0, "Redwood": 0.5, "Birch": 1.0}},
	{"name": "Fallwood", "kind": Ostars.Kind.FOREST, "biome": Terrain.Biome.TAIGA, "wood": 0.75,
		"mix": {"Pine": 3.0, "Spruce": 3.0, "Birch": 1.0}},
	{"name": "The Watchman", "kind": Ostars.Kind.CRAGS, "biome": Terrain.Biome.MOUNTAIN, "wood": 0.22,
		"mix": {"Pine": 3.0, "Spruce": 2.0, "Dead Snag": 1.0}},
	{"name": "Greywall", "kind": Ostars.Kind.CRAGS, "biome": Terrain.Biome.MOUNTAIN, "wood": 0.25,
		"mix": {"Pine": 3.0, "Spruce": 2.0, "Ironwood": 1.0}},
	{"name": "Redrock", "kind": Ostars.Kind.BADLANDS, "biome": Terrain.Biome.DESERT, "wood": 0.05,
		"mix": {"Desert Ironwood": 2.0, "Dead Snag": 1.0}},
	{"name": "Redrock Flats", "kind": Ostars.Kind.DUNES, "biome": Terrain.Biome.DESERT, "wood": 0.04,
		"mix": {"Desert Ironwood": 2.0, "Baobab": 1.0}},
	{"name": "Home", "kind": Ostars.Kind.MEADOW, "biome": Terrain.Biome.WOODLAND, "wood": 0.45,
		"mix": {"Oak": 3.0, "Birch": 2.0, "Maple": 2.5, "Pine": 1.5, "Cherry Blossom": 0.5}},
	{"name": "Westfold", "kind": Ostars.Kind.MEADOW, "biome": Terrain.Biome.WOODLAND, "wood": 0.50,
		"mix": {"Oak": 3.0, "Birch": 2.0, "Maple": 2.5, "Pine": 1.5, "Cherry Blossom": 0.5}},
	{"name": "Eastshore", "kind": Ostars.Kind.FOREST, "biome": Terrain.Biome.WOODLAND, "wood": 0.55,
		"mix": {"Oak": 3.0, "Maple": 3.0, "Birch": 2.0}},
	{"name": "The Bogs", "kind": Ostars.Kind.BOG, "biome": Terrain.Biome.SWAMP, "wood": 0.55,
		"mix": {"Bog Cypress": 3.0, "Willow": 3.0, "Dead Snag": 1.0}},
	{"name": "Low Bogs", "kind": Ostars.Kind.BOG, "biome": Terrain.Biome.SWAMP, "wood": 0.50,
		"mix": {"Bog Cypress": 4.0, "Willow": 2.0, "Dead Snag": 1.0}},
	{"name": "Ashmouth", "kind": Ostars.Kind.ASHLAND, "biome": Terrain.Biome.ASH, "wood": 0.14,
		"mix": {"Charred Snag": 4.0, "Emberbark": 0.4}},
	{"name": "Southbank", "kind": Ostars.Kind.FOREST, "biome": Terrain.Biome.WOODLAND, "wood": 0.60,
		"mix": {"Oak": 3.0, "Birch": 3.0, "Maple": 2.0, "Cherry Blossom": 0.5}},
]

## Rivers the terrain cuts itself, down at the sea's level: the outflow through
## the Bogs, and Beaver Arm. (The two with the falls on are in the file.)
const RIVERS := [
	{"name": "Bog River", "width": 10.0, "depth": 2.8, "fords": [],
		"path": [Vector2(-1150, 1450), Vector2(-1450, 1700), Vector2(-1700, 1950), Vector2(-2150, 1950), Vector2(-2480, 2080)]},
	{"name": "Beaver Arm", "width": 9.0, "depth": 2.6, "fords": [],
		"path": [Vector2(-1700, -900), Vector2(-1450, -500), Vector2(-1300, 0), Vector2(-1100, 300), Vector2(-1060, 560)]},
]

## The waterfalls, as three_steps.py prints them: the middle of the lip, which
## way the river runs over it, the water above and below, and half its width.
const FALLS := [
	{"name": "Top Falls", "at": Vector2(333.6, -1170.3), "flow": Vector2(-0.218, 0.976), "top": 55.2, "foot": 20.0, "half": 15.0},
	{"name": "Low Falls", "at": Vector2(329.7, 675.7), "flow": Vector2(-0.928, 0.373), "top": 15.2, "foot": 1.5, "half": 13.2},
]

const VOLCANO := {"name": "Ashmouth", "centre": Vector2(1200, 1950), "radius": 380.0,
	"peak": 206.0, "crater": 60.0, "depth": 52.0}

## The roads, each routed over the land between these points and bridged over
## the water in its way.
const ROADS := [
	# From the plot down to Armsmeet.
	[Vector2(0, 52), Vector2(-10, 120), Vector2(-60, 200)],
	# West along the lakes, round the Bogs and by Southbank to Ashmouth.
	[Vector2(-60, 200), Vector2(-350, 350), Vector2(-700, 420), Vector2(-1200, 520), Vector2(-1550, 850), Vector2(-1500, 1300), Vector2(-1250, 1700), Vector2(-700, 1700), Vector2(-420, 1900), Vector2(50, 2080), Vector2(550, 1850), Vector2(800, 1650)],
	# East over the Low River to Eastshore and Redrock.
	[Vector2(-60, 200), Vector2(150, 420), Vector2(420, 480), Vector2(800, 560), Vector2(1200, 650), Vector2(1450, 640), Vector2(1700, 520), Vector2(1860, 400), Vector2(2000, 350), Vector2(2130, 270), Vector2(2230, 160), Vector2(2310, 30)],
	# North through the pines to Northhead and Frostpan.
	[Vector2(-350, 350), Vector2(-350, -150), Vector2(-450, -600), Vector2(-500, -1050), Vector2(-650, -1500), Vector2(-560, -1850)],
	# Under the Top Falls, over the Watchman and down into the desert: two
	# roads until somebody mends the bridge between them.
	[Vector2(-450, -600), Vector2(-150, -850), Vector2(100, -985), Vector2(255, -968)],
	[Vector2(430, -980), Vector2(560, -1000), Vector2(820, -900), Vector2(1000, -790), Vector2(1200, -770), Vector2(1370, -720), Vector2(1450, -590), Vector2(1460, -380), Vector2(1520, -220), Vector2(1720, 100), Vector2(1800, 270), Vector2(1900, 385)],
	# Westfarm.
	[Vector2(-700, 420), Vector2(-960, 60), Vector2(-1290, 10), Vector2(-1560, 100), Vector2(-1800, 300), Vector2(-2300, 650)],
	# South from Eastshore to Ashmouth.
	[Vector2(800, 560), Vector2(700, 1000), Vector2(780, 1350), Vector2(800, 1650)],
	# Over the Middle Lake by Mill Isle, whose near bridge is down.
	[Vector2(150, -40), Vector2(280, -130), Vector2(450, -227)],
	[Vector2(700, -235), Vector2(1050, -130), Vector2(1500, -250)],
	# Over the Low Lake by Heron Isle, whose far bridge is down.
	[Vector2(150, 420), Vector2(150, 750), Vector2(-150, 850), Vector2(-500, 1040)],
	[Vector2(-560, 1310), Vector2(-450, 1420), Vector2(-420, 1900)],
]

## Tracks, and places the ground is made ready for (see Groundwork).
const WORKS := [
	{"name": "Lakeside Circuit", "kind": "track", "race": true, "loop": true, "style": "asphalt",
		"points": [Vector2(-402, 152), Vector2(-476, 207), Vector2(-597, 169), Vector2(-700, 172), Vector2(-777, 99), Vector2(-851, 11), Vector2(-787, -51), Vector2(-685, -53), Vector2(-593, -87), Vector2(-478, -29), Vector2(-465, 60)]},
	{"name": "Frostpan", "kind": "track", "race": true, "loop": true, "style": "ice",
		"points": [Vector2(-495, -2178), Vector2(-486, -2131), Vector2(-584, -2094), Vector2(-650, -2040), Vector2(-709, -2070), Vector2(-793, -2063), Vector2(-817, -2103), Vector2(-767, -2154), Vector2(-691, -2190), Vector2(-607, -2215), Vector2(-564, -2188)]},
	{"name": "Redrock Rally", "kind": "track", "race": true, "loop": true, "style": "track",
		"points": [Vector2(2262, 1027), Vector2(2281, 1220), Vector2(2159, 1300), Vector2(2072, 1191), Vector2(1964, 1188), Vector2(1897, 1051), Vector2(1930, 859), Vector2(2032, 709), Vector2(2159, 719), Vector2(2223, 828), Vector2(2299, 892)]},
	{"name": "Watchman Climb", "kind": "track", "race": true, "loop": false, "style": "track",
		"points": [Vector2(1250, -930), Vector2(1400, -1030), Vector2(1290, -1160), Vector2(1480, -1230), Vector2(1390, -1380), Vector2(1580, -1430), Vector2(1500, -1590), Vector2(1680, -1690)]},
	{"name": "Bogtrotter", "kind": "track", "race": true, "loop": true, "style": "dirt",
		"points": [Vector2(-1720, 1571), Vector2(-1735, 1662), Vector2(-1843, 1663), Vector2(-1959, 1633), Vector2(-2057, 1546), Vector2(-2021, 1451), Vector2(-2023, 1348), Vector2(-1913, 1328), Vector2(-1797, 1335), Vector2(-1749, 1441), Vector2(-1677, 1508)]},
	{"name": "Abandoned Mine Camp", "kind": "site", "around": Vector2(1330, -800), "within": 120.0, "radius": 22.0, "spur": true},
	{"name": "Redsand Oasis", "kind": "pool", "around": Vector2(2050, -120), "within": 130.0, "radius": 34.0, "pool": 17.0,
		"depth": 1.6},
	{"name": "Ranger Station", "kind": "site", "around": Vector2(-900, -1250), "within": 120.0, "radius": 18.0, "spur": true},
	{"name": "Buried Caravan", "kind": "site", "around": Vector2(2250, 560), "within": 120.0, "radius": 16.0},
	{"name": "Watchman's Shrine", "kind": "site", "around": Vector2(1800, -1300), "within": 200.0, "radius": 12.0, "high": true},
	{"name": "Cinder Dig", "kind": "site", "around": Vector2(1620, 1720), "within": 160.0, "radius": 14.0},
	{"name": "Southbank Landing", "kind": "site", "around": Vector2(-150, 2300), "within": 190.0, "radius": 12.0, "shore": true},
	# Good wood, each behind its own trouble.
	{"name": "Fallwood Table", "kind": "moat", "around": Vector2(-800, -800), "within": 230.0, "inner": 34.0, "channel": 24.0,
		"depth": 11.0, "bank": 0.25, "spur": true},
	{"name": "Otter Eyot", "kind": "moat", "around": Vector2(-1540, -230), "within": 210.0, "inner": 30.0, "channel": 24.0,
		"depth": 2.3, "bank": 0.4, "water": true, "feed": 60.0, "spur": true},
	{"name": "Bogroot Island", "kind": "moat", "around": Vector2(-1250, 1400), "within": 240.0, "inner": 28.0, "channel": 54.0,
		"depth": 3.2, "bank": 0.2, "water": true, "spur": true},
	{"name": "Ashen Shelf", "kind": "site", "around": Vector2(960, 1820), "within": 140.0, "radius": 24.0, "high": true, "spur": true},
	{"name": "The Red Eye", "kind": "wall", "around": Vector2(1750, 850), "within": 240.0, "inner": 32.0, "channel": 24.0,
		"height": 20.0, "spur": true},
	# Traders who pay over the odds, and things to come across.
	{"name": "Stilt Market", "kind": "site", "around": Vector2(-1434, 1080), "within": 120.0, "radius": 15.0, "spur": true},
	{"name": "Dry Wells", "kind": "site", "around": Vector2(1850, -80), "within": 170.0, "radius": 15.0, "spur": true},
	{"name": "Cold Shoulder Post", "kind": "site", "around": Vector2(-800, -1850), "within": 170.0, "radius": 15.0, "spur": true},
	{"name": "Watchman Lookout", "kind": "site", "around": Vector2(1000, -1150), "within": 170.0, "radius": 9.0, "high": true},
	{"name": "Greywall Lookout", "kind": "site", "around": Vector2(-1850, -500), "within": 200.0, "radius": 9.0, "high": true},
	{"name": "Pineland Camp", "kind": "site", "around": Vector2(-1300, -1250), "within": 200.0, "radius": 11.0},
	{"name": "Sandworn Ruins", "kind": "site", "around": Vector2(2350, 350), "within": 170.0, "radius": 11.0},
	{"name": "Low Falls Station", "kind": "site", "around": Vector2(420, 640), "within": 110.0, "radius": 13.0, "spur": true},
	# The towns (see Settlement).
	{"name": "Armsmeet", "kind": "site", "around": Vector2(-250, 480), "within": 130.0, "radius": 34.0, "spur": true},
	{"name": "Northhead", "kind": "site", "around": Vector2(-430, -1290), "within": 170.0, "radius": 32.0, "spur": true},
	{"name": "Eastshore", "kind": "site", "around": Vector2(1050, 720), "within": 170.0, "radius": 34.0, "spur": true},
	{"name": "Westfarm", "kind": "site", "around": Vector2(-1650, 40), "within": 190.0, "radius": 34.0, "spur": true},
	{"name": "Southbank", "kind": "site", "around": Vector2(-250, 2080), "within": 170.0, "radius": 32.0, "spur": true},
	# Broken bridges, each with a road up to it from both sides; and the short
	# steep way down beside the Low Falls.
	{"name": "Mill Isle Bridge", "kind": "abutments", "over": Vector2(580, -227), "across": Vector2(1, 0), "half": 56.0},
	{"name": "Top Falls Bridge", "kind": "abutments", "over": Vector2(342, -973), "across": Vector2(1, -0.07), "half": 24.0},
	{"name": "Heron Causeway", "kind": "abutments", "over": Vector2(-567, 1168), "across": Vector2(0, 1), "half": 72.0},
	{"name": "The Stairs", "kind": "track", "style": "dirt",
		"points": [Vector2(258, 464), Vector2(276, 560), Vector2(268, 640), Vector2(236, 692), Vector2(214, 750), Vector2(184, 802), Vector2(120, 826), Vector2(52, 790)]},
	{"name": "Mill Isle Lane West", "kind": "link", "to": "Mill Isle Bridge West"},
	{"name": "Mill Isle Lane East", "kind": "link", "to": "Mill Isle Bridge East"},
	{"name": "Top Falls Lane West", "kind": "link", "to": "Top Falls Bridge West"},
	{"name": "Top Falls Lane East", "kind": "link", "to": "Top Falls Bridge East"},
	{"name": "Heron Lane North", "kind": "link", "to": "Heron Causeway West"},
	{"name": "Heron Lane South", "kind": "link", "to": "Heron Causeway East"},
]

## What stands on those: which of FrontierPlace's looks each wears.
const LOOKS := {
	"Abandoned Mine Camp": FrontierPlace.Look.MINE_CAMP,
	"Redsand Oasis": FrontierPlace.Look.OASIS,
	"Ranger Station": FrontierPlace.Look.RANGER,
	"Buried Caravan": FrontierPlace.Look.CARAVAN,
	"Watchman's Shrine": FrontierPlace.Look.SHRINE,
	"Southbank Landing": FrontierPlace.Look.DOCK,
	"Cinder Dig": FrontierPlace.Look.DIG,
	"Fallwood Table": FrontierPlace.Look.RAVEN,
	"Otter Eyot": FrontierPlace.Look.BEAVER,
	"Bogroot Island": FrontierPlace.Look.ROOTS,
	"Ashen Shelf": FrontierPlace.Look.CINDER,
	"The Red Eye": FrontierPlace.Look.NEEDLE,
}

const GROVES := {
	"Fallwood Table": {"kinds": ["Redwood", "Ebony", "Cherry Blossom"], "quota": 14},
	"Otter Eyot": {"kinds": ["Cherry Blossom", "Ebony", "Maple"], "quota": 14},
	"Bogroot Island": {"kinds": ["Spirit Tree", "Spirit Tree", "Willow"], "quota": 12},
	"Ashen Shelf": {"kinds": ["Emberbark"], "quota": 9},
	"The Red Eye": {"kinds": ["Baobab", "Desert Ironwood", "Desert Ironwood"], "quota": 14},
}

## How much of each end of a broken bridge still stands, and what mends it.
const BROKEN := {
	"Mill Isle Bridge": {"stub": 44.0},
	"Top Falls Bridge": {"stub": 12.0},
	"Heron Causeway": {"stub": 60.0, "logs": true},
}

## Outposts: traders with what they pay extra for, and places to look into.
const POSTS := {
	"Stilt Market": {"kind": Outpost.Kind.TRADING_POST, "premium": {&"gem": 1.3, &"jewel": 1.5}},
	"Dry Wells": {"kind": Outpost.Kind.TRADING_POST, "premium": {&"lumber": 1.45, &"goods": 1.3, &"jewel": 1.25}},
	"Cold Shoulder Post": {"kind": Outpost.Kind.TRADING_POST, "premium": {&"ore": 1.35, &"metal": 1.45}},
	"Watchman Lookout": {"kind": Outpost.Kind.LOOKOUT},
	"Greywall Lookout": {"kind": Outpost.Kind.LOOKOUT},
	"Pineland Camp": {"kind": Outpost.Kind.CAMP},
	"Sandworn Ruins": {"kind": Outpost.Kind.RUINS},
}

const TOWNS := {
	"Armsmeet": {"style": Settlement.Style.PLASTER, "houses": 7, "farm": true},
	"Northhead": {"style": Settlement.Style.LOG, "houses": 6, "farm": false},
	"Eastshore": {"style": Settlement.Style.BRICK, "houses": 7, "farm": true},
	"Westfarm": {"style": Settlement.Style.BARN, "houses": 5, "farm": true},
	"Southbank": {"style": Settlement.Style.PLASTER, "houses": 6, "farm": true},
	"Low Falls Station": {"style": Settlement.Style.POWER, "houses": 0, "farm": false},
}

## Slide Corner, in the narrows of the red canyon: the steepest stretch of
## road within reach of here.
const SLIDE := {"name": "Slide Corner", "around": Vector2(2125, 268), "within": 60.0, "long": 130.0}

## Shops and traders: x, z and how much ground is levelled for each.
const SITES := {
	"lumber": [-625.0, -1210.0, 27.0],
	"metal": [1040.0, -890.0, 27.0],
	"gems": [2225.0, 55.0, 27.0],
	"store": [-130.0, 330.0, 20.0],
	"dealer": [-52.0, 292.0, 17.0],
	"works": [-205.0, 385.0, 17.0],
	"grocery": [10.0, 372.0, 17.0],
	"summit": [-490.0, -1920.0, 18.0],
}

## Places found by going there: name, x, z, and how near counts.
const PLACES := [
	["High Lake", 300, -1650, 260.0],
	["Top Falls", 333, -1170, 130.0],
	["Middle Lake", 740, -100, 260.0],
	["Mill Isle", 700, -250, 110.0],
	["Low Falls", 330, 676, 110.0],
	["Low Lake", -600, 950, 260.0],
	["Heron Isle", -500, 1050, 130.0],
	["The Watchman", 1560, -1450, 260.0],
	["Greywall", -2050, -800, 260.0],
	["The Bogs", -1750, 1650, 300.0],
	["Ashmouth", 1200, 1950, 330.0],
	["Pineland", -1300, -1500, 300.0],
]

## Ore that is only found in one place: what, where, how near, how many.
const RARE := [
	{"item": &"ore_starmetal", "at": Vector2(1200, 1950), "from": 75.0, "to": 190.0, "quota": 9, "refill": 45.0,
		"volume": [0.3, 1.4], "embed": [0.35, 0.6]},
	{"item": &"gem_black_opal", "at": Vector2(330, -1660), "from": 0.0, "to": 70.0, "quota": 3, "refill": 240.0,
		"volume": [0.1, 0.5], "embed": [0.5, 0.75]},
]

const CAVE_ZONES := [
	{"name": "Three Steps", "centre": Vector2(0, -200), "radius": 2100.0, "rooms": 44, "mouths": 12,
		"kinds": [[CaveNetwork.Kind.RIVER, Vector2(-500, 300)], [CaveNetwork.Kind.MAGMA, Vector2(1150, 1700)],
			[CaveNetwork.Kind.ICE, Vector2(300, -2000)], [CaveNetwork.Kind.DESERT, Vector2(1900, 200)],
			[CaveNetwork.Kind.FUNGAL, Vector2(-1400, 1200)], [CaveNetwork.Kind.CRYSTAL, Vector2(1450, -1200)]]},
]

var heights: PackedFloat32Array
## The level of the water standing over each point, under NONE where there is none.
var water: PackedFloat32Array
var _near: PackedByteArray
var _biome: PackedByteArray
var _region: PackedByteArray
var _key: String

func _init() -> void:
	var points := SIDE * SIDE
	var raw := FileAccess.get_file_as_bytes(FILE)
	_key = "steps:%d" % hash(raw)
	var all := raw.decompress(points * 11, FileAccess.COMPRESSION_DEFLATE)
	if all.size() != points * 11:
		push_error("%s is missing or damaged" % FILE)
		all.resize(points * 11)
	heights = all.slice(0, points * 4).to_float32_array()
	water = all.slice(points * 4, points * 8).to_float32_array()
	_near = all.slice(points * 8, points * 9)
	_biome = all.slice(points * 9, points * 10)
	_region = all.slice(points * 10, points * 11)

func key() -> String:
	return _key

func configure(terrain: Terrain) -> void:
	terrain.shaper = self
	terrain.half_extent = MAP_HALF
	terrain.standing = water
	for r in RIVERS:
		var path: Array = []
		for p: Vector2 in r.path:
			path.append(Vector3(p.x, 0.0, p.y))
		terrain.rivers.append({"width": float(r.width), "depth": float(r.depth), "fords": [], "path": path})

static func _index(x: float, z: float) -> int:
	return clampi(roundi((z + MAP_HALF) / CELL), 0, SIDE - 1) * SIDE + clampi(roundi((x + MAP_HALF) / CELL), 0, SIDE - 1)

## [biome, height] at a point.
func sample(x: float, z: float) -> Array:
	var gx := clampf((x + MAP_HALF) / CELL, 0.0, SIDE - 1.001)
	var gz := clampf((z + MAP_HALF) / CELL, 0.0, SIDE - 1.001)
	var i := int(gz) * SIDE + int(gx)
	var u := gx - floorf(gx)
	var north := lerpf(heights[i], heights[i + 1], u)
	var south := lerpf(heights[i + SIDE], heights[i + SIDE + 1], u)
	return [int(_biome[_index(x, z)]), lerpf(north, south, gz - floorf(gz))]

func region_at(x: float, z: float) -> Dictionary:
	return REGIONS[_region[_index(x, z)]]

## Metres to the nearest river or lake shore (255 for anything further).
func river_distance(x: float, z: float) -> float:
	return float(_near[_index(x, z)])

## On the frozen tarn, or out on a lake.
func on_lake(x: float, z: float, _pad: float = 0.0) -> bool:
	var i := _index(x, z)
	return _biome[i] == Terrain.Biome.ICE or heights[i] < maxf(water[i], Terrain.WATER_LEVEL) - 0.1 \
			and _biome[i] != Terrain.Biome.SWAMP

func on_ridge(_x: float, _z: float) -> bool:
	return false

static func facing(x: float, z: float) -> float:
	return atan2(-x, -z)

static func lava_level() -> float:
	return float(VOLCANO.peak) - float(VOLCANO.depth) + 1.5

## The roads as the terrain wants them: the first drawn straight, the rest
## routed and bridged.
static func roads() -> Array:
	var out: Array = []
	for i in ROADS.size():
		var way: Array = []
		for p: Vector2 in ROADS[i]:
			way.append(Vector3(p.x, 0.0, p.y))
		out.append(way if i == 0 else {"bridge": true, "route": way})
	return out
