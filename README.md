# Hold My Anchor

A laid-back, foul-mouthed co-op salvage game for 1-4 players. Plan at high tide, race the sea at low tide, and haul home as much junk as your crew can lift.

This repo is currently an early prototype: one crew, one barge, the tide loop, a handful of salvage types, small finds and a shop. It's here to prove that hauling junk out of the mud together is fun over the network.

## Requirements

- [Godot 4.6](https://godotengine.org/download) (standard build, not .NET)
- The Steam client, running and logged in, to play over the internet with friends. Without it the game falls back to IP connections.
- [GodotSteam](https://godotsteam.com) 4.23.2 (MIT) is bundled in `addons/godotsteam` for 64-bit Windows and Linux, so there's nothing extra to install.

## Running it

1. Open Godot, click **Import**, and pick this folder's `project.godot`.
2. Let it finish importing the first time (it builds its script cache).
3. Press **F5** to play.

From the title screen:

- **New Game** names your barge, makes a save, and hosts it. Friends can join any time.
- **Continue** / **Load Game** picks up a save where you left off.
- **Join a Friend** connects to someone else's game.
- **Settings** covers graphics, audio, controls and gameplay.

### Two players on one PC

In the editor, open **Debug > Customize Run Instances...**, tick **Enable Multiple Instances**, set it to 2, and give them these launch arguments:

| Instance | Arguments |
|---|---|
| 1 | `-- --host --name=Gus` |
| 2 | `-- --join=127.0.0.1 --name=Mags` |

Press F5 and two windows open, already connected.

### Playing with friends over Steam

- Friends who don't use Godot can grab the latest Windows build from the [playtest release](https://github.com/10-Gauge/Hold-My-Anchor/releases/tag/playtest). It's rebuilt on every push to this branch.

- Everyone needs Steam running and logged in, and the two of you need to be Steam friends.
- Host starts a **New Game** or **Continue**. That opens a friends-only Steam lobby.
- Invite friends from the Esc menu (**Invite Friends**), or they can pick **Join a Friend** and click your name, or right-click you in their Steam friends list and choose **Join Game**.
- Connections go through Steam's relay, so nobody forwards ports.
- Until the game has its own Steam App ID it runs as Valve's public test app (480, "Spacewar"), so Steam will show you as playing Spacewar. Both of you need a copy of the game running for the in-game list and invites to work.

### Without Steam (same network)

- Friend picks **Join a Friend**, types the host's IP, and clicks **Row out**.
- On the same Wi-Fi, use the host's local IP (e.g. `192.168.1.20`). Over the internet the host would need to forward UDP port **24680**.
- `--host` on the command line always hosts this way, and `--no-steam` turns Steam off entirely.

## How to play the prototype

Every round is one tide.

- **High tide.** The barge floats and nothing's reachable. Take the wheel inside the wheelhouse (E) and sail somewhere, then ring the tide bell (E) when the crew's ready.
- **Low tide.** The sea drains away for 12 minutes (longer with upgrades, or double with the host's Slack Tide setting). Three pieces of salvage are buried within crane reach: a rusty car, an upright piano, a ship's safe, a vending machine or a sunken rowboat. Small finds glint all over the mud. The sea starts creeping back with a minute's warning.
- **Flood.** Anyone still on the mud gets plonked back on deck, the crew gets a tide report, and anything half-dug stays put for next time. Nothing is ever lost.

Hauling something big:

1. **Dig.** Walk down the ramp and click to shovel. The prompt shows how stuck it is versus what the crane can pull. Each big piece has a few hook points (2 to 4) that show up one at a time as you dig. More diggers go faster, and you'll turn up bits of junk while you're at it.
2. **Crane.** One sailor climbs into the cab (E). A/D swings, W/S runs the boom in and out, R raises the hook, F lowers it.
3. **Spot.** Another sailor guides the hook. Walk up to it and press E to grab it, walk it to a hook point, and press E again to clip it on. Hand signals on 1-6 (UP, DOWN, LEFT, RIGHT, STOP, WIGGLE IT) pop up over your head and on the operator's screen.
4. **Rig.** With a sling set from the shop, walk to another hook point on the load and press E to rig a sling to it (E again takes it off). More slings break the mud's grip sooner, and slings either side of the middle lift it level. Hung off one point it swings and tips. The spreader bar keeps a rigged load from wobbling.
5. **Haul.** Reel in. If the winch stalls, it's still too stuck, so keep digging. Cars and boats come up full of mud and weigh more until it pours out, so hold them up for a few seconds. Once the mud lets go, swing it over the deck and lower it onto the yellow drop zone.
6. **Unclip.** Operator presses X to let go, or the spotter unclips with E. It has to be sitting still in the zone, unclipped, to pay out. Set it down the right way up for a 20% tidy-work bonus. Safes sometimes have cash inside.

Small finds get picked up by looking at them and pressing E. Your bag holds 6 to start; walk up to the **FINDS** crate by the wheelhouse and they tip in for cash. The crate fills up over the whole voyage. Every big haul that pays out gets cut up and thrown on the **junk heap** on the foredeck, so the barge slowly turns into a floating scrapyard.

The shop is a walk-in store on the harbour dock: drop the ramp with the lever, walk up to any item on display to see what it does and what it costs, and press E to buy. It sells twelve upgrade tracks for the whole crew: bigger bags, better shovels, a faster winch, crane capacity, rigging (two-leg sling, four-leg bridle, spreader bar), a longer low tide, a magnet rake, lucky charms, a sonar buoy (more finds per tide), a **bigger barge**, a bigger **fuel tank** and **salvage drones**. The bigger barge lengthens the bow with a steel heavy-lift deck (5 m, then 9 m) with its own drop zone and a longer crane boom, and once it's fitted the flats start giving up huge pieces off the stern, right under the crane: a trawler's wheelhouse, then a whole bus. Drones fly out on their own at low tide, grab small finds off the mud and drop them in the crate (one drone, then a claw that carries three, then a second drone, then a swarm of four).

**Sailing.** The barge sails for real across one open sea. Step inside the wheelhouse and take the wheel (E): W and S ring the engine telegraph through astern, all stop, slow, half and full ahead, A and D steer, and X drops the anchor once you're over a spot's anchorage. M opens the sea chart for anyone, showing where the barge is and which way she's pointing; mark a course there and the helmsman gets a heading and distance for it. Every spot has a lit marker buoy with its name to steer for, there's land to run aground on, and a sea mist rolls in between spots. Under way she rolls and pitches on the swell and leaves a foaming wake. Spots pay more the further they are from the fuel dock: Mudlark Bay (home), Bonehulk Shoal (opens after 3 big hauls), Rustbucket Reach (8) and Saltmere Edge (15). Half-dug salvage stays where you left it until you sail back.

**Fuel.** The engine burns diesel, a trickle at idle and a lot at full ahead. A big gauge on the outside of the wheelhouse and a small one on the console show what's left, and the crew gets warned at a quarter tank and when it's nearly gone. The dock fills the tank whenever you tie up (as far as you can pay; a broke crew gets a free splash). Run dry and the crew rigs a tarp sail that crawls along at about 2 knots, or the helmsman can radio the harbour tug (R) for an instant tow home with a hefty fee that grows the further out you are. Bigger tanks from the shop reach the richer spots.

**Old Saltmere and the ending.** There's a drowned town out past the early spots. Landing big salvage turns up pages of the Ledger, the town's old harbour book; there are twelve, and five of them only come with Saltmere's landmarks: the clock, the statue, the bandstand, the vault and the great bell. Money from salvage also pays for eight rebuilding projects on the quay, the bell tower last. Two far spots need more than money: High Street opens with the second fuel tank and seven pages, and Bell Tower Deeps, where the bell lies, needs the third tank, the bigger barge and eleven pages. With all twelve pages found and the tower rebuilt, pull the bell rope on the quay: the bell rings, the town turns out and the credits roll. The voyage carries on afterwards with storm season and the goals in the captain's log.

Bought shovels, bags and the magnet rake show on every sailor, so you can see what the crew owns.

Now and then a **whale** gets stranded on the flats. Splash it with E to keep it happy, then get the whole crew behind it and shove it back to the sea. More sailors push much faster. Saving one pays big and everyone gets a whale-tooth necklace.

**Gulls.** At low tide a flock of seagulls circles the flats. Every so often one picks a sailor out on the mud and dives at their head. Run sideways and it'll usually miss. They also drop their business on you, deck included, which leaves a splat on your screen and on your hat. Pecks cost a bit of health. Lose it all and you're knocked out for a few seconds, then wake up on deck with nothing lost. The first-aid box on the front of the wheelhouse patches you up for $5 (free if the crew's broke).

Somewhere in the metal salvage (cars, safes, vending machines) there's an **old rusty shotgun**. Once it turns up it hangs on the gun rack by the wheelhouse. Grab it with E, click to fire, and clear the gulls out for the rest of the tide. They're back next tide.

The flats are alive, too: crabs scuttle about and run sideways from sailors, starfish flex, snails creep along and clams snap shut when you walk past.

Sound effects are all made in code when the game starts: digging, coins, the bell, the winch, gulls and waves. The music is folk and fiddle tracks by Kevin MacLeod (incompetech.com, CC BY 4.0, see `music/CREDITS.md`), with something more frantic for the last minute of a low tide.

| Key | On foot | In the cab |
|---|---|---|
| WASD | Move | A/D swing, W/S boom |
| Shift | Sprint | |
| Mouse | Look | Look |
| Space | Jump | |
| E | Grab hook / clip / unclip / enter cab / ring bell / shop | Climb out |
| Left click | Dig | |
| R / F | | Raise / lower the hook |
| X | | Let go of the load |
| 1-6 | Hand signals | Hand signals |
| Esc | Menu (save, settings, leave, quit) | Menu |

## Saves and settings

- **Saves** belong to the host. They hold the crew's money, upgrades, tide count and whatever's still half-dug. They autosave every 2 minutes, after every haul and purchase, at the end of every tide, and when the host leaves or quits, and you can save by hand from the Esc menu. Each save is a JSON file in Godot's user folder (`%APPDATA%\Godot\app_userdata\Hold My Anchor\saves` on Windows), written to a temp file first with the previous version kept as `.bak`.
- **Settings** are per PC, in `settings.cfg` in the same folder:
  - Graphics: window mode, V-Sync, frame rate cap, render scale, anti-aliasing, shadows, effects, sailor outlines, field of view
  - Audio: master, music, sound effects, sailor voices (there's no audio in the game yet, but the sliders and buses are ready for it)
  - Controls: mouse sensitivity, invert Y
  - Gameplay: sailor name, sailor language (salty, bleeped or clean), control hints on/off, Slack Tide (host only, doubles the low tide)

## Project layout

```
main.tscn / scripts/main.gd   input map, title/pause menus, session start/stop
scripts/settings.gd           autoload: settings file, applying them, language filter
scripts/saves.gd              autoload: save slots
scripts/net.gd                autoload: hosting, joining, crew roster
scripts/ui/                   title screen, pause menu, settings screen, shared UI look
scripts/world.gd              tide cycle, host-side rules, snapshots, save data
scripts/finds.gd              small finds scattered on the mud each tide
scripts/upgrades.gd           shop upgrade tracks and prices
scripts/ui/hud.gd             money, tide timer, bag, prompts, tide report
scripts/ui/shop_menu.gd       the shop board
scripts/art/                  props, scenery, particles, title backdrop
scripts/crane.gd              turret, boom, winch, rope and hook physics
scripts/sites.gd              salvage spots you can sail to
scripts/salvage.gd            buried salvage kinds: suction, digging, rigging points, mud inside, models
scripts/player.gd             sailors: movement, actions, hand signals
scripts/build.gd              gray-box mesh helpers
tests/crane_lift_test.gd      headless end-to-end test of a full tide
tests/screenshots.gd          renders a set of screenshots for CI
docs/prototype-plan.md        what this prototype is for and what's next
```

Everything is built in code for now so it's easy to diff and review. Scenes and real art come once the feel is right.

## Networking model

The host's game is the source of truth. Each sailor moves themselves and broadcasts their position. Everything physical (crane, hook, salvage, tide) is simulated only on the host; the crane operator sends their stick input and everyone gets a 20 Hz snapshot that's smoothed on their end. Digging, clipping, and climbing into the cab are requests the host checks and approves.

With Steam running, sessions go over GodotSteam's `SteamMultiplayerPeer` on a friends-only lobby (`scripts/steam_link.gd`). Otherwise they use ENet. `scripts/net.gd` picks the transport; nothing else knows which one is in use. The Steam App ID lives in `SteamLink.APP_ID`.

## Automated checks

Every push runs the **Headless checks** workflow on GitHub Actions:

- imports the project (any script that fails to compile shows up here or in the next steps),
- runs `tests/crane_lift_test.gd`, which rings in a low tide, digs a car out, clips on, hauls it free, swings it over the deck, lowers it, unclips, checks the payout, picks up and stashes a small find, buys an upgrade, lets the drones fetch some finds, shoves a whale back to sea, gets pecked, pooped on, patched up and knocked out by gulls, then takes the shotgun and drops one, lets the tide come back in, then checks a save round trip and the language filter,
- starts a host and a client on the same runner and checks they connect without script errors,
- makes a new save, quits, and continues it.

Run the lift test yourself with:

```
godot --headless --path . -- --host --autotest
```
