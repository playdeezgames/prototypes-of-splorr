package lost_dutchmans_gold

// The places and things: the listing's map and hiding places, in new words.

Place :: enum u8 {
	Nowhere,
	Shack,
	Desert,
	Path,
	Road,
	Town,
	Saloon,
	Foothills,
	Needle,
	Defile,
	Cave,
	Thicket,
	Canyon,
	Mine_Mouth,
	Entrance,
	Tunnel,
	Iron_Door,
	Chamber,
	Maze,
	Pit,
	Crossing,
	Dead_End,
	Rockfall,
	Shaft,
	Crawl,
	Ladder,
	Trap_Door,
}

Dir :: enum u8 {
	North,
	East,
	South,
	West,
}

Way :: struct {
	word: string,
	to:   Place,
}

Spot :: struct {
	text: string,
	dirs: [Dir]Place,
	ways: []Way,
	hint: string,
}

SPOTS := [Place]Spot {
	.Nowhere = {},
	.Shack = {"IN A MINER'S SHACK. THE ROOF HAS OPINIONS ABOUT THE WIND.", {}, {{"DOOR", .Path}, {"WINDOW", .Path}}, "HE SLEPT ON WHAT HE KNEW."},
	.Desert = {"IN THE DESERT. IT LOOKS THE SAME EVERY WAY, AND THEN AGAIN.", #partial [Dir]Place{.North = .Desert, .East = .Desert, .South = .Desert, .West = .Road}, {{"ROAD", .Road}}, "THE ROAD IS TO THE WEST. ROADS GO PLACES."},
	.Path = {"ON A DIRT PATH BESIDE THE SHACK.", #partial [Dir]Place{.West = .Road}, {{"SHACK", .Shack}, {"ROAD", .Road}, {"DESERT", .Desert}}, "THE MULE CARRIES MORE THAN YOU DO, IF YOU HAVE WHAT IT WANTS."},
	.Road = {"ON A DIRT ROAD. MOUNTAINS STAND TO THE NORTH AND A TOWN TO THE SOUTH.", #partial [Dir]Place{.North = .Foothills, .East = .Path, .South = .Town, .West = .Desert}, {{"MOUNTAINS", .Foothills}, {"PATH", .Path}, {"TOWN", .Town}, {"DESERT", .Desert}}, "ROADS GO PLACES."},
	.Town = {"IN A GHOST TOWN. ONE STREET, NOBODY ON IT.", #partial [Dir]Place{.North = .Road, .East = .Saloon}, {{"SALOON", .Saloon}, {"ROAD", .Road}}, "THE SALOON DOORS STILL SWING."},
	.Saloon = {"IN THE SALOON. THE LAST CUSTOMERS LEFT IN 1892 WITHOUT TIDYING UP.", #partial [Dir]Place{.West = .Town}, {{"DOOR", .Town}, {"STREET", .Town}}, "PEOPLE LEFT IN A HURRY. LOOK AT WHAT THEY LEFT, AND READ IT."},
	.Foothills = {"AT THE FOOT OF THE SUPERSTITION MOUNTAINS. NO TRAIL THAT YOU CAN SEE.", #partial [Dir]Place{.South = .Road, .East = .Desert}, {{"ROAD", .Road}, {"DESERT", .Desert}}, "SOMEBODY DREW THE WAY ONCE. IF YOU HAVE IT, FOLLOW IT."},
	.Needle = {"UNDER WEAVER'S NEEDLE, A SPIKE OF ROCK A THOUSAND FEET HIGH.", #partial [Dir]Place{.North = .Defile, .South = .Foothills}, {}, "THE LAST ONE HERE DID NOT TAKE EVERYTHING WITH HIM."},
	.Defile = {"IN A NARROW PASS. THERE IS A CAVE TO THE WEST, A THICKET TO THE EAST.", #partial [Dir]Place{.North = .Canyon, .East = .Thicket, .South = .Needle, .West = .Cave}, {{"CAVE", .Cave}, {"THICKET", .Thicket}}, "SOFT GROUND IS WORTH A SHOVEL."},
	.Cave = {"IN A SMALL CAVE WITH A FLOOR OF SAND.", #partial [Dir]Place{.East = .Defile}, {}, "A MAN CAME ALL THIS WAY TO LEAVE NOTHING BEHIND?"},
	.Thicket = {"BEHIND A THICKET. THE EARTH HAS BEEN TURNED HERE, LONG AGO.", #partial [Dir]Place{.West = .Defile}, {}, "SOFT GROUND IS WORTH A SHOVEL."},
	.Canyon = {"IN A BOX CANYON: BUSHES, TREES, BOULDERS, AND NO WAY ON.", #partial [Dir]Place{.South = .Defile}, {}, "THE MAP SHOWS BOULDERS. ANYBODY IN THE WAY MAY BE THIRSTY."},
	.Mine_Mouth = {"BETWEEN THE BOULDERS, IN FRONT OF A HIDDEN MINE.", #partial [Dir]Place{.East = .Entrance, .South = .Canyon}, {{"MINE", .Entrance}, {"SHAFT", .Entrance}}, "GO IN. BUT NOT WITHOUT A LIGHT."},
	.Entrance = {"IN THE MOUTH OF THE MINE. IT IS DIM HERE AND DARK FARTHER IN.", #partial [Dir]Place{.East = .Tunnel, .West = .Mine_Mouth}, {{"MINE", .Tunnel}, {"TUNNEL", .Tunnel}}, "A LANTERN WANTS A MATCH."},
	.Tunnel = {"IN THE MINE. RAILS RUN EAST INTO THE DARK.", #partial [Dir]Place{.East = .Iron_Door, .West = .Entrance}, {{"TUNNEL", .Iron_Door}}, "A SNAKE CANNOT BE REASONED WITH."},
	.Iron_Door = {"AT THE END OF THE TUNNEL, BEFORE AN IRON DOOR.", #partial [Dir]Place{.East = .Chamber, .West = .Tunnel}, {{"DOOR", .Chamber}}, "DOORS HAVE KEYS. KEYS LIE ON TABLES."},
	.Chamber = {"IN A LARGE CHAMBER. THE TIMBERS CREAK. THREE TUNNELS LEAD ON.", #partial [Dir]Place{.North = .Pit, .East = .Maze, .South = .Crossing, .West = .Iron_Door}, {{"DOOR", .Iron_Door}}, "DO NOT STAND ABOUT UNDER THOSE TIMBERS."},
	.Maze = {"IN A MAZE OF TUNNELS, ALL OF THEM THIS ONE.", #partial [Dir]Place{.North = .Maze, .East = .Maze, .South = .Maze, .West = .Maze}, {}, "KEEP WALKING. EVEN A MAZE GETS TIRED."},
	.Pit = {"AT THE EDGE OF A PIT. COLD AIR COMES UP OUT OF IT.", #partial [Dir]Place{.South = .Chamber}, {{"PIT", .Shaft}}, "IT IS SLIPPERY, BUT IT MIGHT BE CLIMBED. DOWN, ONCE."},
	.Crossing = {"WHERE TWO TUNNELS MEET.", #partial [Dir]Place{.North = .Chamber, .South = .Rockfall, .West = .Dead_End}, {}, "BOTH OF THEM STOP SOON. MINERS DO NOT STOP FOR NOTHING."},
	.Dead_End = {"AT A DEAD END. THE FLOOR IS LOOSE GRAVEL.", #partial [Dir]Place{.East = .Crossing}, {}, "THIS IS A MINE, YOU KNOW."},
	.Rockfall = {"AT A ROCKFALL THAT FILLS THE TUNNEL.", #partial [Dir]Place{.North = .Crossing}, {}, "THIS IS A MINE, YOU KNOW."},
	.Shaft = {"AT THE BOTTOM OF THE PIT. THE WALLS ARE TOO WET TO CLIMB.", #partial [Dir]Place{.South = .Crawl}, {}, "YOU CAME FOR WHAT IS IN THE GROUND."},
	.Crawl = {"IN A LOW TUNNEL, ON YOUR KNEES.", #partial [Dir]Place{.North = .Shaft, .South = .Ladder}, {}, "KEEP GOING."},
	.Ladder = {"AT THE END OF THE LOW TUNNEL. A LADDER GOES UP.", #partial [Dir]Place{.North = .Crawl}, {{"LADDER", .Trap_Door}, {"UP", .Trap_Door}}, "KEEP GOING."},
	.Trap_Door = {"AT THE TOP OF THE LADDER, UNDER A TRAP DOOR.", {}, {{"LADDER", .Ladder}, {"DOWN", .Ladder}, {"DOOR", .Shack}, {"TRAPDOOR", .Shack}, {"UP", .Shack}}, "IT IS A DOOR LIKE THE OTHER ONE."},
}

Thing :: enum u8 {
	None,
	Bags,
	Mule,
	Sack,
	Shovel,
	Rifle,
	Map,
	Pistol,
	Carrots,
	Bullets,
	Whiskey,
	Keys,
	Bones,
	Lantern,
	Jar,
	Coins,
	Turquoise,
	Silver,
	Gold,
	Matches,
	Crates,
	Note,
	Paper,
	Jumpers,
	Snake,
	Cart,
	Bed,
	Sign,
	Glass,
	Tables,
	Rocks,
	Rails,
	Cactus,
}

Hiding :: enum u8 {
	Open,
	Under, // found by looking at `by`
	Buried, // found by digging
}

Item :: struct {
	name:  string, // as it is listed
	word:  string, // as it is asked for
	also:  []string,
	take:  bool,
	place: Place,
	hid:   Hiding,
	by:    Thing,
	look:  string,
}

ITEMS := [Thing]Item {
	.None = {},
	.Bags = {"SADDLEBAGS", "BAGS", {"SADDLEBAGS"}, true, .Shack, .Open, .None, "OLD LEATHER, WITH ROOM FOR FIVE THINGS."},
	.Mule = {"A GRAY MULE", "MULE", {"DONKEY"}, false, .Path, .Open, .None, "IT HAS MET MANY PROSPECTORS AND THOUGHT LITTLE OF THEM. IT IS LOOKING FOR CARROTS."},
	.Sack = {"A BURLAP SACK", "SACK", {"BURLAP"}, true, .Entrance, .Open, .None, "TORN, AND NOT QUITE EMPTY."},
	.Shovel = {"A SHOVEL", "SHOVEL", {"SPADE"}, true, .Shack, .Open, .None, "WORN BRIGHT BY SOMEBODY WHO KEPT TRYING."},
	.Rifle = {"A RIFLE", "RIFLE", {"WINCHESTER"}, true, .Shack, .Open, .None, "A SINGLE-SHOT, AND IT IS EMPTY."},
	.Map = {"A MAP", "MAP", {}, true, .Shack, .Under, .Bed, "THE MOUNTAINS, A NEEDLE OF ROCK, A CANYON. A CROSS BEHIND SOME BOULDERS."},
	.Pistol = {"A PISTOL", "PISTOL", {"GUN", "REVOLVER"}, true, .Nowhere, .Open, .None, "A SIX-SHOOTER, LOADED."},
	.Carrots = {"CARROTS", "CARROTS", {}, true, .Nowhere, .Open, .None, "NOT YOUNG, BUT STILL CARROTS."},
	.Bullets = {"RIFLE BULLETS", "BULLETS", {"BOX"}, true, .Saloon, .Under, .Whiskey, "A SMALL BOX, FOR A RIFLE."},
	.Whiskey = {"BOTTLES OF WHISKEY", "WHISKEY", {"BOTTLES", "WHISKY"}, true, .Saloon, .Open, .None, "TWO DUSTY BOTTLES. THE LABEL SAYS IT IS GOOD FOR COUGHS."},
	.Keys = {"KEYS", "KEYS", {}, true, .Saloon, .Under, .Tables, "TWO IRON KEYS ON A STRAP."},
	.Bones = {"A PILE OF BONES", "BONES", {"PILE", "SKELETON"}, false, .Needle, .Open, .None, "HE CAME LOOKING TOO."},
	.Lantern = {"A LANTERN", "LANTERN", {"LAMP"}, true, .Needle, .Under, .Bones, ""},
	.Jar = {"A JAR OF KEROSENE", "JAR", {"KEROSENE", "OIL", "LIQUID"}, true, .Thicket, .Buried, .None, "CLEAR, AND IT SMELLS OF LAMPS. ENOUGH FOR ONE FILLING."},
	.Coins = {"* SPANISH COINS *", "COINS", {"SPANISH"}, true, .Cave, .Buried, .None, "A DEAD KING, FORTY TIMES OVER."},
	.Turquoise = {"* TURQUOISE *", "TURQUOISE", {}, true, .Shaft, .Buried, .None, "BLUE AS THE SKY YOU CANNOT SEE FROM HERE."},
	.Silver = {"* SILVER *", "SILVER", {}, true, .Dead_End, .Buried, .None, "A BAR OF IT, GONE BLACK."},
	.Gold = {"* THE DUTCHMAN'S GOLD *", "GOLD", {"DUTCHMAN'S"}, true, .Rockfall, .Buried, .None, "HE WAS TELLING THE TRUTH."},
	.Matches = {"MATCHES", "MATCHES", {}, true, .Entrance, .Under, .Sack, "DRY, FOR A WONDER."},
	.Crates = {"WOODEN CRATES", "CRATES", {}, false, .Chamber, .Open, .None, "EMPTY. DYNAMITE, ONCE."},
	.Note = {"A NOTE", "NOTE", {}, true, .Chamber, .Under, .Crates, "\"TIMBERS WILL NOT LAST. GOOD ORE SOUTH, WEST OF THERE TOO. DOOR IN MY FLOOR IF ALL ELSE FAILS.\""},
	.Paper = {"A SHEET OF PAPER", "PAPER", {}, true, .Saloon, .Open, .None, "\"FOUR TREASURES. LEAVE THEM IN THIS SALOON AND THE STORY IS FINISHED.\""},
	.Jumpers = {"FOUR CLAIM JUMPERS", "JUMPERS", {"MEN", "CLAIM"}, false, .Canyon, .Open, .None, "FOUR MEN ROUND A COLD FIRE. THEY HAVE HEARD ABOUT THE GOLD, THEY HAVE NO MAP, AND THEY HAVE RUN OUT OF DRINK."},
	.Snake = {"A RATTLESNAKE", "SNAKE", {"RATTLESNAKE", "RATTLER"}, false, .Tunnel, .Open, .None, "IT LIES ACROSS THE RAILS AND DOES NOT MEAN TO MOVE."},
	.Cart = {"AN ORE CART", "CART", {"ORE"}, false, .Entrance, .Open, .None, "EMPTY, AND RUSTED TO THE RAILS."},
	.Bed = {"A BED", "BED", {"MATTRESS"}, false, .Shack, .Open, .None, "STRAW, MOSTLY."},
	.Sign = {"A SIGN", "SIGN", {}, false, .Town, .Open, .None, "\"WELCOME TO FRONTIER. POPULATION\" AND THEN SEVERAL NUMBERS, EACH CROSSED OUT."},
	.Glass = {"BROKEN GLASS", "GLASS", {}, false, .Saloon, .Open, .None, "SOMEBODY ENDED AN ARGUMENT HERE."},
	.Tables = {"TABLES AND CHAIRS", "TABLES", {"CHAIRS"}, false, .Saloon, .Open, .None, "A HAND OF CARDS, STILL FACE DOWN. TWO PAIR."},
	.Rocks = {"ROCKS", "ROCKS", {}, false, .Cave, .Open, .None, "ROCKS."},
	.Rails = {"RAILS", "RAILS", {}, false, .Tunnel, .Open, .None, "RUST."},
	.Cactus = {"A CACTUS", "CACTUS", {}, false, .Desert, .Open, .None, "IT HAS BEEN STANDING THERE LONGER THAN THE STORY HAS."},
}

TREASURES := [4]Thing{.Coins, .Turquoise, .Silver, .Gold}
