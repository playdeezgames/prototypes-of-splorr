package kidnapped

// The listing's 65 places (lines 10 to 75) and what lies in them (2000 to 2040), in our own words.

Dir :: enum u8 {North, East, South, West, Up, Down}
OUT :: 66

Room :: struct {
	text:  string,
	words: string, // what stands here and cannot be carried
	ways:  [Dir]int,
}

ROOMS := [OUT + 1]Room {
	0 = {},
	// ninth floor
	1 = {"A HALLWAY.", "", {.West = 4, .North = 2, .East = 8, .South = 7, .Up = 0, .Down = 0}},
	2 = {"AN OFFICE, WITH A BARE DESK.", "DESK", {.North = 3, .South = 1, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	3 = {"A CLOSET.", "", {.South = 2, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	4 = {"A HALLWAY.", "", {.North = 5, .East = 1, .South = 6, .West = 0, .Up = 0, .Down = 0}},
	5 = {"AN OFFICE. A TV SET IS ON, AND THERE IS A CLOCK ON THE WALL.", "TV,CLOCK", {.South = 4, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	6 = {"A RESTROOM. SOMEBODY HAS LEFT GRAFFITI ON THE WALL.", "GRAFFITI", {.North = 4, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	7 = {"AN OFFICE WITH AN OPEN WINDOW. THERE IS A SMALL LEDGE OUTSIDE.", "WINDOW,LEDGE", {.North = 1, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	8 = {"A HALLWAY.", "", {.West = 1, .North = 9, .South = 10, .East = 0, .Up = 0, .Down = 0}},
	9 = {"AN ELEVATOR. IT HAS ONE BUTTON, MARKED 'DOWN', AND A TRAP DOOR HIGH UP IN ITS CEILING.", "BUTTON,DOOR", {.South = 8, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	10 = {"A MAINTENANCE ROOM WITH A CABINET.", "CABINET", {.North = 8, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	11 = {"A CRAWLSPACE ON TOP OF THE ELEVATOR.", "WIRES", {.Down = 9, .North = 0, .East = 0, .South = 0, .West = 0, .Up = 0}},
	12 = {}, // the listing's narrow ledge, where nobody ever stands: it breaks
	// eighth
	13 = {"A HALLWAY.", "", {.West = 14, .South = 16, .North = 0, .East = 0, .Up = 0, .Down = 0}},
	14 = {"A VISITORS' LOUNGE WITH A LARGE AQUARIUM.", "AQUARIUM", {.West = 15, .East = 13, .North = 0, .South = 0, .Up = 0, .Down = 0}},
	15 = {"A CLOSET.", "", {.East = 14, .North = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	16 = {"AN OFFICE.", "", {.North = 13, .East = 17, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	17 = {"AN OFFICE WITH AN OPEN WINDOW AND A HEAVY DESK.", "WINDOW,DESK", {.West = 16, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	// seventh
	18 = {"A HALLWAY.", "", {.West = 20, .North = 19, .East = 24, .South = 21, .Up = 0, .Down = 0}},
	19 = {"AN OFFICE. A KEY-MAKING MACHINE STANDS IN THE CORNER.", "MACHINE", {.South = 18, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	20 = {"A TOOL CRIB.", "", {.East = 18, .North = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	21 = {"A HALLWAY.", "", {.North = 18, .East = 22, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	22 = {"AN OFFICE.", "", {.West = 21, .East = 23, .North = 0, .South = 0, .Up = 0, .Down = 0}},
	23 = {"A SMALL STORAGE ROOM.", "", {.West = 22, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	24 = {"A HALLWAY THAT ENDS AT A DOOR.", "DOOR", {.West = 18, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	25 = {"A NARROW STAIRWAY, WITH WOODEN STAIRS GOING DOWN.", "STAIRS", {.West = 24, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	// sixth
	26 = {"A HALLWAY.", "", {.West = 31, .North = 27, .East = 29, .South = 30, .Up = 0, .Down = 0}},
	27 = {"AN OFFICE.", "", {.North = 28, .South = 26, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	28 = {"A CLOSET.", "", {.South = 27, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	29 = {"A GAME ROOM.", "", {.West = 26, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	30 = {"AN OFFICE WITH A LOCKED DOOR.", "DOOR", {.North = 26, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	31 = {"A HALLWAY.", "", {.West = 33, .North = 32, .East = 26, .South = 0, .Up = 0, .Down = 0}},
	32 = {"A STOREROOM. THERE IS A STRING VENDING MACHINE, AND A SIGN ON THE WALL.", "MACHINE,SIGN", {.South = 31, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	33 = {"AN OFFICE WITH AN OPEN WINDOW. OUTSIDE RUNS A WIDE, LONG LEDGE.", "WINDOW,LEDGE", {.East = 31, .North = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	34 = {"A WIDE LEDGE BY A WINDOW, SIX FLOORS UP.", "WINDOW", {.West = 36, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	35 = {"THE VAULT. ITS ONE WINDOW GIVES ON THE LEDGE.", "WINDOW,LEDGE", {.West = 36, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	36 = {"A WIDE LEDGE BY ANOTHER WINDOW, SIX FLOORS UP.", "WINDOW", {.East = 34, .North = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	// fifth
	37 = {"A BIG OFFICE, WITH A WHOLE TYPING POOL AT WORK.", "TYPISTS", {.South = 41, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	38 = {"A HALLWAY.", "", {.East = 43, .North = 39, .South = 40, .West = 0, .Up = 0, .Down = 0}},
	39 = {"AN OFFICE.", "", {.South = 38, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	40 = {"AN OFFICE.", "", {.North = 38, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	41 = {"A HALLWAY.", "", {.West = 43, .North = 37, .South = 42, .East = 0, .Up = 0, .Down = 0}},
	42 = {"AN OFFICE. THERE IS A BUTTON ON THE WALL.", "BUTTON", {.North = 41, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	43 = {"A HALLWAY WITH A DOOR.", "DOOR", {.West = 38, .East = 41, .North = 0, .South = 0, .Up = 0, .Down = 0}},
	44 = {"A STAIRCASE. THE STAIRS GO DOWN.", "STAIRS,DOOR", {.North = 0, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	// fourth
	45 = {"A HALLWAY.", "", {.North = 46, .East = 48, .South = 47, .West = 0, .Up = 0, .Down = 0}},
	46 = {"AN OFFICE. THERE IS A BUTTON ON THE WALL.", "BUTTON", {.South = 45, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	47 = {"A LIBRARY. SOMEBODY HAS BORROWED NEARLY ALL OF IT.", "", {.North = 45, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	48 = {"THE SWIM ROOM, WEST SIDE.", "POOL", {.West = 45, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	49 = {"THE SWIM ROOM, EAST SIDE. THE POOL IS BEHIND YOU.", "POOL", {.North = 50, .East = 51, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	50 = {"A LAUNDRY ROOM.", "", {.South = 49, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	51 = {"A DINING ROOM WITH AN OPEN WINDOW.", "WINDOW", {.West = 49, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	// third
	52 = {"A HALLWAY.", "", {.North = 53, .East = 54, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	53 = {"A RESTROOM. THERE IS GRAFFITI ON THE WALL.", "GRAFFITI", {.South = 52, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	54 = {"A HALLWAY.", "", {.West = 52, .East = 55, .North = 0, .South = 0, .Up = 0, .Down = 0}},
	55 = {"A HALLWAY THAT ENDS AT A STEEL DOOR.", "DOOR", {.West = 54, .North = 56, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	56 = {"A LABORATORY. IT HAS BEEN LEFT IN A HURRY.", "", {.South = 55, .North = 0, .East = 0, .West = 0, .Up = 0, .Down = 0}},
	57 = {"A CHILD'S PLAYROOM. A SLIDE GOES DOWN THROUGH A HOLE IN THE FLOOR.", "SLIDE", {.North = 55, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	// second
	58 = {"AN OFFICE WITH A WATER COOLER.", "COOLER,ALLIGATOR", {.West = 59, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	59 = {"A LOUNGE. THERE IS A TRAP DOOR IN THE CEILING, WIDE OPEN AND FAR TOO HIGH.", "PLANT,DOOR", {.East = 58, .North = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	60 = {"A CRAWLWAY OVER THE CEILING. THE PLANT'S TOP POKES THROUGH A TRAP DOOR.", "PLANT", {.East = 61, .North = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	61 = {"A CRAWLWAY, WITH ANOTHER TRAP DOOR IN ITS FLOOR.", "DOOR", {.West = 60, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	62 = {"A STAIRCASE. THE STAIRS GO DOWN.", "STAIRS", {.North = 0, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	// first
	63 = {"A LOUNGE WITH A GRAND PIANO.", "PIANO", {.East = 64, .North = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	64 = {"A HALLWAY, OF WHICH THE EAST HALF IS QUICKSAND. BEYOND IT IS THE FRONT ENTRANCE, WITH A LARGE HOOK BY IT. ON THIS SIDE THERE IS A TENT STAKE.", "QUICKSAND,HOOK,STAKE", {.West = 63, .North = 0, .East = 0, .South = 0, .Up = 0, .Down = 0}},
	65 = {"THE ENTRANCE HALL. THERE IS THE FRONT DOOR!", "DOOR", {.North = 0, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
	OUT = {"OUT IN THE STREET, IN THE SUN.", "", {.North = 0, .East = 0, .South = 0, .West = 0, .Up = 0, .Down = 0}},
}

floor_of :: proc(room: int) -> int {
	switch room {
	case 1 ..= 11:
		return 9
	case 13 ..= 17:
		return 8
	case 18 ..= 25:
		return 7
	case 26 ..= 36:
		return 6
	case 37 ..= 44:
		return 5
	case 45 ..= 51:
		return 4
	case 52 ..= 57:
		return 3
	case 58 ..= 62:
		return 2
	case 63 ..= 65:
		return 1
	}
	return 0
}

Item :: enum u8 {
	Note, Chair, Broom, Cabinet_Key, Flashlight, Tape,
	Rope, Pill, Piranha,
	Glue, Step, Copper, Crude_Key,
	Tank, Balloon, Gun, Dollar, String,
	Yarn, Needles, Small_Key,
	Book, Umbrella,
	Solution, Fluid,
	Cup, Flute,
	Booklet, Long_Rope, Piano_Key,
}

Thing :: struct {
	name: string,
	word: string, // its last word, which is how it is called
	home: int, // 0: not to be seen at first
}

THINGS := [Item]Thing {
	.Note        = {"A PAPER NOTE", "NOTE", 2},
	.Chair       = {"A CHAIR", "CHAIR", 2},
	.Broom       = {"A LONG BROOM", "BROOM", 3},
	.Cabinet_Key = {"A KEY ON A KEY RING", "KEY", 0},
	.Flashlight  = {"A FLASHLIGHT", "FLASHLIGHT", 0},
	.Tape        = {"ELECTRICAL TAPE", "TAPE", 0},
	.Rope        = {"A ROPE", "ROPE", 15},
	.Pill        = {"A SLEEPING PILL", "PILL", 16},
	.Piranha     = {"A SLEEPING PIRANHA", "PIRANHA", 0},
	.Glue        = {"SUPER GLUE", "GLUE", 20},
	.Step        = {"A WOODEN STAIR STEP", "STEP", 20},
	.Copper      = {"A THICK COPPER SHEET", "COPPER", 23},
	.Crude_Key   = {"A CRUDE COPPER KEY", "KEY", 0},
	.Tank        = {"A TANK OF HELIUM", "TANK", 28},
	.Balloon     = {"A LARGE LIMP BALLOON", "BALLOON", 29},
	.Gun         = {"A GUN", "GUN", 30},
	.Dollar      = {"A DOLLAR", "DOLLAR", 0},
	.String      = {"A LONG STRING", "STRING", 0},
	.Yarn        = {"A BALL OF YARN", "YARN", 39},
	.Needles     = {"KNITTING NEEDLES", "NEEDLES", 40},
	.Small_Key   = {"A SMALL KEY", "KEY", 37},
	.Book        = {"A BOOK", "BOOK", 47},
	.Umbrella    = {"A NANNY'S BIG UMBRELLA", "UMBRELLA", 50},
	.Solution    = {"A JAR OF YELLOW SOLUTION", "SOLUTION", 56},
	.Fluid       = {"A JAR OF FLUID", "FLUID", 56},
	.Cup         = {"A PAPER CUP", "CUP", 58},
	.Flute       = {"A FLUTE", "FLUTE", 61},
	.Booklet     = {"A SMALL BOOK", "BOOK", 64},
	.Long_Rope   = {"A LONG ROPE WITH A HOOK", "ROPE", 63},
	.Piano_Key   = {"A KEY OUT OF A PIANO", "KEY", 0},
}
