extends RefCounted
## Brain Sprouts! question bank (trivia_show.gd). Every fact comes from the
## game itself (story.gd, world_islands.gd, the island scripts).
## Row: [question, RIGHT answer, wrong, wrong, wrong]. Options are shuffled
## when asked, so the right answer can sit anywhere.

const QUESTIONS := [
	["Who runs the Pickleball Open at Spike Sands?", "Pickle Pete", "Coach Honk", "Tiki Tony", "Glitter Gus"],
	["Who blows the whistle at the Spike Sands volleyball courts?", "Coach Honk", "Colonel Canter", "Pickle Pete", "Lamplighter Lou"],
	["Who is Wren's partner on the Spike Sands challenge court?", "Otto the otter", "Squall the seagull", "Bandit the monkey", "Lambert the sheep"],
	["Who stole Queen Cocoletta's crown?", "Bandit, a golden monkey", "Squall, a seagull", "Whiskers, a cat", "Gary, a bee"],
	["Who rules Monkeyshine Isle?", "Queen Cocoletta", "Chieftess Brocca", "Sheila the Sea Witch", "Old Moonbeam"],
	["What is the name of Wren's talking boat?", "Old Rudder", "Squall", "Spout", "Barnaby"],
	["What is the name of Wren's brother?", "Rook", "Alder", "Crowley", "Felix"],
	["What was Wren's grandfather called?", "Alder", "Brine", "Wick", "Mizzen"],
	["Who is the grumpy seagull travelling with Wren?", "Squall", "Gary", "Pim", "Morel"],
	["Who keeps the lighthouse at Glimmer Point?", "Keeper Wick", "Hermit Brine", "Lamplighter Lou", "Maple"],
	["Who lives in a cave on Driftwood Key and loves riddles?", "Hermit Brine", "Keeper Wick", "Mo the Rock Enthusiast", "Felix the Bard"],
	["What is the name of Nettie the Courier's cat?", "Whiskers", "Mittens", "Lambert", "Bandit"],
	["How many Wind Sigils are there?", "Three", "Two", "Four", "Seven"],
	["How many Gem Shards make one whole Health Gem?", "Four", "Three", "Five", "Ten"],
	["What rises from the sea once all the Wind Sigils are found?", "The Gloam Citadel", "Galecrag Keep", "The Old Aqueduct", "A giant duck"],
	["Which Keep stands in the far northeast?", "Galecrag Keep", "Thornwood Keep", "Embermaw Keep", "Stormwatch Spire"],
	["Which Keep stands in the far southeast, where it's much too warm?", "Embermaw Keep", "Galecrag Keep", "Thornwood Keep", "Frostbite Islet"],
	["Which Keep is wrapped in thorns and brambles?", "Thornwood Keep", "Embermaw Keep", "Galecrag Keep", "Mushroom Atoll"],
	["Who runs the Glow Tiles dance floor on Dolphin Disco Isle?", "Glitter Gus", "Tiki Tony", "Pickle Pete", "Floretta"],
	["Who hosts the horse jumping course on Hoofbeat Isle?", "Colonel Canter", "Coach Honk", "Chief Paprika", "Lookout Morel"],
	["Who serves coconuts at the tiki bar by Spike Sands?", "Tiki Tony", "Tomasina", "Spindleton", "Pickle Pete"],
	["Who lights the lamps round Windmere's plaza at night?", "Lamplighter Lou", "Keeper Wick", "Old Moonbeam", "Nettie the Courier"],
	["Who leads the Root Tribe here on Veggie Survival Island?", "Chief Tuberius", "Chief Paprika", "Chieftess Brocca", "Granny Allium"],
	["Who leads the Pod Tribe? (Don't lick her.)", "Chief Paprika", "Chief Tuberius", "Chieftess Brocca", "Jalapeño Jo"],
	["Who leads the Leafy Tribe up on the terraces?", "Chieftess Brocca", "Chief Paprika", "Kernel Cobb", "Cumber"],
	["Who guards the Ember Pot on the volcano rim?", "Lookout Morel", "Shiitake", "Chanterelle", "Kernel Cobb"],
	["What does the Root Tribe need to light the feast fire?", "A volcano ember", "A box of matches", "Two sticks", "A very angry pepper"],
	["What is the posh asparagus islet called?", "Spearington Isle", "Lonely Palm", "Cactus Key", "Pebble Pile"],
	["What does Spindleton the butler offer visitors?", "A cup of tea", "A croquet mallet", "A canoe ride", "A treasure chart"],
	["Who keeps the market far to the north?", "Mizzen the Mysterious", "Barnaby, Tollkeeper", "Ines the Painter", "Crowley"],
	["Who retired to Kelpie Cove?", "Sheila, a retired sea witch", "Hermit Brine", "Old Moonbeam", "The Duck"],
	["Who lives on Scarecrow Isle?", "Crowley", "Mizzen", "Barnaby", "Felix"],
	["What does Maple the Mountaineer give you for ringing the Hollow Crag bell?", "A Stamina Vessel", "A Gem Shard", "A Wind Sigil", "A new hat"],
	["What are the names of the Pea Patrol?", "Pim, Pom and Pum", "Pip, Pop and Pup", "Peabody, Pea and Po", "Snap, Crackle and Pod"],
	["Bea's bees voted to make Wren an honorary bee. Who voted no?", "Gary", "Lambert", "Whiskers", "Squall"],
	["What's the name of Pip the Shepherd's sheep who climbs the windmill?", "Lambert", "Gary", "Woolly", "Bandit"],
]
