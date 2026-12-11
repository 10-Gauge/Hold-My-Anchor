class_name Barks
extends RefCounted
## What the sailors shout, by what's just happened. The host picks the line so
## everyone sees the same one; each player's language setting cleans it up.
## A voice clip at res://voices/<sailor>/<event>_<n>.ogg plays with line n if
## there is one.

const LINES := {
	"peck": [
		"OW! You feathered little shit!",
		"Get off my bloody head, ya flying rat!",
		"That's it, I'm having gull pie tonight!",
		"Son of a bitch pecked me!",
		"Bugger off, beaky!",
		"Right in the skull! Bastard!",
	],
	"poop": [
		"Oh, for f... it's in my mouth!",
		"Bloody brilliant. Gull shit on the hat. Again.",
		"That's good luck, right? RIGHT?",
		"I'm gonna need a bigger hat.",
		"It's warm. Why is it warm?!",
		"Who fed that one? WHO FED IT?",
	],
	"ko": [
		"Tell my mum... I died... doing what I hated...",
		"Seein' stars... and they're all gulls...",
		"Ohhh, bollocks...",
		"I'm fine. Totally fine. Just gonna lie here.",
		"Somebody avenge me... with bread... poisoned bread...",
	],
	"up_again": [
		"Right. Where's that feathered bastard?",
		"I'm back! Did I miss anything?",
		"What happened? Why do I taste fish?",
		"Never speak of this.",
	],
	"hooked": [
		"Hooked! Haul away, ya barnacles!",
		"She's clipped on. Don't you damn well drop her.",
		"Hooked the bastard! Up she goes!",
		"Clipped! Hold my anchor...",
		"Got her! Take it slow, ya cack-handed sods!",
	],
	"stall": [
		"Winch is groaning! Dig the blasted thing out more!",
		"She won't budge. More shovels, less gawping!",
		"Bollocks, she's still stuck!",
		"The mud's got her by the arse!",
		"Pull harder! No, don't. You'll snap the bloody boom!",
	],
	"free": [
		"SHLORRRP! The mud let go!",
		"She's loose! Bloody finally!",
		"Out she comes, stinkin' like hell!",
		"Smells like a sea witch's armpit!",
	],
	"tipping": [
		"She's tipping! Hook the other end, quick!",
		"Oh shit oh shit oh shit!",
		"Other end! OTHER END!",
	],
	"slid": [
		"Well, that went to shit.",
		"Nobody saw that. NOBODY.",
		"Who rigged that?! Was it you? It was you.",
		"I meant to do that.",
	],
	"snap_sling": [
		"SNAPPED! Who bought this cheap shit?!",
		"There goes a sling! Nearly took my bloody head off!",
		"That's what two tons on a bootlace gets you!",
		"Ease off, I said! EASE OFF! Too late.",
		"Sling's gone! That's coming out of your wages!",
	],
	"snap_cable": [
		"The cable's parted! Everybody DOWN!",
		"Bollocks! There goes the whole bloody hook!",
		"You've snapped the crane, ya ham-fisted pillock!",
		"Well, that's the cable buggered. Happy now?",
		"Heard that go from here. Sounded expensive.",
	],
	"spare_fitted": [
		"Spare's on! Told you that bin'd pay for itself.",
		"Good as new. Try not to break this one, ya ham-fisted sod.",
		"Back in business! Who's the clever bugger who packed a spare?",
		"There. Now ease her up gentle this time, for Christ's sake.",
		"Last time I pack your spares for you, mind.",
	],
	"landed": [
		"Get in! That's a payday!",
		"Down she goes, sweet as you like!",
		"Another one for the pile, ya beauty!",
		"Drinks are on... somebody else.",
		"Captain's gonna kiss me. Captain, don't kiss me.",
	],
	"rare": [
		"Ooh, shiny! Mine!",
		"Would you look at that! Worth a bloody fortune!",
		"Finders keepers, ya jealous sods!",
	],
	"legendary": [
		"HOLY SHIT. Look at THIS!",
		"I'm rich! We're rich! I'm richer!",
		"Somebody pinch me. Not you. Not there.",
	],
	"packed": [
		"Like diggin' into a bloody brick.",
		"Ground's harder than the captain's biscuits.",
		"Nope. Not here. My back says no.",
	],
	"tide_out": [
		"Tide's out! Go go go, ya mud-sucking layabouts!",
		"The sea's buggered off. Get diggin'!",
		"Low tide! Move yer arses!",
		"Mud! Glorious stinking mud!",
	],
	"tide_in": [
		"Sea's coming back! Everybody aboard!",
		"Wet feet incoming! Move it!",
		"Back on the barge, unless you fancy a swim!",
	],
	"whale": [
		"There's a bloody WHALE on the mud!",
		"Big fella! Somebody get a bucket!",
		"Don't just stand there, push the poor bastard!",
	],
	"no_fuel": [
		"Tank's dry. Who forgot to fill her up? WHO?",
		"Well, shit. We're drifting.",
		"Get the tarp up, or start rowin'!",
	],
	"idle": [
		"Anyone else's boots full of crabs?",
		"I've got mud in places mud shouldn't be.",
		"My nan could dig faster than you lot. And she's dead.",
		"If I find one more rubber duck I'm keepin' it.",
		"Who keeps nicking my sandwiches?",
		"Smells like low tide. Oh. It is low tide.",
		"Fancy a pint after this? Fancy six?",
		"This peg leg's itchin' again. How's that even possible?",
		"I heard there's a whole drowned town out there.",
		"Hold my anchor. No, really, my arm's knackered.",
	],
}

## how long a bubble stays up, by line length
static func duration(text: String) -> float:
	return clampf(1.6 + text.length() * 0.06, 2.4, 6.0)


static func line(event: String, index: int) -> String:
	var lines: Array = LINES.get(event, [])
	if lines.is_empty():
		return ""
	return str(lines[posmod(index, lines.size())])


static func count(event: String) -> int:
	return (LINES.get(event, []) as Array).size()


## The recorded take for a line, if anyone's recorded it. With the language
## turned down only a clean take (<event>_<n>_clean.ogg) plays.
static func voice_path(sailor: String, event: String, index: int, salty := true) -> String:
	var path := "res://voices/%s/%s_%d" % [sailor, event, index + 1]
	if not salty:
		path += "_clean"
	path += ".ogg"
	return path if ResourceLoader.exists(path) else ""
