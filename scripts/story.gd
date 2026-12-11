class_name Story
## The Saltmere Ledger: twelve soggy pages from the harbourmaster's book that
## tell how the town went under, and where its bell ended up. Also where each
## page turns up, so the host knows when to hand one out.

const PAGE_COUNT := 12

## [title, entry]. Agnes Pike's hand, 1923, water damage throughout.
const PAGES := [
	["Page 1: A new mayor",
		"March 2nd. Horace Gullet is mayor. He shook my hand and it was damp. He asked how thick the sea wall is. Nobody asks how thick the sea wall is. I have written it down."],
	["Page 2: Stone by stone",
		"April 9th. Lorries on the sea wall at night. Gullet says they are \"tidying\". The wall is a foot shorter than it was at Easter. The gulls know. The gulls always know."],
	["Page 3: The Pavilion",
		"May 30th. Gullet's Grand Pier Pavilion opened today. Marble floors. Gold taps. Built from very familiar-looking stone. I told him so in front of the brass band. I am no longer invited to things."],
	["Page 4: Locked away",
		"June 14th. The town's wages are now kept in the new vault \"for safety\". Only Gullet has the key. I have started keeping my savings in a tin under the herring."],
	["Page 5: Tide tables",
		"July 1st. The spring tide this year is the highest in sixty years. I have sent the council the tables, twice, in red ink, underlined. They used them to wrap chips."],
	["Page 6: A word with the bell",
		"August 20th. Climbed the church tower and had a look at the old bell. Still rings like thunder. If the sea comes, that's how they'll hear me. Told the vicar. He said \"lovely\" and went back to his marrows."],
	["Page 7: The piano",
		"September 3rd. Gullet bought a white piano for the Pavilion. He cannot play it. He plays it anyway, at night, with the windows open. The sea wall is now knee height. The out-there spots on the chart are marked below, for whoever needs them."],
	["Page 8: The clock",
		"September 18th. The town clock has stopped at a quarter to high water. Nobody can get it going. I think it knows something."],
	["Page 9: The statue",
		"September 25th. Gullet had a statue of himself put in the square. Twice life size. Pointing out to sea, like he owns it. Mrs Pruitt's dog has already left its opinion on the plinth."],
	["Page 10: The bandstand",
		"September 29th. Last concert of the season. The band played \"Oh I Do Like to Be Beside the Seaside\" while the water came up the steps. Nobody thought it was funny but me."],
	["Page 11: A confession",
		"(Not Agnes's writing. Found in the vault.) It was me, I took the wall. And the wages. If anyone reads this, the bell is still up the tower in the Deeps, God help it. I'm off to Swindon. Yours, H. Gullet."],
	["Page 12: Ring it when we're home",
		"September 30th, 4 a.m. Water's over the wall that isn't there. Rang the bell till my arms went. Every soul is up the hill, the dog too. The tower's going. If anyone ever brings this bell up, hang it where we can hear it, and ring it when we're home."],
]

## Where the first eleven come from, by site id: pages turned up by digging,
## then pages that come out of something landed on deck there.
const DIG_PAGES := {0: [1, 2], 1: [3], 3: [6]}
const HAUL_PAGES := {"2:safe": [4, 5], "3:piano": [7],
	"5:clock": [8], "5:statue": [9], "5:bandstand": [10], "5:vault": [11], "6:bell": [12]}


static func title(n: int) -> String:
	return str(PAGES[clampi(n, 1, PAGE_COUNT) - 1][0])


static func entry(n: int) -> String:
	return str(PAGES[clampi(n, 1, PAGE_COUNT) - 1][1])


## The next page still to find from digging at this site, or 0.
static func next_dig_page(site_id: int, have: Array) -> int:
	for n in DIG_PAGES.get(site_id, []):
		if not have.has(n):
			return int(n)
	return 0


## The page inside something just landed, or 0.
static func haul_page(site_id: int, kind: String, have: Array) -> int:
	for key: String in HAUL_PAGES:
		var from := int(key.get_slice(":", 0))
		# pieces of the old town carry their page wherever they end up being landed
		if key.get_slice(":", 1) != kind or (from != site_id and not Sites.landmarks(from).has(kind)):
			continue
		for n in HAUL_PAGES[key]:
			if not have.has(n):
				return int(n)
	return 0
