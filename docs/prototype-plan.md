# Prototype plan

The design doc's rule: prototype the two-person crane lift over the network first. If that's fun and stable, the game works. This doc tracks what that means in practice.

## Prototype 1: crane lift over the network (this branch)

**Question it answers:** is lifting a buried car with a friend fun, readable, and stable online?

In scope:

- Host / join over ENet (localhost, LAN, port-forward)
- Up to 4 sailors walking around the barge and mud
- Crane with swing, telescoping boom, winch, and a hook on a springy rope
- One buried car with suction: dig to expose the tow ring and lower the pull weight
- Crane capacity (2 t) vs. suction + weight, with a stalling winch when it's too stuck
- Spotter can grab the hook and walk it to the tow ring; clip and unclip
- Hand signals (UP / DOWN / LEFT / RIGHT / STOP / WIGGLE IT)
- Drop zone on deck pays out, and a new car gets buried
- Salty sailor barks on the big moments, small junk finds while digging

Out of scope: tide timer, shop, upgrades, selling, saving, Steam, art, audio.

**Done when:** two people on two PCs dig out and land three cars in a row without anything glitching badly, and someone laughs at least once.

### Feel knobs worth playing with

| What | Where | Now |
|---|---|---|
| Crane capacity | `crane.gd` `CAPACITY_KG` | 2000 |
| Swing / boom / winch speed | `crane.gd` | 0.55 rad/s, 2 m/s, 1.6 m/s |
| Rope bounciness | `crane.gd` `ROPE_K_PER_KG`, `ROPE_C_PER_KG` | 88, 10 |
| How stuck the car starts | `salvage.gd` `MAX_SUCTION_KG` | 4800 |
| Dig per shovelful / cooldown | `world.gd` `DIG_PER_SHOVEL`, `DIG_COOLDOWN_MS` | 3.5%, 300 ms |
| Where the tow ring is | `salvage.gd` `attach_local` | front bumper |
| Small find chance | `world.gd` `request_dig` | 18% |

With the current numbers one digger needs about 24 shovelfuls before the crane can rip the car free, two diggers about 12 each.

## Prototype 2: Steam and four players

- Swap ENet for GodotSteam's `SteamMultiplayerPeer` behind `net.gd`
- Steam lobby, invite from friends list, join-in-progress
- Test with four people on separate connections; watch bandwidth with several loose objects
- Sleep resting bodies and stop sending them in snapshots

## Prototype 3: the tide loop

- High tide planning, fast-forward, a timed low-tide window
- A second item type (two-strap lift) and a pile of small finds to sweep up
- Hand carrying for light and medium items, shared carrying for heavy ones
- Selling at the dock and the first upgrade (faster winch)

After that the plan in the design doc takes over: gray-box zones, then the vertical slice.

## Known rough edges

- Sailors and props are gray boxes built in code.
- When someone joins, there can be a few "node not found" errors in the output for a split second while their world catches up. Harmless.
- The operator's camera is free-look from the cab seat; no dedicated crane camera yet.
- Hanging the car off its front bumper makes it dangle nose-up. That's on purpose, but if it's more annoying than funny, move `attach_local` toward the roof.
