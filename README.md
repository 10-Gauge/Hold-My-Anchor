# Hold My Anchor

A laid-back, foul-mouthed co-op salvage game for 1-4 players. Plan at high tide, race the sea at low tide, and haul home as much junk as your crew can lift.

This repo is currently **Prototype 1: the two-person crane lift**. One crew, one barge, one stubbornly buried car. If lifting that car together is fun over the network, the game works.

## Requirements

- [Godot 4.6](https://godotengine.org/download) (standard build, not .NET)
- That's it for now. Steam comes in a later prototype.

## Running it

1. Open Godot, click **Import**, and pick this folder's `project.godot`.
2. Let it finish importing the first time (it builds its script cache).
3. Press **F5** to play.

### Two players on one PC

In the editor, open **Debug > Customize Run Instances...**, tick **Enable Multiple Instances**, set it to 2, and give them these launch arguments:

| Instance | Arguments |
|---|---|
| 1 | `-- --host --name=Gus` |
| 2 | `-- --join=127.0.0.1 --name=Mags` |

Press F5 and two windows open, already connected.

### Two players on two PCs

- Host clicks **Host a barge**.
- Friend types the host's IP and clicks **Join**.
- On the same Wi-Fi, use the host's local IP (e.g. `192.168.1.20`). Over the internet the host needs to forward UDP port **24680** for now. Steam's relay replaces all of this later.

## How to play the prototype

The car is half-buried in the mud in front of the barge. Getting it onto the yellow drop zone on deck pays $600, then the mud coughs up another one.

1. **Dig.** Walk down the ramp to the car and click to shovel. The prompt shows how stuck it is versus what the crane can pull. Dig enough and the tow ring shows up. Two diggers go twice as fast, and you'll turn up some small junk while you're at it.
2. **Crane.** One sailor climbs into the cab (E). A/D swings, W/S runs the boom in and out, R hauls in, F pays out.
3. **Spot.** The other sailor guides the hook. Walk up to it and press E to grab it, walk it to the tow ring, and press E again to clip it on. Hand signals on 1-6 (UP, DOWN, LEFT, RIGHT, STOP, WIGGLE IT) pop up over your head and on the operator's screen.
4. **Haul.** Reel in. If the winch stalls, the car's still too stuck, so keep digging. Once the mud lets go, swing it over the deck and lower it onto the drop zone.
5. **Unclip.** Operator presses X to let go, or the spotter unclips with E. The car has to be sitting still in the zone, unclipped, to count.

| Key | On foot | In the cab |
|---|---|---|
| WASD | Move | A/D swing, W/S boom |
| Mouse | Look | Look |
| Space | Jump | |
| E | Grab hook / clip / unclip / enter cab | Climb out |
| Left click | Dig | |
| R / F | | Haul in / pay out |
| X | | Let go of the load |
| 1-6 | Hand signals | Hand signals |
| Esc | Free the mouse | Free the mouse |
| F10 | Leave the session | Leave the session |

## Project layout

```
main.tscn / scripts/main.gd   title menu, input map, session start/stop
scripts/net.gd                autoload: hosting, joining, crew roster
scripts/world.gd              test zone, host-side rules, snapshots, HUD
scripts/crane.gd              turret, boom, winch, rope and hook physics
scripts/salvage.gd            buried salvage: suction, digging, tow ring
scripts/player.gd             sailors: movement, actions, hand signals
scripts/build.gd              gray-box mesh helpers
tests/crane_lift_test.gd      headless end-to-end lift test
docs/prototype-plan.md        what this prototype is for and what's next
```

Everything is built in code for now so it's easy to diff and review. Scenes and real art come once the feel is right.

## Networking model

The host's game is the source of truth. Each sailor moves themselves and broadcasts their position. Everything physical (crane, hook, car) is simulated only on the host; the crane operator sends their stick input and everyone gets a 20 Hz snapshot that's smoothed on their end. Digging, clipping, and climbing into the cab are requests the host checks and approves.

The transport is ENet today. `scripts/net.gd` is the only place that knows that, so switching to Steam P2P is a contained change.

## Automated checks

Every push runs the **Headless checks** workflow on GitHub Actions:

- imports the project (any script that fails to compile shows up here or in the next steps),
- runs `tests/crane_lift_test.gd`, which digs the car out, clips on, hauls it free, swings it over the deck, lowers it, unclips, and checks the payout,
- starts a host and a client on the same runner and checks they connect without script errors.

Run the lift test yourself with:

```
godot --headless --path . -- --host --autotest
```
