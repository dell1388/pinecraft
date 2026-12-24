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
	{"name": "Armwood", "kind": Ostars.Kind.OLDWOOD, "biome": Terrain.Biome.TAIGA, "wood": 0.80,
		"mix": {"Pine": 3.0, "Spruce": 2.0, "Birch": 2.0, "Redwood": 0.5}},
]

## Rivers the terrain cuts itself, down at the sea's level: the outflow through
## the Bogs, and Beaver Arm. (The two with the falls on are in the file.)
const RIVERS := [
	{"name": "Bog River", "width": 10.0, "depth": 2.8, "fords": [],
		"path": [Vector2(-1790, 1220), Vector2(-1950, 1480), Vector2(-1820, 1760), Vector2(-2080, 2020), Vector2(-2230, 2420), Vector2(-2330, 2620)]},
	{"name": "Beaver Arm", "width": 9.0, "depth": 2.6, "fords": [],
		"path": [Vector2(1010, -1700), Vector2(1160, -1330), Vector2(950, -960), Vector2(1060, -560), Vector2(880, -180), Vector2(960, 240), Vector2(720, 560), Vector2(610, 830), Vector2(340, 1050)]},
]

## The waterfalls, as three_steps.py prints them: the middle of the lip, which
## way the river runs over it, the water above and below, and half its width.
const FALLS := [
	{"name": "Top Falls", "at": Vector2(-1056.5, -1190.6), "flow": Vector2(0.467, 0.884), "top": 55.2, "foot": 20.0, "half": 18.9},
	{"name": "Low Falls", "at": Vector2(-731.3, 631.5), "flow": Vector2(-0.391, 0.920), "top": 15.2, "foot": 1.5, "half": 12.3},
]

const VOLCANO := {"name": "Ashmouth", "centre": Vector2(1760, 2060), "radius": 560.0,
	"peak": 255.0, "crater": 60.0, "depth": 52.0}

## The roads, each routed over the land between these points and bridged over
## the water in its way.
const ROADS := [
	# From the plot down to the shops.
	[Vector2(0, 52), Vector2(10, 120), Vector2(60, 200)],
	# East over Beaver Arm, through the red canyon and out into the desert.
	[Vector2(60, 200), Vector2(350, 350), Vector2(600, 380), Vector2(800, 330), Vector2(1130, 270), Vector2(1330, 250), Vector2(1500, 170), Vector2(1620, 90), Vector2(1690, -60), Vector2(1830, -130), Vector2(1960, -250), Vector2(2060, -330)],
	# South by the harbour at Armsmeet and along the Sound to Southbank.
	[Vector2(60, 200), Vector2(-150, 420), Vector2(-120, 700), Vector2(-20, 900), Vector2(-20, 1180), Vector2(40, 1500), Vector2(-40, 1820), Vector2(120, 2150), Vector2(330, 2400)],
	# West over the Low River, down to the Bogs and round through them to Southbank.
	[Vector2(-150, 420), Vector2(-420, 400), Vector2(-620, 400), Vector2(-900, 400), Vector2(-1200, 350), Vector2(-1500, 520), Vector2(-1800, 750), Vector2(-2050, 1050), Vector2(-2080, 1450), Vector2(-1900, 1640), Vector2(-1650, 1850), Vector2(-1350, 1970), Vector2(-900, 1900), Vector2(-450, 2000), Vector2(-40, 1820)],
	# North between the lake and the mountains to Northhead.
	[Vector2(350, 350), Vector2(300, 0), Vector2(150, -350), Vector2(-120, -620), Vector2(-330, -900), Vector2(-480, -1130), Vector2(-700, -1160), Vector2(-850, -1080)],
	# The long way up to the snow, under Greywall.
	[Vector2(-1200, 350), Vector2(-1290, 0), Vector2(-1520, -220), Vector2(-1570, -470), Vector2(-1450, -760), Vector2(-1470, -1150), Vector2(-1700, -1330), Vector2(-1800, -1560), Vector2(-1650, -1700)],
	# From the bridge under the Top Falls to that.
	[Vector2(-1080, -1070), Vector2(-1250, -1130), Vector2(-1470, -1150)],
	# Up the valley of Beaver Arm to Pineland and its yard.
	[Vector2(600, 380), Vector2(690, 50), Vector2(720, -400), Vector2(800, -850), Vector2(930, -1300), Vector2(900, -1720), Vector2(1080, -2020), Vector2(1450, -2150)],
	# Down the east side to Eastshore, over the Neck and round to Ashmouth.
	[Vector2(1130, 270), Vector2(1130, 560), Vector2(1230, 860), Vector2(1440, 960), Vector2(1560, 1160), Vector2(1480, 1430), Vector2(1270, 1660), Vector2(1230, 1950), Vector2(1330, 2180)],
	# The desert road south, from the canyon back to the Neck.
	[Vector2(1830, -130), Vector2(1860, 30), Vector2(1835, 200), Vector2(1800, 380), Vector2(1785, 560), Vector2(1760, 840), Vector2(1660, 1010), Vector2(1560, 1160)],
	# Over the Middle Lake by Mill Isle, whose near bridge is down.
	[Vector2(150, -350), Vector2(-120, -300), Vector2(-370, -230)],
	[Vector2(-655, -215), Vector2(-900, -160), Vector2(-1100, 60), Vector2(-1290, 0)],
	# Over the Low Lake by Heron Isle, whose near bridge is down.
	[Vector2(-120, 700), Vector2(-400, 980), Vector2(-650, 1220), Vector2(-800, 1270)],
	[Vector2(-1130, 1270), Vector2(-1400, 1290), Vector2(-1620, 1450), Vector2(-2080, 1450)],
]

## Tracks, and places the ground is made ready for (see Groundwork).
const WORKS := [
	{"name": "Lakeside Circuit", "kind": "track", "race": true, "loop": true, "style": "asphalt",
		"points": [Vector2(-121, 185), Vector2(-182, 231), Vector2(-281, 199), Vector2(-366, 202), Vector2(-429, 142), Vector2(-490, 70), Vector2(-437, 19), Vector2(-353, 17), Vector2(-278, -11), Vector2(-184, 37), Vector2(-173, 110)]},
	{"name": "Frostpan", "kind": "track", "race": true, "loop": true, "style": "ice",
		"points": [Vector2(-1778, -1874), Vector2(-1799, -1832), Vector2(-1899, -1861), Vector2(-1984, -1858), Vector2(-2013, -1918), Vector2(-2084, -1963), Vector2(-2079, -2010), Vector2(-2009, -2020), Vector2(-1926, -2003), Vector2(-1844, -1972), Vector2(-1826, -1924)]},
	{"name": "Redrock Rally", "kind": "track", "race": true, "loop": true, "style": "track",
		"points": [Vector2(2342, 177), Vector2(2361, 370), Vector2(2239, 450), Vector2(2152, 341), Vector2(2044, 338), Vector2(1977, 201), Vector2(2010, 9), Vector2(2112, -141), Vector2(2239, -131), Vector2(2303, -22), Vector2(2379, 42)]},
	{"name": "Watchman Climb", "kind": "track", "race": true, "loop": false, "style": "track",
		"points": [Vector2(680, -1171), Vector2(607, -1240), Vector2(548, -1331), Vector2(515, -1410), Vector2(420, -1455), Vector2(324, -1475), Vector2(285, -1540), Vector2(240, -1570), Vector2(168, -1579), Vector2(110, -1561)]},
	{"name": "Bogtrotter", "kind": "track", "race": true, "loop": true, "style": "dirt",
		"points": [Vector2(-802, 2266), Vector2(-817, 2357), Vector2(-925, 2358), Vector2(-1041, 2328), Vector2(-1139, 2241), Vector2(-1103, 2146), Vector2(-1105, 2043), Vector2(-995, 2023), Vector2(-879, 2030), Vector2(-831, 2136), Vector2(-759, 2203)]},
	{"name": "Abandoned Mine Camp", "kind": "site", "around": Vector2(-1640, -820), "within": 120.0, "radius": 22.0, "spur": true},
	{"name": "Redsand Oasis", "kind": "pool", "around": Vector2(2420, -240), "within": 130.0, "radius": 34.0, "pool": 17.0,
		"depth": 1.6},
	{"name": "Ranger Station", "kind": "site", "around": Vector2(1240, -1720), "within": 120.0, "radius": 18.0, "spur": true},
	{"name": "Buried Caravan", "kind": "site", "around": Vector2(2200, 700), "within": 120.0, "radius": 16.0},
	{"name": "Watchman's Shrine", "kind": "site", "around": Vector2(-60, -1650), "within": 200.0, "radius": 12.0, "high": true},
	{"name": "Cinder Dig", "kind": "site", "around": Vector2(2200, 1950), "within": 160.0, "radius": 14.0},
	{"name": "Southbank Landing", "kind": "site", "around": Vector2(640, 2250), "within": 190.0, "radius": 12.0, "shore": true},
	# Good wood, each behind its own trouble.
	{"name": "Fallwood Table", "kind": "moat", "around": Vector2(-300, -780), "within": 230.0, "inner": 34.0, "channel": 24.0,
		"depth": 11.0, "bank": 0.25, "spur": true},
	{"name": "Otter Eyot", "kind": "moat", "around": Vector2(1010, -740), "within": 210.0, "inner": 30.0, "channel": 24.0,
		"depth": 2.95, "bank": 0.5, "under": 1.1, "water": true, "feed": 60.0, "spur": true},
	{"name": "Bogroot Island", "kind": "moat", "around": Vector2(-1560, 1640), "within": 240.0, "inner": 28.0, "channel": 54.0,
		"depth": 3.2, "bank": 0.2, "water": true, "spur": true},
	{"name": "Ashen Shelf", "kind": "site", "around": Vector2(1420, 2200), "within": 140.0, "radius": 24.0, "high": true, "spur": true},
	{"name": "The Red Eye", "kind": "wall", "around": Vector2(1975, -480), "within": 70.0, "inner": 32.0, "channel": 24.0,
		"height": 20.0, "spur": true},
	# Traders who pay over the odds, and things to come across.
	{"name": "Stilt Market", "kind": "site", "around": Vector2(-1660, 1330), "within": 120.0, "radius": 15.0, "spur": true},
	{"name": "Dry Wells", "kind": "site", "around": Vector2(1930, 40), "within": 170.0, "radius": 15.0, "spur": true},
	{"name": "Cold Shoulder Post", "kind": "site", "around": Vector2(-1480, -1340), "within": 170.0, "radius": 15.0, "spur": true},
	{"name": "Watchman Lookout", "kind": "site", "around": Vector2(420, -1080), "within": 170.0, "radius": 9.0, "high": true},
	{"name": "Greywall Lookout", "kind": "site", "around": Vector2(-1950, -450), "within": 200.0, "radius": 9.0, "high": true},
	{"name": "Pineland Camp", "kind": "site", "around": Vector2(1500, -2020), "within": 200.0, "radius": 11.0},
	{"name": "Sandworn Ruins", "kind": "site", "around": Vector2(2440, 520), "within": 170.0, "radius": 11.0},
	{"name": "Low Falls Station", "kind": "site", "around": Vector2(-860, 590), "within": 110.0, "radius": 13.0, "spur": true},
	# The towns (see Settlement).
	{"name": "Armsmeet", "kind": "site", "around": Vector2(110, 840), "within": 130.0, "radius": 34.0, "spur": true},
	{"name": "Northhead", "kind": "site", "around": Vector2(-540, -1010), "within": 170.0, "radius": 32.0, "spur": true},
	{"name": "Eastshore", "kind": "site", "around": Vector2(1010, 700), "within": 170.0, "radius": 34.0, "spur": true},
	{"name": "Westfarm", "kind": "site", "around": Vector2(-1350, 520), "within": 190.0, "radius": 34.0, "spur": true},
	{"name": "Southbank", "kind": "site", "around": Vector2(90, 1960), "within": 170.0, "radius": 32.0, "spur": true},
	# Broken bridges, each with a road up to it from both sides; and the short
	# steep way down beside the Low Falls.
	{"name": "Mill Isle Bridge", "kind": "abutments", "over": Vector2(-516, -212), "across": Vector2(1, 0), "half": 68.0},
	{"name": "Top Falls Bridge", "kind": "abutments", "over": Vector2(-959, -1050), "across": Vector2(1, 0), "half": 30.0},
	{"name": "Heron Causeway", "kind": "abutments", "over": Vector2(-980, 1272), "across": Vector2(1, 0), "half": 44.0},
	{"name": "The Stairs", "kind": "track", "style": "dirt",
		"points": [Vector2(-610, 449), Vector2(-628, 505), Vector2(-651, 572), Vector2(-673, 640), Vector2(-696, 707), Vector2(-720, 773), Vector2(-748, 839), Vector2(-752, 895), Vector2(-700, 960), Vector2(-630, 1010), Vector2(-592, 1072)]},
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
	"Mill Isle Bridge": {"stub": 56.0},
	"Top Falls Bridge": {"stub": 18.0},
	"Heron Causeway": {"stub": 32.0, "logs": true},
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
	"Armsmeet": {"style": Settlement.Style.GREEN, "farm": true},
	"Northhead": {"style": Settlement.Style.CABINS, "farm": false},
	"Eastshore": {"style": Settlement.Style.STREET, "farm": true},
	"Westfarm": {"style": Settlement.Style.FARM, "farm": true},
	"Southbank": {"style": Settlement.Style.SHORE, "farm": true},
	"Low Falls Station": {"style": Settlement.Style.POWER, "farm": false},
}

## Slide Corner, in the narrows of the red canyon: the steepest stretch of
## road within reach of here.
const SLIDE := {"name": "Slide Corner", "around": Vector2(1692, -40), "within": 60.0, "long": 130.0}

## Shops and traders: x, z and how much ground is levelled for each.
const SITES := {
	"yard": [44.0, 122.0, 15.0],
	"lumber": [800.0, -1800.0, 27.0],
	"metal": [-1370.0, -900.0, 27.0],
	"gems": [2090.0, -435.0, 27.0],
	"store": [130.0, 330.0, 20.0],
	"dealer": [52.0, 292.0, 17.0],
	"works": [205.0, 385.0, 17.0],
	"grocery": [-10.0, 372.0, 17.0],
	"summit": [-1545.0, -1800.0, 18.0],
}

## The wood buyer by home, in the yard at SITES.yard: the way its gate looks,
## which is at the road out of the plot.
const WOOD_YARD := {"name": "Home Wood Yard", "keeper": "Shopkeep", "gate": Vector2(-0.848, 0.53),
	"accepts": [&"wood", &"lumber", &"goods"]}

## Places found by going there: name, x, z, and how near counts.
const PLACES := [
	["High Lake", -1100, -1640, 260.0],
	["Top Falls", -1056, -1190, 130.0],
	["Middle Lake", -760, -420, 260.0],
	["Mill Isle", -655, -215, 110.0],
	["Low Falls", -731, 632, 110.0],
	["Low Lake", -1100, 1100, 260.0],
	["Heron Isle", -1130, 1270, 130.0],
	["The Watchman", -120, -1580, 260.0],
	["Greywall", -2080, -750, 260.0],
	["The Bogs", -1850, 1900, 300.0],
	["Ashmouth", 1760, 2060, 330.0],
	["Pineland", 1350, -2100, 300.0],
	["The Sound", 480, 1180, 200.0],
	["The North Fjord", 620, -1750, 190.0],
	["The Neck", 1540, 1220, 150.0],
	["West Loch", -1900, 250, 170.0],
]

## Ore that is only found in one place: what, where, how near, how many.
const RARE := [
	{"item": &"ore_starmetal", "at": Vector2(1760, 2060), "from": 75.0, "to": 190.0, "quota": 9, "refill": 45.0,
		"volume": [0.3, 1.4], "embed": [0.35, 0.6]},
	{"item": &"gem_black_opal", "at": Vector2(-1130, -1690), "from": 0.0, "to": 70.0, "quota": 3, "refill": 240.0,
		"volume": [0.1, 0.5], "embed": [0.5, 0.75]},
]

const CAVE_ZONES := [
	{"name": "Three Steps", "centre": Vector2(0, -200), "radius": 2100.0, "rooms": 44, "mouths": 12,
		"kinds": [[CaveNetwork.Kind.RIVER, Vector2(-650, 500)], [CaveNetwork.Kind.MAGMA, Vector2(1500, 1750)],
			[CaveNetwork.Kind.ICE, Vector2(-900, -2100)], [CaveNetwork.Kind.DESERT, Vector2(1850, 350)],
			[CaveNetwork.Kind.FUNGAL, Vector2(-1500, 1450)], [CaveNetwork.Kind.CRYSTAL, Vector2(150, -1450)]]},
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
