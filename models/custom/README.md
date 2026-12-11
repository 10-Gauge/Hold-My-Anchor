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
| bus | centre | -z, door +x | |
| trawler_wheelhouse | centre | bow windows -z | hollow; ships_wheel fits at (0, -0.75, -0.5), scale 0.9 |
| rowboat | keel, y = 0 | bow +z | |
| anchor | crown, y = 0 | arms along x | |
| ships_wheel | foot of the stand | helmsman at +z | `Wheel` spins about its own z |
| crane_hook | throat of the hook | | rope joins at y = 0.95 |
| crane | base, y = 0 | boom -z | `Turret` turns about y. `Boom2` to `Boom5` and `Tip` slide along -z, see below. The cab is an empty shell for the seat, sticks and needles |
| crane_cab | same origin as the game's `Cab` node, floor at y = 0.1 | operator faces -z | `StickL` and `StickR` tilt about their feet. Dials are printed for the game's needles, with empty sockets for the two lamps; the fish hangs from the roof as before |
| shotgun | the grip | muzzles -z | 1.14 m long, muzzles at (0, 0.047, -0.84). Lies on round pegs (38 mm) whose tops are at y = -0.039, z = 0.07 under the wrist and y = 0.028, z = -0.57 under the barrels |
| gun_rack | middle of the board, against the wall | +z into the room | Made for the shotgun: turn the gun -90 degrees about y and put it at (-0.25, 0.02, 0.12) in the rack's own space |
| excavator | ground under the turntable | +z | `House` turns about y; `Boom`, `Stick`, `Bucket` turn about x; nested in that order |
| drone_orange, _blue, _red, _green | bucket rim | -z | `Rotor0`-`Rotor3` spin about y, `Claw` swings, `Eye` slides, `Light` blinks, `Loot` (inside `Claw`) shows when it's carrying |
| whale | belly, y = 0 | -z | `FinL` (-x), `FinR` (+x), `BrowL`, `BrowR`, `Tail`; show one of `MouthHappy` / `MouthGlum` |
| barge_hull | barge origin | bow +z | hull, steel deck edge, tyres, rails, name on the stern. `BowRail` is separate so it can be hidden when the bow is extended |
| barge_deck | centre of one panel, y = 0 is the deck plane | | 4.75 x 3.875 m of planks. Lay 2 across and 4 along: x = -2.375, 2.375 and z = -5.8125, -1.9375, 1.9375, 5.8125. Turn every other one 180 degrees |
| barge_wheelhouse | middle of the deck under it, (-2.9, deck, -2.25) on the barge | bow +z | Walls 3.4 m across by 4.3 m long, starboard-stern corner cut off from (1.7, -0.45) to (0.05, -2.15) so the crane cab can swing past. Door to starboard, z 0.83 to 1.98 (1.15 m clear). `Curio00` to `Curio23` are empty spots on the shelves, +z out of the shelf, each at least 0.27 wide, 0.34 high and 0.26 deep. One corner cabinet, four rows of six from the top down; in each row the first two are to port, the third is on the diagonal corner and the last three are across the stern |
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
