# Custom models

One GLB per object, in metres, y up, at the size they're used in the game.
Textures (colour, roughness/metal, normal) are inside each file. Origins and
pivots match the nodes the code already builds, so colliders and animation
values carry over. Where a file has more than one node, the extra nodes are
the pieces that move.

| File | Origin | Front | Pieces and notes |
|---|---|---|---|
| ships_safe | centre | door -z | 1.0 x 1.1 x 1.0 |
| vending | centre | -z | |
| piano | centre | keys -z | |
| hatchback | centre of its 1.8 x 1.3 x 4.1 box | bonnet -z | Salvage: the Minnow 1100, rust, weed and barnacles built in, one headlamp smashed, one mirror gone, front tyre flat. One mesh, dark glass, 35,600 triangles |
| bus | centre | -z, door +x | |
| trawler_wheelhouse | centre | bow windows -z | hollow; ships_wheel fits at (0, -0.75, -0.5), scale 0.9 |
| rowboat | keel, y = 0 | bow +z | |
| dinghy | floorboards at the middle, y = 0 | bow +z | Same lines as `Vessels.dinghy` (4.2 m by 1.8 m, keel at y -0.13, gunwale 0.42), so she sits on the water as the built one did. The bell on its post stands in the bow at (0, 0, 1.45); the outboard is a separate model |
| dinghy_outboard | the tilt pin in the transom clamp | bow +z (the tiller points forward, the prop aft) | Hangs at (0, 0.45, -2.12) on the dinghy. Turn about y to steer, about x to tilt the leg up |
| fishing_boat | working deck at the middle, y = 0 | bow +z | Same lines as `Vessels.fishing_boat` (9 m by 3.2 m, keel 1.3 below the gunwale, freeboard 0.75). Wheelhouse at z 1.6, open at the back. `HelmWheel` is the small wheel, modelled flat round its hub at (0, 0.98, 1.95); the game tilts it back 0.55 rad and turns it about its own z |
| stern_davit | the deck under the post | boom reaches +z (the game mounts it turned round over her stern) | Post 2.1 m, boom up to (0, 2.55, 1.75). `Tip` at (0, 2.35, 1.77) is where the hook hangs |
| trolley | centre of the salvage block | handle -z | Fits the salvage piece 0.6 by 1.0 by 0.95; castors touch y -0.5, the red handle at (0, 0.48, -0.47) |
| bike | centre of the salvage block | front wheel +z | Fits 0.5 by 1.0 by 1.7; tyres touch y -0.5, axles at z -0.55 and 0.55 |
| outboard | centre of the salvage block | tiller +z, powerhead up | The salvage motor: the dinghy's outboard after years on the seabed, scaled to 0.45 by 1.15 by 0.65 |
| lobsterpot | centre of the salvage block | long side along x | Fits 0.9 by 0.5 by 0.6; base boards under y -0.22, the float on its rope above |
| market_cart | ground under the middle of the bed | front +z, shafts -z | The fish market's barrow: bed top 0.73, wheels at x 0.76, z 0.2 (radius 0.44), awning 2.16 to 2.28 |
| odd_jobs_board | ground between the posts | faces +z | Posts at x 1.05, board 2.0 by 1.2 centred at y 1.5, lamp hood over (0, 2.33, 0.25) where the game puts the glow |
| marker_buoy_red / marker_buoy_green | the float's centre at the waterline | round | Float -0.55 to 1.72 (radius 0.9), lattice tower to the lantern at y 5.1, reflector mast to 5.95. Green for docks, red for the other spots; the game adds the glow, flag and name |
| find_teapot, find_lantern, find_compass, find_watch, find_skull, find_bottle, find_tin, find_coins, find_duck, find_key, find_fishcrate | on the ground, y = 0 | as found | The same sizes the library models had: teapot 0.3 spout to handle, lantern 0.34 high, compass 0.12 across (lid open), watch 0.1 across lying face up, skull 0.2 long facing +z, bottle 0.3 lying along z, tin 0.13, coins 0.14, duck 0.17, key 0.17 lying along z, fish crate 0.6 by 0.26 by 0.42 |
| barrel_blue, _red, _green, _grey | middle of the bottom | round | Oil drums 0.64 across, 0.9 high; `Props.barrel` takes the nearest paint |
| step_stool | middle of the bottom | long side along x | Top at 0.42, 0.62 by 0.48; the game stretches it to the stool height it wants |
| post | middle of the bottom | round | Mooring pile 2.0 high, radius 0.15; the game scales it to each post's height and radius |
| rock_1, _2, _3 | middle of the bottom | any | About 1.3 across and 1.03 high; the game scales each to the rock size it rolled |
| seaweed_1, _2, _3 | the holdfast, on the ground | any | Clumps about 0.6 high |
| wreck_ribs | middle of the keel, on the ground | along z | An old wreck 12 m long; the game stretches it along z to the length it wants |
| lighthouse | middle of the bottom | door +z | 14.9 m high, base 4.2 across; the lantern room glazing (radius 0.66, y 12.4 to 13.55) is where the game's glowing lamp sits |
| house_cream, _grey, _tan, _white, _wood | middle of the bottom | front door +z, ridge along z | A cottage 6 wide, 5 to the eaves, 6 deep; `Props.house` takes the nearest wall colour and stretches it to the size asked for |
| boat_shed | middle of the bottom | doors +z | Corrugated shed 14 by 7 by 10, used for `Props.house` from 12 m wide up |
| gull | middle of the body | beak -z, wings spread along x | Moving pieces: `WingL` / `WingR` hinge at the shoulders (x 0.06), `OuterL` / `OuterR` at the wrists (x 0.33) inside them, `Tail` at z 0.2. `Props.gull` lifts the wings and tail to the top and names the hands `Outer`, as the flapping code expects |
| store_building | on the floor, middle of the open front | front and sign face -x, shop runs back along +x | 12 deep, 16 wide (z -8 to 8), walls 4.6 high. Holds the walls, roof, sign, lamp shades and counter (x 10.6); the game keeps its own colliders, lights, till and wall chart |
| sign_board | middle | faces +z, lettering on both faces | 1 by 1, 6 cm thick, painted near white; `ArtKit.sign_board` stretches it to size and tints it |
| sign_post | the foot | square | 1 m high, 10 cm square, stretched to height |
| rig_bin | bottom centre | front -z | 1.4 by 0.62, 0.62 high on its skids, open; the lid is propped back with a slate on its inside, where the chalk tally goes (0, 0.92, 0.35). The coils and reels are put in by `rig_bin.gd` |
| sling_coil | bottom middle | any | Chain sling in two turns, 0.23 across, hook on top |
| cable_reel | on the axle | axle along z | Flanges 0.29 across at z ±0.095 |
| stash_crate | bottom centre | front -z | The finds crate, 1.05 by 0.85, 0.7 high, open; `stash_crate.gd` adds the pile |
| stash_crate_lid | on the hinge edge | lies along +z | 1.1 by 0.86; turned about x by `stash_crate.gd` |
| scrap_panel | middle | flat, 1 along x, 0.6 along z | Painted near white; the junk heap tints and stretches it |
| scrap_pipe | middle | along x | 1 long, radius 0.09; stretched to length and radius |
| critter_crab | under the shell, on the ground | eyes -z | Moving pieces: `Shell` (y 0.09), `LegL0`-`2` / `LegR0`-`2` hinged at the shell edge, drawn lifted 0.5 rad because the game tips them down 0.5 at rest, `ClawL` / `ClawR` at the shoulders. Pale, tinted per crab |
| critter_star_arm, critter_star_body | centre of the starfish | arm reaches -z | The game turns five arms round the body and tints them |
| critter_snail | on the ground | head -z | |
| critter_clam | middle, on the ground | hinge +z | `Lid` hinges at (0, 0.03, 0.06); pale, tinted per clam |
| tiki_totem_1_w, _1_f, _2_w, _2_f, _3_w, _3_f | foot, 0.3 below the ground line | faces +z | Carved posts with one, two or three faces; `_w` has wings at the top, `_f` a crest of feathers. `Tiki.totem` picks by face count and seed and stretches to height |
| tiki_lintel | middle | faces +z | The gate beam, 5.6 wide; stretched to width |
| tiki_hut_big, tiki_hut_small | middle of the floor | door +z | Thatched huts on stilts |
| tiki_drum | middle of the bottom | | Radius 0.4, 0.85 high; stretched to size |
| tiki_canoe | middle of the hull bottom | bow +x, outrigger +z | 5.7 long; mirrored in z for the other side |
| tiki_stone_head | middle of the bottom | faces +z | The great stone face at the shrine |
| tiki_stone_post | middle of the bottom | faces +z | 2.4 high, a flame bowl on top; stretched to height |
| afind_<kind> | on the ground, middle | any | One model per area find (scallop, cowrie, bottlemsg, coconut, obsidian, casings, dogtag, helmet, flipflop, pearl, blackpearl, cannonball, flintlock, spyglass, goldbar, porthole, rum, biscuits, sextant, captcap, coal, divehelmet, astrolabe, phone, sunglasses, reel); `AreaFinds.model` uses it when there is no library model |
| fort_gannet_arms | shop floor, middle (island 55.4, STORE_Y, 9) | false front and door face -x | The gunsmith's with porch, awning, roof, interior shelves, racks of long guns, counter and the stuffed gannet; the game keeps its colliders, lamp light, kit props and the notice board |
| fort_battery | floor, middle | slit +x, blast door -x | The casemate, gun, shells, table, blast door, sandbags and the grassed roof; sunk foundations become `fort_footing` |
| fort_tower | foot, middle | ladder -x | Platform 7.5 up, roof and searchlight; `Fort.tower` stretches the legs to the ground |
| fort_radio_mast | foot | | 22 m lattice with aerials and the red lamp; the game keeps the guy wires and the light |
| fort_radio_shed | floor, middle | door +z | 2.6 by 2.0 |
| fort_guy_anchor | middle of the bottom | | Concrete block with an eye, where each guy wire ends |
| fort_nissen_hut | slab top, middle | runs along x, drums along +z | 11 long, radius 2.9 |
| fort_flagpole | foot | | 10 m staff on its block; the waving flag is the game's |
| fort_gun_pit | pit floor, middle | way in just short of +x | Sandbag ring 2.6 out and the twin gun |
| fort_picket | at the ground line | | Angle-iron wire picket, 0.3 buried |
| fort_hedgehog | middle of the bottom | | Crossed at 0.75 up |
| fort_footing | middle | | A 1 m concrete block, stretched to each sunk foundation |
| isl_board | middle of the top face | runs along z | Jetty board 0.24 by 0.07, 1 long; stretched to length |
| isl_post, isl_post_carved | top of the post | | 6 m long downwards; radius 0.12 (plain) and 0.17 (lashed, red band 0.25 down) |
| isl_log | middle | along z | Radius 0.15, 1 long; stretched |
| isl_bollard | foot | rope trails off +x | Iron bollard on the concrete jetty |
| isl_driftwood_1, _2, _3 | middle, on the ground | along x | Bleached branch 4 long; scaled to length |
| isl_torch | at the ground line | | Pole 0.3 under the ground, straw cup at 1.85; the flame is the game's |
| isl_brazier | middle of the bottom | | Stone bowl 1.2 high; the fire is the game's |
| isl_step | middle, 0.05 under the tread | rises along z | 2.8 wide, 1 long; stretched to the step's run |
| isl_flagstone | middle | | 1.3 by 1.1 paving stone, 0.16 thick |
| coral_branching_1-3, coral_brain_1-2, coral_table_1-2, coral_fan_1-3, coral_sponge_1-2, coral_anemone_1-2 | on the seabed, middle | fans lie in the xy plane | Pale, about the size of the game's own coral heads; `SeafloorArt.coral_model` takes the mesh and tints its material per colour variant for the gardens and the wreck growth |
| sb_boiler | middle | axis along y, furnace end +y | 3 long, radius 1.6; the trench tips it over as before |
| sb_spar_1, sb_spar_2 | middle | along z | Wooden (1) and iron (2) spar, 1 long, radius 0.35; stretched between the trench walls |
| sb_ribs | keel middle | along x | Keel and ribs of a wooden hull, 18 long |
| sb_trawler | the trawler's own frame | bow +x, deck at 3.5 | Deck, wheelhouse, gantry, net drum, mast and name; the hull shell stays the game's |
| sb_galleon_castle | the galleon's frame | bow +x | Decks, stern castle, windows, carving, lantern, wales and the snapped mizzen for the stern half; the hull shell, fallen main mast and kit props stay the game's |
| sb_galleon_bow | the bow half's frame | | Wales, gun ports, the snapped bowsprit |
| cal_engine_room | ship space | bow +x | Engine, boiler, furnaces, uptake, gauges, pipes and telegraph; the floor, platforms and colliders stay the game's |
| cal_fittings | ship space | bow +x | Wheel, binnacle, telegraphs, chart table, galley, mess, bunks, funnel, davits, the fo'c'sle bunks, windlass, chain and bitts |
| cal_rig | ship space | bow +x | Foremast with crosstrees, derrick, shrouds and ratlines; the main stump and its fallen top |
| cal_screw | ship space | bow +x | Propeller and rudder |
| cal_tread | middle | | Checker-plate stair tread 1 by 1, 0.05 thick; stretched per step |
| shell_calloway | ship space | bow +x | Hull plating with lap edges and rivets, decks planked or plated, bulkheads, deckhouse walls with window and door frames, engine-room floor and platforms, stairs' stringers, rails and ladders, coal |
| shell_galleon, shell_galleon_bow | the galleon's frame / the bow half's frame | bow +x | Carvel planked hull halves with caulked seams, butts and trenails; the fallen main mast with its hoops |
| shell_trawler | the trawler's frame | bow +x | Welded hull with rubbing strake and bilge keels |
| shell_wedged_bow | the bow's own frame | bow +x | Riveted iron bow with hawse pipes |
| shell_jetty_7, shell_jetty_9 | island site space | jetty along +x | Palm Key's stringers and rope rail; Fort Gannet's slabs, piers, weed bands and rail |

The shell_* models stand in for the plain shapes `Props.shell_meshes()` lists under a builder's node, in that order; each was built from a dump of that same list, so its surfaces lie on the colliders, which stay the game's own. Their surfaces are named m0, m1...: `Props.shell_swap()` gives each the game material of the shapes it replaces (the tiling textures, at their usual sharpness) times the model's vertex colours for wear. Rebuild one after any change to the shapes it replaces.
| anchor | crown, y = 0 | arms along x | |
| ships_wheel | foot of the stand | helmsman at +z | `Wheel` spins about its own z |
| crane_hook | throat of the hook | | rope joins at y = 0.95 |
| crane | base, y = 0 | boom -z | `Turret` turns about y. `Boom2` to `Boom5` and `Tip` slide along -z, see below. The cab is an empty shell for the seat, sticks and needles |
| crane_cab | same origin as the game's `Cab` node, floor at y = 0.1 | operator faces -z | `StickL` and `StickR` tilt about their feet. Dials are printed for the game's needles, with empty sockets for the two lamps; the fish hangs from the roof as before |
| shotgun | the grip | muzzles -z | 1.14 m long, muzzles at (0, 0.047, -0.84). Lies on round pegs (38 mm) whose tops are at y = -0.039, z = 0.07 under the wrist and y = 0.028, z = -0.57 under the barrels |
| sea_chest | bottom centre, y = 0 | +z | 1.10 x 0.74 x 0.65 m with the handles; the body is 1.0 x 0.58. Name painted on the front, lid shut |
| rig_bin | bottom centre, y = 0 | -z | Rigging bin on deck: 1.4 x 0.62 x 0.62 m, open top (lid modelled propped back), inside floor at y = 0.095. The game puts the spare sling coils (x < 0) and cable reels (x > 0) inside and a chalk tally above the back edge |
| cash_register | bottom centre, y = 0 | +z (keys and price window) | 0.58 x 0.66 x 0.46 m, crank included. For the shop counter |
| crane_rigging | each piece has its own | | Loose pieces for `scripts/art/rigging.gd` and `rig_point.gd`: `Ring` and `JoinLink` hang from the inside of their tops; `Link` repeats every 0.088 m; `ChainEnd` and `WireEnd` grip the load's eye with the leg going up +y (they bear at y = 0.005 and -0.006); `Wire` is 1 m along y; `WireTop` hangs down from its eye; `BarTube` is 1 m along z; `BarEnd` has eyes at y = 0.18 and -0.18, `BarMid` one at -0.191; `PadEye` (bolted plate) and `EyeBolt` (thin edges) have the middle of the eye at the origin, the hole along z and their base at y = -0.118 |
| shop_stand | bottom centre, y = 0 | +z (slate) | 0.92 x 0.93 x 0.92 m. Goods stand at y = 0.93; the slate for the name and price is 0.78 x 0.31 m, centred at y = 0.6 |
| gun_rack | middle of the board, against the wall | +z into the room | Made for the shotgun: turn the gun -90 degrees about y and put it at (-0.25, 0.02, 0.12) in the rack's own space |
| excavator | ground under the turntable | +z | `House` turns about y; `Boom`, `Stick`, `Bucket` turn about x; nested in that order |
| drone_orange, _blue, _red, _green | bucket rim | -z | `Rotor0`-`Rotor3` spin about y, `Claw` swings, `Eye` slides, `Light` blinks, `Loot` (inside `Claw`) shows when it's carrying |
| whale | belly, y = 0 | -z | `FinL` (-x), `FinR` (+x), `BrowL`, `BrowR`, `Tail`; show one of `MouthHappy` / `MouthGlum` |
| barge_hull | barge origin | bow +z | hull, steel deck edge, tyres, rails, a blank name board across the stern (face centre (0, 1.31, -8.146), 6.96 x 0.6, leaning out 13.3 degrees) with the port painted under it. `BowRail` is separate so it can be hidden when the bow is extended |
| barge_deck | centre of one panel, y = 0 is the deck plane | | 4.75 x 3.875 m of planks. Lay 2 across and 4 along: x = -2.375, 2.375 and z = -5.8125, -1.9375, 1.9375, 5.8125. Turn every other one 180 degrees |
| barge_wheelhouse | middle of the deck under it, (-2.9, deck, -2.25) on the barge | bow +z | Walls 3.4 m across by 4.3 m long, starboard-stern corner cut off from (1.7, -0.45) to (0.05, -2.15) so the crane cab can swing past. Door to starboard, z 0.83 to 1.98 (1.15 m clear). `Curio00` to `Curio08` are empty spots in one glass-fronted case hung on the stern wall (centre x -0.55), +z out of the case, each about 0.27 wide, 0.33 high and 0.26 deep: three rows of three from the top down, port to starboard. The port wall beside it is left clear for the sea chest |
| barge_bow_5, barge_bow_9 | barge origin | bow +z | the 5 m and 9 m deck extensions, starting at z = 8, with hull, rails, lights and markings. Hide `BowRail` on the hull. Rail gap at x 1.5 to 4.5 for the ramp |
| barge_bow_ramp | hinge, y = 0 | runs out along +z | 2.9 x 6.2 m, for the excavator |
| barge_gangplank | hinge | runs out along +x | same 6.6 x 3.0 m as the ramp collider |
| mud_heap_a to _d | ground, y = 0 | any | dug-out mud, 1.2 to 2 m across. Scale y with the depth of the hole |
| find_* | ground, y = 0 | | the fourteen small finds, named after their kind |
| sailor_pete, _mags, _bill, _sue, _gus, _ned, _dot, _crumbs | between the feet, y = 0 | -z | the crew, skinned. See below |
| hat_beanie, _captain, _souwester, _bandana, _bowler, _cone, _bucket, _tricorn, _bicorne, _diving | middle of the brow line | -z | goes under a sailor's `HatMount` with no offset |
| pet_parrot, pet_gull, pet_crab | feet, y = 0 | -z | parrot under `PerchR`, gull under `PerchL`, crab on top of the hat |

## Crane boom

`Boom1` stays put. As modelled the boom is 4 m long. For a boom of length L,
with d = L - 4, move each piece from its starting place by

    Boom2.z -= d * 0.25
    Boom3.z -= d * 0.5
    Boom4.z -= d * 0.75
    Boom5.z -= d
    Tip.z   -= d

Each section is 4.4 m long, so they still overlap at the full 20 m.

## The crew

Short and stout caricatures, 1.28 m (Dot) to 1.80 m (Crumbs), hats not included. Pete, Sue and Ned have the peg
leg, always on their right (+x). Left is -x.

Bones: `Hips > Spine > Chest`, `Chest > Neck > Head > Jaw, EyeL/R, LidUpL/R,
LidLowL/R`, `Chest > ShoulderL/R > ArmL/R > ForeL/R > HandL/R`, `Hips >
ThighL/R > ShinL/R > FootL/R`. The rest pose stands with the arms hanging
and the right hand closed round a shaft. A positive turn about x swings a limb
forward; knees bend with a negative one, the jaw opens with a negative one (to
about -0.4) and the upper lids shut at -0.5.

Meshes: `HeadSkin`, `Body`, `Arms`, `Legs`, so your own head can be hidden in
first person. `Patch`, `Monocle`, `Hoops` and `GoldTooth` are fitted to each
face; show the ones being worn and hide the rest.

Mounts: `HatMount` (scaled to the head, so every hat fits everybody), `PerchL`,
`PerchR`, and `GripL`, `GripR` in the fists, with y running along the shaft
towards the thumb.

## Shop display pieces

`shop_TRACK_N` is what stands on the shop's display for tier N of that upgrade,
counted from 1. All of them rest on y = 0 with the origin at the bottom centre
and face +z. Nothing on them moves. They're made for a 0.9 x 0.9 m stand top.

| File | What it is | Width x height x depth, m |
|---|---|---|
| shop_bag_1 | Duffel bag | 0.82 x 0.45 x 0.46 |
| shop_bag_2 | Fish crate on a strap | 0.66 x 0.56 x 0.45 |
| shop_bag_3 | Wheelbarrow | 0.90 x 0.45 x 0.36 |
| shop_shovel_1 | Sharpened spades, crossed on a rack | 0.55 x 0.86 x 0.20 |
| shop_shovel_2 | Steel spades, blades up | 0.51 x 0.90 x 0.23 |
| shop_shovel_3 | Water jet pump with hose and nozzle | 0.78 x 0.63 x 0.77 |
| shop_winch_1 | Greased gears and a grease pot | 0.72 x 0.48 x 0.33 |
| shop_winch_2 | Diesel winch | 0.84 x 0.60 x 0.39 |
| shop_winch_3 | Turbo winch | 0.88 x 0.48 x 0.47 |
| shop_crane_1 | Steel cable on a spool | 0.46 x 0.59 x 0.70 |
| shop_crane_2 | Hydraulic boost: ram and hoses | 0.90 x 0.29 x 0.42 |
| shop_crane_3 | Twin rams | 0.64 x 0.82 x 0.45 |
| shop_rig_1 | Two-leg sling | 0.50 x 0.80 x 0.46 |
| shop_rig_2 | Four-leg bridle | 0.57 x 0.84 x 0.57 |
| shop_rig_3 | Spreader bar | 0.89 x 0.79 x 0.43 |
| shop_barge_1 | Bow deck extension: plans and a scale model | 0.80 x 0.21 x 0.62 |
| shop_barge_2 | Heavy-lift deck: plans and a scale model | 0.86 x 0.32 x 0.72 |
| shop_excavator_1 | Little digger on a plinth | 0.62 x 0.49 x 0.80 |
| shop_tank_1 | Spare jerrycans | 0.80 x 0.57 x 0.41 |
| shop_tank_2 | Long-range tank | 0.84 x 0.55 x 0.37 |
| shop_tank_3 | Ocean bunker | 0.82 x 0.67 x 0.51 |
| shop_tide_1 | Tide tables | 0.54 x 0.62 x 0.40 |
| shop_tide_2 | Moon charts | 0.76 x 0.43 x 0.41 |
| shop_tide_3 | Harbourmaster's favour: sealed letter and rum | 0.62 x 0.48 x 0.62 |
| shop_magnet_1 | Magnet rake | 0.55 x 0.86 x 0.26 |
| shop_magnet_2 | Big magnet rake, on wheels | 0.80 x 0.66 x 0.42 |
| shop_luck_1 | Rabbit's foot | 0.56 x 0.26 x 0.45 |
| shop_luck_2 | Mermaid's comb | 0.56 x 0.44 x 0.32 |
| shop_sonar_1 | Sonar buoy | 0.51 x 0.86 x 0.51 |
| shop_sonar_2 | Metal detector | 0.86 x 0.69 x 0.32 |
| shop_sonar_3 | Side-scan sonar | 0.88 x 0.43 x 0.55 |
| shop_drone_1 | Bucket drone | 0.78 x 0.35 x 0.78 |
| shop_drone_2 | Grabby claw drone | 0.81 x 0.68 x 0.88 |
| shop_drone_3 | Second drone | 0.88 x 0.36 x 0.75 |
| shop_drone_4 | Drone swarm | 0.82 x 0.58 x 0.71 |
| shop_shells_1 | Box of shotgun shells | 0.56 x 0.37 x 0.50 |

## Landmark salvage

The five one-off pieces of old Saltmere, loaded by `salvage.gd` as `landmark_<kind>.glb`. All are centred on the origin, lie the way they're found in the mud and fill the salvage box in `KINDS`, with something solid to shackle to at each rigging point. A few barnacles stick out past the box by up to 5 cm.

| File | What it is | Box x, y, z in m | To stand it up in the town |
|---|---|---|---|
| `landmark_clock.glb` | Town clock face on its back: enamel dial facing +y, XII towards +x, III towards +z, a quarter to twelve, four keystones with iron eyes, mud on the -x +z side | 2.7 x 0.55 x 2.7 | `rotation = Vector3(0, 0, PI / 2)` faces it to -x with XII at the top |
| `landmark_statue.glb` | Mayor Gullet face up, head towards +z, plinth at -z with a brass plaque on +y | 1.4 x 1.1 x 3.8 | `rotation = Vector3(-PI / 2, PI / 2, 0)`, underside of the plinth 1.9 below the origin |
| `landmark_vault.glb` | Bank vault door, wheel on +y, hinge on -x, lettering with its top towards -z | 2.5 x 0.75 x 2.5 | `basis = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))` faces it to -x, right way up |
| `landmark_bandstand.glb` | Octagonal bandstand roof, post stubs underneath, lyre weathervane pointing along z | 3.4 x 1.5 x 4.8 | As it is; scale x by 1.41 for an even octagon |
| `landmark_bell.glb` | Saltmere Bell on its side, crown at -z, mouth at +z. `Clapper` is its own node, pivot (0, 0, -0.74), resting on the low side with a rolled page tied on | 2.1 x 2.1 x 2.6 | `rotation.x = PI / 2` hangs it mouth down; `Clapper.rotation.x = -0.374` hangs the clapper straight |

## Quay town

Buildings for `town_scene.gd`. Every one faces -x with its origin at the middle of the footprint on the ground, so it goes at the position the scene already uses with no turn. `_closed` is boarded up and grubby, `_open` has lit windows (they glow by themselves; add a lamp outside for light on the paving). No collision in the files.

| File | What it is | Footprint z x x, height in m | Notes |
|---|---|---|---|
| `town_pub_closed.glb`, `town_pub_open.glb` | The Barnacle: painted pub front, timbered upper floor, barnacle sign | 8 x 6, eaves 6.5, chimneys 10.7 | Bow windows stand 0.4 and the sign 1.5 out from the wall, the sign 4 m up |
| `town_museum_closed.glb`, `town_museum_open.glb` | Saltmere Museum: columns, pediment with an ammonite, steps | 8 x 7, 9.1 | Steps reach 1 m out from the wall |
| `town_bank_closed.glb`, `town_bank_open.glb` | Bank of Saltmere with a golden pig on the roof | 7 x 6.5, 8.9 | Round doorway for the vault door: middle 1.45 up, radius 1.06, face of the surround at x -3.39 |
| `town_office_closed.glb`, `town_office_open.glb` | Harbour master's office and clock tower | 7 x 6, vane 15.2 | Clock hole: middle 8.8 up, radius 1.33, 0.36 deep, outer edge at x -1.7. Stopped gears show until the clock covers them |
| `town_belltower_closed.glb`, `town_belltower_open.glb` | Bell tower: a stump in scaffolding, then the finished tower | 4.4 x 4.4 (scaffolding 5.7, ladder to x -3.4), vane 20.2 | Belfry floor 10.1, beam middle 13.7, hang the bell from 13.5 |
| `town_projects_board.glb` | Town Projects noticeboard, lettering included | 5.2 wide between posts, 4.2 | Eight bays for 1.1 x 0.85 plaques at x -0.12, y 2.05 and 1.05, z -1.8, -0.6, 0.6, 1.8 |

### Tools on the sailors

The bought tools as the crew carry them, picked by tier in `props.gd`.

| file | what | origin |
|---|---|---|
| held_shovel_1 to 3 | Sharpened spade, steel spade, water jet lance | tip of the blade or nozzle, handle going up +y, 1.33 to 1.39 m long |
| worn_bag_1 to 3 | Duffel, fish crate, barrow, for the sailor's back | middle of the back panel |
| worn_rake_1, worn_rake_2 | Magnet rakes, slung across the back | middle of the handle |

## Barge deck

| file | what | origin |
| --- | --- | --- |
| deck_crate_a, _b, _c | Cargo crates, 0.8 m: red, plain with straps, blue | middle of the bottom |
| deck_crate_small | Cream tea crate, 0.6 m | middle of the bottom |
| deck_rope | Mooring rope coil, 0.7 m across, 0.22 m high | middle, on the deck |
| deck_hose | Deck hose coil with brass nozzle, 0.67 m across | middle, on the deck |
| deck_bucket | Galvanised bucket and scrubbing brush, bucket 0.38 m high | middle of the bottom |
| deck_rack | Rack for three spare shovels, 1 m wide, front toward +z | middle, on the deck |
| deck_lamp | Stern lamp post; the light goes 2.45 m up, inside the cage | foot of the post |
