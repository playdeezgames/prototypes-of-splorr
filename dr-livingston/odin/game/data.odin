package dr_livingston

// The dream, place by place, and the sixteen things in it. The map is the listing's (lines 52000 to 52020).

Dir :: enum u8 {
	North,
	East,
	South,
	West,
	Up,
	Down,
}

Place :: enum u8 {
	Nowhere,
	Bedroom,
	Boat,
	Shore,
	Plain,
	Plain2,
	Trail,
	Tree,
	Cliffs,
	Cliff_Foot,
	Cave,
	Tunnel,
	Cavern,
	Passage,
	Cave2,
	Overgrown,
	Outskirts,
	Village,
	Hut,
	Jungle_Edge,
	Jungle_End,
	Jungle,
	Deep,
	Sands,
	Far_Sands,
	Thicket,
	Grass,
	Marsh,
	Valley,
	Post,
	Corn_Field,
	Signs,
	Plains,
	Behind_Hut,
	Ujiji,
	Pit,
}

Way :: struct {
	word: string,
	to:   Place,
}

Spot :: struct {
	text:  string,
	dirs:  [Dir]Place,
	maybe: bit_set[Dir], // trails that are not always there
	ways:  []Way,
	sign:  string,
	hint:  string,
}

SPOTS := [Place]Spot {
	.Nowhere = {},
	.Bedroom = {
		text = "YOU ARE IN YOUR BEDROOM IN YOUR PYJAMAS. THERE IS A BED WITH A NIGHTSTAND, AND A CLOSET.",
		ways = {{"BED", .Bedroom}, {"CLOSET", .Bedroom}},
		hint = "NOBODY WALKS TO A DREAM. SOME PEOPLE READ THEMSELVES THERE, IN BED, BUT DRESS FOR IT FIRST.",
	},
	.Boat = {
		text = "YOU ARE IN A ROWBOAT, ADRIFT ON A LAKE AS FLAT AS A SHEET. THERE IS A BEACH TO THE EAST.",
		dirs = #partial{.East = .Shore},
		hint = "WHAT BROUGHT YOU HERE WILL TAKE YOU BACK, AND WHOEVER IS WITH YOU.",
	},
	.Shore = {
		text = "YOU ARE ON A BEACH AT THE EAST END OF A LAKE. A ROWBOAT IS TIED TO THE DOCK.",
		dirs = #partial{.South = .Plain2, .East = .Plain, .West = .Boat},
		ways = {{"BOAT", .Boat}},
		hint = "THE BOAT IS HALFWAY HOME.",
	},
	.Plain = {
		text = "YOU ARE ON A GRASSY PLAIN. IT GOES ON.",
		dirs = #partial{.North = .Plain2, .South = .Trail, .East = .Plain, .West = .Shore},
		hint = "SOUTH OF THE GRASS THERE IS A TRAIL.",
	},
	.Plain2 = {
		text = "YOU ARE ON A GRASSY PLAIN. IT GOES ON, IN A SLIGHTLY DIFFERENT WAY.",
		dirs = #partial{.North = .Shore, .East = .Trail, .West = .Plain},
		hint = "EAST OF THE GRASS THERE IS A TRAIL.",
	},
	.Trail = {
		text = "YOU ARE WHERE A TRAIL BEGINS, BESIDE ONE TALL TREE. THE GRASS IS ALL ROUND.",
		dirs = #partial{.North = .Plain2, .South = .Cliffs, .East = .Plain, .West = .Plain2, .Up = .Tree},
		maybe = {.North, .East, .West},
		ways = {{"TREE", .Tree}},
		hint = "THE WAYS THROUGH THE GRASS COME AND GO. TRY THEM AGAIN.",
	},
	.Tree = {
		text = "YOU ARE HIGH IN A MOSSY TREE, HOLDING ON WITH EVERYTHING YOU HAVE.",
		dirs = #partial{.Down = .Trail},
		hint = "SOME SNAKES HAVE AN EAR FOR MUSIC.",
	},
	.Cliffs = {
		text = "YOU ARE ON A TRAIL THAT RUNS NORTH AND SOUTH. CLIFFS TO THE EAST CLIMB TO A PLATEAU.",
		dirs = #partial{.North = .Trail, .South = .Overgrown, .East = .Cliff_Foot},
		hint = "THERE IS SOMETHING UP THERE, AND SOMETHING IN FRONT OF IT.",
	},
	.Cliff_Foot = {
		text = "YOU ARE AT THE FOOT OF A CLIFF. A PATH CLIMBS TO AN OPENING ABOVE.",
		dirs = #partial{.West = .Cliffs, .Up = .Cave},
		hint = "BIG CATS HAVE THEIR FEARS, AND MOST OF THEM ARE SMALL.",
	},
	.Cave = {
		text = "YOU ARE AT THE MOUTH OF A CAVE, HIGH UP. A TUNNEL GOES EAST, AND A PATH GOES DOWN THE CLIFF.",
		dirs = #partial{.East = .Tunnel, .Down = .Cliff_Foot},
		hint = "THIS PLACE HAS A WORD OF ITS OWN. IT IS WRITTEN DOWN SOMEWHERE, AND SOMEBODY WHISPERS IT.",
	},
	.Tunnel = {
		text = "YOU ARE IN A TUNNEL. THERE IS A FAINT GLOW TO THE EAST, DAYLIGHT TO THE WEST, AND A WAY DOWN. THERE IS A SIGN ON THE WALL.",
		dirs = #partial{.East = .Cavern, .West = .Cave, .Down = .Passage},
		sign = "CAVERN AHEAD. EASY TO FIND. THE WAY IN, THAT IS.",
		hint = "READ THE SIGN.",
	},
	.Cavern = {
		text = "YOU ARE IN AN ENORMOUS CAVERN. THE WALLS SHINE IN EVERY COLOR, AND ALL OF THEM LOOK LIKE THE WAY OUT.",
		dirs = {.North = .Tunnel, .East = .Tunnel, .South = .Tunnel, .West = .Tunnel, .Up = .Tunnel, .Down = .Tunnel},
		maybe = {.North, .East, .South, .West, .Up, .Down},
		hint = "KEEP TRYING. OR SIT STILL FOR A WHILE AND LISTEN.",
	},
	.Passage = {
		text = "YOU ARE IN A LONG PASSAGE, EAST AND WEST. A SHAFT GOES UP TO THE NORTH.",
		dirs = #partial{.North = .Tunnel, .East = .Cave2, .West = .Overgrown},
		hint = "ONE END IS NEAR THE VILLAGE AND THE OTHER IS OVER THE VALLEY.",
	},
	.Cave2 = {
		text = "YOU ARE AT THE MOUTH OF A CAVE OVER A VALLEY. A PATH GOES DOWN, AND A PASSAGE WEST.",
		dirs = #partial{.West = .Passage, .Down = .Valley},
		hint = "DOWN THERE SOMEBODY IS OPEN FOR BUSINESS.",
	},
	.Overgrown = {
		text = "YOU ARE ON A TRAIL SO OVERGROWN THAT IT IS MOSTLY A RUMOR. IT GOES EAST AND WEST.",
		dirs = #partial{.East = .Outskirts, .West = .Cliffs},
		hint = "THERE IS A VILLAGE TO THE EAST. THEY LIKE COFFEE.",
	},
	.Outskirts = {
		text = "YOU ARE WHERE THE TRAIL WIDENS, NEAR A VILLAGE TO THE EAST. A RACK FOR SPEARS STANDS BY THE GATE. THERE IS JUNGLE TO THE SOUTH AND WEST.",
		dirs = #partial{.North = .Overgrown, .South = .Jungle_Edge, .East = .Village, .West = .Jungle_Edge},
		ways = {{"VILLAGE", .Village}},
		hint = "NO SPEARS IN THE VILLAGE. IT IS A GOOD RULE.",
	},
	.Village = {
		text = "YOU ARE IN A VILLAGE. SUPPER IS ON SEVERAL FIRES, AND THERE IS A GRASS HUT TO THE SOUTH WITH ITS DOOR OPEN.",
		dirs = #partial{.North = .Outskirts, .South = .Hut},
		ways = {{"HUT", .Hut}},
		hint = "THE GOLDSMITH WOULD GIVE A GREAT DEAL FOR A CUP OF COFFEE.",
	},
	.Hut = {
		text = "YOU ARE IN A GRASS HUT. IT IS THE LIBRARY, AND IT IS OUT OF BOOKS.",
		dirs = #partial{.North = .Village},
		hint = "SOMEBODY LEFT SOMETHING TO READ.",
	},
	.Jungle_Edge = {
		text = "YOU ARE AT THE EDGE OF A JUNGLE. A TRAIL LEADS NORTH.",
		dirs = #partial{.North = .Outskirts, .South = .Deep, .East = .Jungle_End, .West = .Jungle},
		hint = "THE JUNGLE IS SOUTH AND WEST. THE GRASSLAND IS EAST.",
	},
	.Jungle_End = {
		text = "YOU ARE AT THE EDGE OF A JUNGLE. GRASSLAND STRETCHES EAST AND SOUTH.",
		dirs = #partial{.South = .Grass, .East = .Grass, .West = .Jungle_Edge},
		hint = "OUT IN THE GRASS IT GETS WETTER.",
	},
	.Jungle = {
		text = "YOU ARE IN THE JUNGLE. TRAILS LEAD OFF IN SEVERAL DIRECTIONS, AND SOME OF THEM COME BACK.",
		dirs = #partial{.North = .Jungle, .South = .Sands, .East = .Deep, .West = .Jungle},
		hint = "SOUTH OR EAST. THE REST IS LEAVES.",
	},
	.Deep = {
		text = "YOU ARE DEEP IN THE JUNGLE. TRAILS LEAD OFF IN SEVERAL DIRECTIONS.",
		dirs = #partial{.North = .Jungle, .South = .Deep, .East = .Jungle_Edge, .West = .Sands},
		maybe = {.East},
		hint = "TWO BAD TEMPERS MIGHT CANCEL OUT.",
	},
	.Sands = {
		text = "YOU ARE ON THE BRINK OF A WIDE POOL OF QUICKSAND. A TRAIL GOES ON BEYOND IT.",
		dirs = #partial{.North = .Far_Sands, .South = .Deep, .East = .Far_Sands, .West = .Jungle},
		ways = {{"QUICKSAND", .Far_Sands}},
		hint = "NEITHER A HOP NOR A SKIP WILL DO.",
	},
	.Far_Sands = {
		text = "YOU ARE ON THE FAR SIDE OF A WIDE POOL OF QUICKSAND. A TRAIL GOES EAST.",
		dirs = #partial{.North = .Far_Sands, .South = .Sands, .East = .Thicket, .West = .Sands},
		ways = {{"QUICKSAND", .Sands}},
		hint = "SOMETHING TO WHITTLE WHILE YOU WALK WOULD PASS THE TIME.",
	},
	.Thicket = {
		text = "YOU ARE IN THE THICK OF THE JUNGLE. THERE MAY BE TRAILS NORTH AND EAST. THERE MAY NOT.",
		dirs = #partial{.North = .Jungle_End, .South = .Thicket, .East = .Jungle_End, .West = .Far_Sands},
		maybe = {.North, .East},
		hint = "BE PERSISTENT.",
	},
	.Grass = {
		text = "YOU ARE ON GRASSLAND. THE GROUND TO THE SOUTH SQUELCHES.",
		dirs = #partial{.North = .Jungle_End, .South = .Marsh, .East = .Corn_Field, .West = .Jungle_End},
		hint = "DRY FEET ARE TO THE EAST.",
	},
	.Marsh = {
		text = "YOU ARE IN THE MARSHES. SOMETHING IS MOVING THE REEDS, AND IT IS NOT THE WIND.",
		dirs = #partial{.North = .Grass, .South = .Marsh, .East = .Marsh, .West = .Marsh},
		maybe = {.North},
		hint = "OUT IS NORTH. BE PERSISTENT, AND BE QUICK.",
	},
	.Valley = {
		text = "YOU ARE IN A VALLEY. A PATH CLIMBS TO A CAVE IN THE HILLSIDE. HILLS ROLL SOUTH, AND THERE IS SMOKE TO THE EAST.",
		dirs = #partial{.South = .Corn_Field, .East = .Post, .Up = .Cave2},
		hint = "WHERE THERE IS SMOKE THERE IS A SHOP.",
	},
	.Post = {
		text = "YOU ARE AT A TRADING POST. THE TRADER WAVES YOU IN AND TAPS A SIGN.",
		dirs = #partial{.West = .Valley},
		sign = "TRADING POST. NO MONEY, PLEASE. I HAVE PLENTY AND IT TASTES OF NOTHING.",
		hint = "THE TRADER IS PECKISH.",
	},
	.Corn_Field = {
		text = "YOU ARE IN A FIELD OF CORN. THE GROUND DROPS AWAY TO THE NORTH.",
		dirs = #partial{.North = .Valley, .South = .Grass, .West = .Signs},
		hint = "THERE IS PLENTY OF CORN. NOBODY WILL MISS SOME.",
	},
	.Signs = {
		text = "YOU ARE ON THE PLAINS. TWO SCARECROWS HOLD UP A SIGN BETWEEN THEM.",
		dirs = #partial{.North = .Corn_Field, .South = .Plains, .East = .Behind_Hut, .West = .Signs},
		sign = "UJIJI, OVER THAT WAY. LION TRAPS ALL ROUND. PLEASE LOOK DOWN.",
		hint = "READ THE SIGN.",
	},
	.Plains = {
		text = "YOU ARE ON THE PLAINS. THERE IS A VILLAGE TO THE EAST, NOW AND THEN.",
		dirs = #partial{.North = .Signs, .East = .Ujiji, .West = .Signs},
		maybe = {.East},
		ways = {{"VILLAGE", .Ujiji}},
		hint = "IF THE VILLAGE MOVES, TRY AGAIN.",
	},
	.Behind_Hut = {
		text = "YOU ARE IN A GARDEN BEHIND A HUT. THERE IS A SIGN IN THE GROUND. A SQUIRREL HAS JUST LEFT.",
		dirs = #partial{.West = .Signs},
		sign = "HELP YOURSELF, SAVE FOR THE SQUIRREL. TRADING POST: NORTH PAST THE CORN, THEN EAST.",
		hint = "THE SIGN MEANS WHAT IT SAYS.",
	},
	.Ujiji = {
		text = "YOU ARE IN THE VILLAGE OF UJIJI. PEOPLE NOD TO YOU AND POINT AT A PIT, FROM WHICH SOMEBODY IS HUMMING A HYMN.",
		dirs = #partial{.West = .Plains, .Down = .Pit},
		ways = {{"PIT", .Pit}},
		hint = "LION TRAPS CATCH MORE THAN LIONS.",
	},
	.Pit = {
		text = "YOU ARE AT THE BOTTOM OF A LION TRAP. LIGHT COMES IN FROM ABOVE. THERE IS A LOW TUNNEL TO THE WEST.",
		dirs = #partial{.West = .Passage, .Up = .Ujiji},
		hint = "A LION WOULD NOT HAVE FITTED THE TUNNEL. YOU DO.",
	},
}

Thing :: enum u8 {
	None,
	Book,
	Knapsack,
	Boots,
	Mouse,
	Doctor,
	Viper,
	Diamond,
	Beans,
	Ring,
	Note,
	Chain,
	Cane,
	Alligator,
	Dog,
	Sapphire,
	Dagger,
	Corn,
	Nuts,
	Spear,
	Leopard,
}

Item :: struct {
	word:  string,
	also:  []string,
	name:  string,
	place: Place,
	worth: int, // points, at home
	look:  string,
}

ITEMS := [Thing]Item {
	.None = {},
	.Book = {"BOOK", {}, "A MODERN BOOK", .Bedroom, 0, "\"AFRICA, AND HOW TO SLEEP THROUGH IT.\" IT READS BEST IN BED."},
	.Knapsack = {"KNAPSACK", {"BAG", "PACK"}, "A FADED RED KNAPSACK", .Bedroom, 2, "DEEP, SOFT AND FULL OF CRUMBS. A MOUSE WOULD CALL IT A HOTEL."},
	.Boots = {"BOOTS", {"SHOES"}, "A PAIR OF HIKING BOOTS", .Bedroom, 0, "THEY HAVE BEEN PLACES. THEY WOULD LIKE TO GO AGAIN."},
	.Mouse = {"MOUSE", {}, "A TINY GREY MOUSE", .Boat, 0, "IT IS THE SIZE OF A THUMB AND AFRAID OF NOTHING."},
	.Doctor = {"LIVINGSTON", {"DOCTOR", "DR"}, "DR. LIVINGSTON", .Nowhere, 50, "HE HAS A HAT, A BEARD, AND THE AIR OF A MAN WAITING TO BE GREETED IN THE CORRECT WAY."},
	.Viper = {"VIPER", {"SNAKE"}, "A VICIOUS VIPER", .Tree, 0, "IT LOOKS BACK."},
	.Diamond = {"DIAMOND", {}, "A SPARKLING DIAMOND", .Cave, 15, "IT IS THE SIZE OF AN EGG, FOR A SMALL HEN."},
	.Beans = {"BEANS", {"COFFEE", "SACK"}, "A SACK OF COFFEE BEANS", .Overgrown, 0, "FRESH. SOMEBODY WOULD GIVE GOLD FOR THESE."},
	.Ring = {"RING", {}, "A GOLD RING", .Nowhere, 12, "THIN, BRIGHT, AND MADE BY SOMEBODY WHO WAS THINKING ABOUT COFFEE."},
	.Note = {"NOTE", {"PAPER"}, "A CRUMPLED NOTE", .Hut, 3, "THERE IS WRITING ON IT."},
	.Chain = {"CHAIN", {}, "A SILVER CHAIN", .Post, 15, "SOLID SILVER. THE TRADER USES IT TO KEEP THE DOOR OPEN."},
	.Cane = {"CANE", {"SUGAR", "FLUTE", "STALK"}, "A STALK OF SUGAR CANE", .Far_Sands, 15, "HOLLOW, STRAIGHT, AND ASKING TO BE WHITTLED ON A LONG WALK."},
	.Alligator = {"ALLIGATOR", {}, "A HUNGRY ALLIGATOR", .Marsh, 0, "IT IS A LONG WAY FROM FLORIDA. SO IS ITS LAST MEAL."},
	.Dog = {"DOG", {}, "A WILD DOG", .Deep, 0, "ALL TEETH AND OPINIONS. IT IS LYING ON SOMETHING."},
	.Sapphire = {"SAPPHIRE", {}, "A DEEP BLUE SAPPHIRE", .Nowhere, 10, "THE DOG WAS LYING ON IT. IT IS STILL WARM."},
	.Dagger = {"DAGGER", {"KNIFE"}, "A PEARL-HANDLED DAGGER", .Cavern, 10, "FOR OPENING LETTERS, IF ANY COME."},
	.Corn = {"CORN", {"EARS"}, "SOME EARS OF CORN", .Corn_Field, 5, "YELLOW AND SWEET. YOUR KITCHEN IS OUT OF IT."},
	.Nuts = {"GROUNDNUTS", {"NUTS", "PEANUTS"}, "A BATCH OF GROUNDNUTS", .Behind_Hut, 0, "ROASTED. ANYBODY WHO MINDS A SHOP ALL DAY WOULD LIKE SOME."},
	.Spear = {"SPEAR", {}, "A LONG SPEAR", .Nowhere, 3, "SHARP AT ONE END. NO VILLAGE WILL HAVE IT INSIDE THE GATE."},
	.Leopard = {"LEOPARD", {"CAT"}, "A LEOPARD", .Nowhere, 0, "BLACK, HUGE AND COMFORTABLE. IT IS NOT GOING TO MOVE FOR YOU."},
}
