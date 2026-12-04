package hangman

// Hangman. After Russell Starkey's listing (SoftSide, September 1979): two players, one typing a
// word or phrase of up to 26 characters for the other to guess, or solitary, with phrases from
// the program's DATA. A letter at a time; a hit shows the letter in every place it belongs, a
// miss adds a piece to the victim. Seven misses, or 120 seconds gone, and you're hung.
// The listing's phrases (lines 2400 to 2650) are kept, drawn at random without repeats until all
// have been used.
// Readings: spaces, digits and punctuation show from the start (the listing guessed the space for
// you and left an apostrophe or hyphen to be guessed); a letter already tried is not counted again
// (the listing counted a repeated hit as another hit and a repeated miss as another miss); the
// listing's last phrase, "ADD WORDS @ LINE 2700", was a note to the typist and is left out. The
// clock runs in real seconds (the listing counted passes of its loop).
// New here: more phrases after the listing's, and two-player games that take turns setting.
// Pure rules: no platform imports.

MAX_LEN :: 26
MISSES :: 7
TIME :: 120

// Lines 2400 to 2650.
LISTING_PHRASES := [?]string {
	"RUSSELL'S COMPUTER", "DIAMOND RING", "PRESIDENT JIMMY CARTER", "RADIO SHACK", "GOLF",
	"QUEEN", "GO FLY A KITE", "MASTERMIND", "HAWAII FIVE-O", "CALENDAR", "SPACE SHIP", "COMPUTER",
	"WORDS", "I LOVE YOU", "WEEKDAY", "INSTANT REPLAY", "KALEIDOSCOPE", "SEASON", "CORRESPONDENT",
	"FIRE TOWER", "VIDEO DISPLAY", "VICE-PRESIDENT MONDALE", "HELLO", "DAVID AND STEVEN", "STARS",
	"EMERGENCY", "HANGMAN GAME", "SEE SPOT RUN", "TRS-80", "LET'S GET A PIZZA", "CLOCK", "CATFISH",
	"ZUCCHINI", "KILOMETERS", "ALPHABET", "SHARK", "EXCAVATION", "CURRENCY", "HONEYSUCKLE", "JAGUAR",
	"FOOTBALL", "LUNAR ORBIT", "TELEPHONE", "STARSKY AND HUTCH", "BLACK AND WHITE", "BASKETBALL",
	"GUESS WHO?", "TAPE RECORDER", "BULLSEYE", "MERRY CHRISTMAS", "ORANGE JUICE", "MOTHER AND DADDY",
	"KIMBALL ORGAN", "MORK AND MINDY", "TONIGHT SHOW", "DOBERMAN PINSCHER", "MAILMAN", "DC-10 AIRPLANE",
	"FANTASY ISLAND", "EDEN", "MONKEY", "MEMORY BOARDS", "APPLE COMPUTER", "SOFTWARE", "BIG BIRD",
	"SOFTSIDE", "FORTRAN", "LINE PRINTER", "JACK AND JILL", "DISNEYLAND", "INDIANA", "INPUT OUTPUT",
	"OVERTIME", "EXPANSION INTERFACE", "SESAME STREET", "INFANT",
}

// New here: more of the same kind, from easy to hard.
MORE_PHRASES := [?]string {
	"RAINY AFTERNOON", "PEANUT BUTTER", "THUNDERSTORM", "LIGHTHOUSE", "WHEELBARROW", "PAPER AIRPLANE",
	"CASSETTE TAPE", "FLOPPY DISK", "KEYBOARD", "GRAPH PAPER", "TREASURE CHEST", "HOT AIR BALLOON",
	"RAILROAD CROSSING", "BIRTHDAY CAKE", "SNOWMAN", "PUMPKIN PIE", "JIGSAW PUZZLE", "TOOTHBRUSH",
	"BUTTERFLY", "CROSSWORD", "MARSHMALLOW", "SAXOPHONE", "TELESCOPE", "WATERMELON", "ROLLER SKATES",
	"SUBMARINE", "VOLCANO", "QUICKSAND", "BLIZZARD", "PINEAPPLE", "HARMONICA", "SKYSCRAPER",
	"MOUNTAIN GOAT", "CHECKERBOARD", "LEMONADE STAND", "FIREFLY", "OCTOPUS", "PENGUIN", "GIRAFFE",
	"SPELLING BEE", "SCHOOL BUS", "DRAGONFLY", "WALKIE TALKIE", "TIME LIMIT", "RUBBER DUCK",
	"SHOOTING STAR", "KANGAROO", "XYLOPHONE", "JUKEBOX", "QUARTERBACK", "BACK TO SCHOOL",
	"MACHINE LANGUAGE", "SOUND EFFECTS", "WIZARD", "PYRAMID", "BLOCK GRAPHICS", "GAME OVER",
	"NIGHT OWL", "COUNTDOWN", "EXCLAMATION POINT", "ZIGZAG", "BOOKWORM", "HAYSTACK", "JELLYFISH",
}

phrase_count :: proc() -> int {
	return len(LISTING_PHRASES) + len(MORE_PHRASES)
}

phrase :: proc(i: int) -> string {
	if i < len(LISTING_PHRASES) {return LISTING_PHRASES[i]}
	return MORE_PHRASES[i - len(LISTING_PHRASES)]
}

is_letter :: proc(c: u8) -> bool {return c >= 'A' && c <= 'Z'}

State :: enum {
	Playing,
	Won,
	Hung,
	Out_Of_Time,
}

Game :: struct {
	secret:    [MAX_LEN]u8,
	n:         int,
	shown:     [MAX_LEN]bool,
	tried:     bit_set['A' ..= 'Z'],
	missed:    [MISSES]u8, // the misses in order
	misses:    int,
	hits:      int,
	time_left: f32,
	state:     State,
}

// Picks phrases without repeats, the listing's I(X) flags.
Deck :: struct {
	used: [256]bool,
	left: int,
	rng:  u64,
}

next_random :: proc(d: ^Deck) -> f32 {
	x := d.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	d.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

deck_init :: proc(d: ^Deck, seed: u64) {
	d^ = {}
	d.rng = seed | 1
	for _ in 0 ..< 4 {next_random(d)}
	d.left = phrase_count()
}

draw_phrase :: proc(d: ^Deck) -> string {
	if d.left == 0 {
		d.used = {}
		d.left = phrase_count()
	}
	k := min(d.left - 1, int(next_random(d) * f32(d.left)))
	for i in 0 ..< phrase_count() {
		if d.used[i] {continue}
		if k == 0 {
			d.used[i] = true
			d.left -= 1
			return phrase(i)
		}
		k -= 1
	}
	return phrase(0)
}

// Upper-cases and trims what was typed; false if it has no letter in it.
start :: proc(g: ^Game, secret: string) -> bool {
	g^ = {}
	for i in 0 ..< len(secret) {
		if g.n >= MAX_LEN {break}
		c := secret[i]
		if c >= 'a' && c <= 'z' {c -= 32}
		if c < ' ' || c > 'Z' {continue}
		g.secret[g.n] = c
		g.n += 1
	}
	for g.n > 0 && g.secret[g.n - 1] == ' ' {g.n -= 1}
	any := false
	for i in 0 ..< g.n {
		if is_letter(g.secret[i]) {any = true} else {g.shown[i] = true}
	}
	g.time_left = TIME
	return any
}

Verdict :: enum {
	Hit,
	Miss,
	Repeat,
	Ignored,
}

guess :: proc(g: ^Game, ch: u8) -> Verdict {
	c := ch
	if c >= 'a' && c <= 'z' {c -= 32}
	if g.state != .Playing || !is_letter(c) {return .Ignored}
	if rune(c) in g.tried {return .Repeat}
	g.tried += {rune(c)}
	hit := false
	for i in 0 ..< g.n {
		if g.secret[i] == c {
			g.shown[i] = true
			hit = true
		}
	}
	if hit {
		g.hits += 1
		if solved(g) {g.state = .Won}
		return .Hit
	}
	g.missed[g.misses] = c
	g.misses += 1
	if g.misses >= MISSES {g.state = .Hung}
	return .Miss
}

solved :: proc(g: ^Game) -> bool {
	for i in 0 ..< g.n {
		if !g.shown[i] {return false}
	}
	return true
}

tick :: proc(g: ^Game, dt: f32) {
	if g.state != .Playing {return}
	g.time_left -= dt
	if g.time_left <= 0 {
		g.time_left = 0
		g.state = .Out_Of_Time
	}
}

// What the guesser sees: letters found, dashes for the rest (line 420).
masked :: proc(g: ^Game, buf: []u8) -> string {
	n := min(g.n, len(buf))
	for i in 0 ..< n {buf[i] = g.shown[i] ? g.secret[i] : '-'}
	return string(buf[:n])
}

secret :: proc(g: ^Game) -> string {
	return string(g.secret[:g.n])
}
