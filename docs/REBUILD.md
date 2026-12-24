# Pinecraft rebuild: design and working agreement

Started 2026-12-23. `docs/GUIDE.md` describes the game as it is; this file says
where it is going and who builds what. Lines marked **(owner)** are the owner's
own decisions. Lines marked **(proposed)** are the lead's defaults: build to
them, keep the numbers in `data/`, and expect them to change.

## The game

- A first-person survival and base-building game. Good alone, much better with
  friends, or on a server where everyone has their own plot. **(owner)**
- Players can switch to a first-person view. **(owner)** It is a switch, not a
  replacement: the third-person view stays. On foot and driving, on one key.
  **(proposed)**
- A server holds at most 10 players. **(owner)** So up to 10 plots. **(proposed)**
- Age of Empires III is the art style only, not how it plays. **(owner)**
- Keep the driving feel, the map and its general ideas (the mines and so on).
  Add to the map, do not replace it. **(owner)**
- Moving items about needs a lot of work. **(owner)**
- It needs more direction and purpose. **(owner)** The town growing round your
  yard as orders are filled is the long goal. **(proposed)**
- The map being extended is Pinecraft Isles. **(owner)** Ostars has to keep working.
- A third map, Three Steps, is being built beside them. **(owner, 2026-12-23)**

## Survival

- Desert: with no cooling gear you overheat and have to sit down, even in the
  middle of a job. **(owner)**
- Alpine and snow: with no warm jacket you get cold and move slowly. **(owner)**
- Hunger, and a grocery store. Not fed means 20% work speed. **(owner)** Read as
  "works at 20% of normal speed"; keep it one number in `balance.json`.
- Meals mainly give bonuses, and hunger is about planning rather than constant
  penalties. **(owner, 2026-12-24)** So the 20% now comes only with a quite empty
  stomach (`empty_work`); below a quarter full you work at 70% (`hungry_work`),
  and a full stomach lasts 40 minutes, not 30. One meal helps at a time, the last
  one eaten: the numbers are `meal` in `data/food.json`. **(proposed)**
- Shade, water and an oasis cool you; fires and indoors warm you. **(proposed)**
- Hunger eventually kills you. **(owner)** After 10 minutes on an empty stomach
  (`starve_minutes`) you collapse and come round at base, half fed. Nothing is
  lost. **(proposed)** Heat and cold only slow or stop you. **(proposed)**
- Trucks store food. **(owner)** A food box of 12 meals in every truck, on [0];
  eating uses it when your pack has nothing. **(proposed)**

## Trucks

- Snow chains: more traction in the mountains. **(owner)**
- Dune tires (bought): without them you can still drive the desert, but much
  slower, and get stuck briefly: the wheels spin, the truck slides a little, and
  it is free again after 1 to 2 seconds. **(owner)**
- Advanced cooling: without it the truck can overheat and stop. **(owner)**
- Deep water floods the engine. **(owner)**
- First-person driving view. **(owner)** The chase view stays, on a key. **(proposed)**
- With no upgrade fitted and off sand, snow and water, a truck must drive
  exactly as it did on `main` at 4dcebec, the baseline.

## The economy (phase 1)

All money is in `data/economy.json`; how it plays is in `docs/GUIDE.md`, *Money*.
Trip earnings aimed at: $100, $400, $1,500, $6,000, $15,000. Rules to keep:

- A price grows with size only up to a cap, for every material.
- Bonuses are added together and stop at 60%.
- Nothing bought can be sold for more than it cost.
- The host decides money, orders and wear; a guest only asks.
- Town reputation as a price of big unlocks comes with phase 4.

## Bases, events and co-op (phase 7)

- Reasons to build: storage, a garage, worker housing, thief defenses. **(owner)**
  A garage keeps a truck from thieves and looks it over (its engine heats at 60%
  of the pace for 20 driving minutes). A bunkhouse has two hands who put loose
  pieces in your bins for $60 a day each. A watchdog covers 26 m, a lamp post 8 m.
  Numbers under `base` in `balance.json`. `Bunkhouse.living(tree)` says how many
  hands there are, for the workers of phase 4. **(proposed)**
- A thief now also comes to a yard left alone, while the thief event is on. What
  he takes lies at his camp, with a bounty for catching him. **(proposed)**
- The best 8-10 events polished, the rest off but not deleted; each kept one has a
  warning, a way to respond and a reward. **(owner)** The ten are forest fire,
  blizzard, thunderstorm, rockslide, timber boom, settler camp, bridge collapse,
  stranded driver, thief and ancient tree. `"on": false` in `events.json` rests
  one; `warn` is its seconds of notice. **(proposed)**
- Log ownership, truck locks and shared pay. **(owner)** One purse. A piece is to
  the credit of whoever cut it or took it first, shown in the journal. A truck
  locked with F6 is its owner's to drive, hitch, unload and winch with, until they
  unlock it or leave; the host can open any. The host
  checks it all (`scripts/net/Crew.gd`). **(proposed)**
- Each log is owned by one person, and the owner can give other players
  permission. **(owner)** It holds in the home yard and through bins and machines.
  Permission is per player, for all of your pieces: F6 at them or the journal. While
  the owner is not in the game, their pieces are free to take. **(proposed)**
- Heavy jobs scale so one player is never stuck. **(owner)** Events ask 60% of a
  full crew's work from one player, rising to all of it at four (`solo_share`,
  `full_crew`); the ancient tree is smaller to match. **(proposed)**

## Items

Weight you can feel, holding, throwing, stacking, two-player carry, and a winch
and crane for big logs. **(owner)**

A big log takes a second player to help, or a winch, or a crane. One player alone
by hand cannot haul it. **(owner)** The weight at which a log counts as big is one
number in `balance.json`, and a lone player at least sees why it will not budge.
**(proposed)** Whatever is set, a new player must be able to earn a first truck
with a winch from smaller wood. **(proposed)**

**Rows and straps (phase 2).** A log, board or crate held over a bed or by a pile
shows a golden outline where it will lie, and letting go sets it down there;
holding [Ctrl], or throwing it, leaves it to fall. `StackSpot` finds the place by
letting the piece's own shape down at each likely row. A load rides still on an
even road, but not strapped down a hard knock or a steep lean shakes it loose.
Holding [~] for a second straps it (`Straps`): then it stays through getting out,
hitching, tipping over and saving, until it is undone, and cannot be unloaded or
sold. A truck's save has `strapped`; a guest's `view` has `hold` and `spot`, and a
vehicle's state has `straps`. The guest's game moves what is in hand itself
(`HandPredict`) and the host decides where it ends up. All the numbers are in
`handling` in `balance.json`. `scenes/handling_probe.tscn` drives loads over rough
ground. **(proposed: that loads can spill at all, and the one second)**

Measured on the old code, for comparison:

| Piece | 90 degree turn settles in | Speed when let go mid-turn | Right-mouse throw |
|---|---|---|---|
| 3 kg | 0.43 s | 14.0 m/s | 4.5 m/s |
| 30 kg | 0.43 s | 14.0 m/s | 4.5 m/s |
| 143 kg | 0.48 s | 12.7 m/s | 1.9 m/s |
| 386 kg | 1.03 s | 4.8 m/s | 0.8 m/s |
| 628 kg | 1.40 s | 3.9 m/s | 0.6 m/s |

A held piece is weightless and locked at one angle, and letting go mid-turn
flings it three times harder than throwing it. An 11 kg log pushed into a stack
of 53 kg logs moved them up to 0.22 m.

## World

- More points of interest: abandoned mine camp, desert oasis, snowy ranger
  station, collapsed bridge, buried caravan, summit shrine, smugglers' dock,
  star crater dig. The list is **(proposed)**, wanting more of them is **(owner)**.
- The owner likes the points of interest as drawn, and wants a little more work to
  make each one **sit well in its surroundings**. **(owner)** In practice
  **(proposed)**: ground cut or filled to meet every wall, so nothing floats or
  stands on a flat pad; a worn path that joins the nearest road; ground colour that
  blends out over several metres; the biome's own trees, rocks and grass coming
  right up to it and thinning toward the trodden parts; clutter that says what
  happened there; built of what is found nearby; placed to be glimpsed from the road.
- Valuable wood is behind hard driving **(owner)**, several different kinds:
  a narrow path of roots that needs care and limits how many trailers you can
  bring; a climb with rocks rolling down the cliff; more in that spirit.
- Some places need a bridge you build, by laying trees across or by sawing
  planks and bringing them. **(owner)**
- Some streams have to be blocked up before a truck can cross without flooding
  its engine. **(owner)**
- Race tracks and time trials, against friends or your own best, one lap or
  five, with a ghost car of your best lap and leaderboards. **(owner)**
- A separate bracket for each type of car, and within each type for each engine
  level, going by the gearbox fitted (the `transmission` track, levels 1 to 4).
  **(owner)** So a time only ever ranks against the same car with the same gearbox:
  the key is track, laps, vehicle id and `part_levels.get(&"transmission", 1)`, for
  leaderboards, best times and ghosts alike. The level is the one fitted when the
  race starts. In a multiplayer race everyone may start together, and results are
  shown by bracket. **(proposed)**
- Tracks: Redsand Raceway (desert circuit), Spine Hillclimb, Frostreach Ice Run,
  Greenwood Sprint. **(proposed)** The Ice Run is real, slippery ice, so snow
  chains matter there; Greenwood Sprint and Spine Hillclimb are single runs, end to
  end, with no five-lap race. **(owner)**

- Trucks stand a little higher, so their wheels do not come up through the bodywork when
  somebody gets in or loads them. **(owner)** Bodies are 8 to 20 cm up with the weight as
  low as it was; each row's `arch_room` in `data/vehicles.json` is the furthest up a wheel
  is drawn, which a new vehicle needs too (`scenes/ride_probe.tscn` measures it).
  **(proposed)**

Built so far: the seven places and the collapsed bridge, five groves of valuable
wood, the four tracks with their races, ghosts and boards.

## The look

Every car and every other asset is redesigned with new models. **(owner)** What we
take from Age of Empires III is its **colours and its graphical fidelity**, not its
style, its period or its shapes. **(owner)**

- Vehicles follow the owner's 14-vehicle reference sheet, with the hard lines of a
  1982 Jeep Comanche. **(owner)** Square cab, slot grille, square lamps, angular
  arches, black bumpers, steel wheels, matte paint. All the trucks and the buggy
  wear the one approved front end; no real maker's badge. Work machines are
  mustard yellow, the bike, quad and buggy olive, trailers dark steel, the pickup
  red and the stake truck faded red.
- One source for both the pictures and the game: `assets/models/source/look3/fleet/`.
  `fleet.py` draws a vehicle; `export.py` writes the game's model from it:
  `blender -b --factory-startup -P export.py -- pickup`. It reads heights and
  hinges from `data/vehicles.json`, so export again after changing a row.
- Which is which: dirtbike = scout bike, quad = ATV, buggy = utility buggy, hauler =
  stake truck, log_truck = service crane truck, dump_truck = heavy dump truck, loader =
  wheel loader, crane_truck = mobile crane, trailer = high-cage, mower_trailer = stake
  utility, log_trailer = timber, dump_trailer = towed dump, low_loader = flatbed.
- The three biggest trucks (log_truck, dump_truck, crane_truck) wear a proper heavy-truck
  cab instead of the pickup's scaled up: tall, upright and short-bonneted, with the
  Comanche's face. **(owner)** The mobile crane is heavier still: deep bumper, thick
  boom, stacked counterweights, big legs. **(owner)** It is `heavycab` in `fleet.py`.
  Their `inertia` in `vehicles.json` is what it was with the old cabs, so they lean and
  turn as before **(proposed)**.
- The trucks grew bonnets, so they are longer than on `main` at 4dcebec: hauler 6.4 m
  (was 5.0), log_truck 6.3 (5.4), dump_truck 7.9 (6.4), pickup 5.4 (4.4). Mass,
  engine, grip and top speed are unchanged.
- The timber trailer keeps one rear bogie; the sheet's front dolly axle is left out,
  because a second fixed axle would drag sideways in every turn. **(proposed)**
- Built things (shops, machines, conveyors, camps, signs, tools) are still drawn by
  `Greeble`, which now gives every face a real material: wood and boards, paint,
  steel, stone, cloth, rubber, sheet iron, glass. It guesses from the colour; set
  `g.stuff` to choose, and `g.greys = STONE` where grey means rock, not steel (big
  stone boxes there are also broken into facets, inside the same box). One shader,
  `scripts/core/kit.gdshader`, draws them all and rounds and wears the edges.
- Things with no layout of their own (loose planks and bars, ore's rock, cave walls,
  yards, clothes) use `AssetLook.piece(kind, colour)`, `scripts/core/piece.gdshader`.
- People come from `assets/models/source/look3/people_rig.py` (numpy, no Blender):
  mostly natural proportions **(owner)**, on the pivots the animation code turns by name.
  `AssetLook.dress()` gives each named material its cloth, denim, leather or hair.
  A new material name goes in `AssetLook.WORN`. Hips are at `PlayerAvatar.HIP_HEIGHT`.
- `--shot=props` pictures every kind of built thing and times it; `--shot=people`
  stands all five people in a row.
- Tools, machines, signs, shops and clothes match a 1970s backwoods logging country:
  painted steel, corrugated roofs, plywood, hand-painted signs. Timber cabins still
  fit; banners, castles and frontier brass do not. **(proposed)**
- Colour: warm low sun, blue sky, rich saturated greens, ochres and reds, warm
  haze. Textured surfaces with worn edges, not flat colours.
- Models are built by Blender scripts kept in `assets/models/source/`.
- Triangle budgets **(proposed)**: truck 25k, building 20k, person 15k, tree 2k,
  small prop 1.5k, each with a cheaper far version where many are drawn.

## Who owns what

| Session | Owns | Branch |
|---|---|---|
| Lead (art, doc, merges) | `assets/`, `Greeble`, `VehicleModel`, `PlayerAvatar`, `NpcFigure`, `ToolModel`, `Textures`, `BoxArt`, `Atmosphere`, `GrassField`, `Decor`, how `ChoppableTree` and `Terrain` are drawn, `UITheme`, this file | `rebuild/art` |
| Item physics | `scripts/physics/`, holding and throwing in `Player.gd`, `VehicleRig.gd`, `WinchReticle.gd` | `rebuild/items` |
| Survival and trucks | `Hauler.gd`, `PlayerState`, `PlayerKit`, `Store.gd`, new `scripts/survival/`, movement and driving camera in `Player.gd` | `rebuild/survival` |
| World and POIs | `World.gd`, `Terrain.gd` heights and water, `Landmarks`, `Wayside`, `Bridge`, `Outpost`, new `scripts/race/` | `world-content` |

Need something in another session's file? Keep the change small and tell that
session. Put new code in new files where you can.

## Rules learnt the hard way

- Never keep a function (Callable, lambda) in a `static var`: it outlives its
  script and corrupts memory at quit. A test checks for it.
- Check `is_instance_valid(guest)` after every `await`: calling a method on a freed
  player can take the whole game down, not only print an error.
- `scenes/net_probe.tscn` is the co-op check. Run it more than once before trusting
  a pass, on your own `--port` and `XDG_DATA_HOME`.

## Where the pieces meet

Agree on these names, so that each branch works before the others land:

- **Climate.** Survival owns `scripts/survival/Climate.gd` with
  `static func at(point: Vector3) -> float`, from -1 (freezing) through 0 to +1
  (scorching). A place that warms or cools joins the group `climate_zone` and has
  two metas: `climate_shift` (float, added on) and `climate_radius` (metres).
  World puts those on its fires, oases and shelters.
- **Water.** Everyone asks `terrain.water_depth(x, z)`. When World dams a stream,
  that function has to give the new depth. Survival floods the engine from it.
- **Ground.** Survival takes sand and snow from `terrain.biome_at`, and
  `terrain.is_road` counts as firm ground.
- **Truck upgrades.** Tracks in `upgrades.json` called `dune_tires`, `cooling` and
  `snow_chains`, read through `Hauler.part_stat`. Art hangs the models on them.
- **Building materials.** A bridge or dam takes ordinary `LooseItem`s: it reads the
  item id and volume, and removes them through `LooseItemManager`.
- **Races.** World records the ghost from the truck's transform only, and never
  touches how a truck drives.
- **Art stand-ins.** Build new things from `Greeble` shapes, one function per
  object named `_look_<thing>()`, with collision separate from looks. Art swaps
  the insides of that function and nothing else.
- **Saves.** One new top-level key each: `survival`, `items`, `world_built`,
  `races`. A save without the key must still load.
- **Numbers** go in `data/`, each session in its own section of `balance.json`.
- **Co-op.** The host decides everything. A new thing guests should see goes
  through `NetHost` and `NetClient`; note any change to the messages in the merge
  request. Test it with `tools/NetProbe.gd`.

## Working together

1. Do not work in `~/Qwen/pinecraft` itself; the lead keeps it on `main`. Make
   your own folder:
   `git worktree add ~/Qwen/pinecraft-items -b rebuild/items main` (or `-survival`;
   World already has `~/Qwen/pinecraft-world` on `world-content`),
   then import once: `godot --headless --path <folder> --import`.
2. Leave the version hook on. The version line will clash at every merge; the
   lead sorts that out.
3. Checks: `python3 tools/tests_parallel.py <folder> 3` runs the whole suite in
   three parts. For a few tests: `TEST_ONLY="word|word"` with the usual command.
   Give those their own `XDG_DATA_HOME`, so tests never touch real saves (the
   parallel runner does it for you).
   Four sessions share this computer, so three parts at most, and only near a merge.
4. Add tests for what you build, in `tools/Tests.gd`, under a heading of your own.
5. To merge: bring `main` into your branch, get the suite passing, then tell the
   lead the branch, the commit, what changed for the player, any shared file you
   touched, and the test result. Small and often beats one big merge.
6. The lead reruns the suite on the merged result before moving `main`. If it
   fails, the merge waits and you hear why.
7. Nothing is pushed to GitHub unless the owner asks.
8. Rely on automated tests. Launch the game rarely, and never over what the owner
   is doing on screen.

**Merge order (proposed):** items, survival, world, then art in slices all along.
Item physics comes first because bridges, dams and two-player carry stand on it.

## Still open for the owner

- Whether there is any danger apart from weather and land, such as animals or
  raiders. The owner does not know yet: **hold off, build nothing for it.**
