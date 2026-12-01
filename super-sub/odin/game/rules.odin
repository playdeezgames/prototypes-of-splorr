package supersub

// Super Sub. After "Super Sub" by Michael Winter (SoftSide, May 1979; version 3.2, January 1979).
// From the listing, on its 128 by 48 screen: the playing area is boxed by x 10 and 122, rows 0 and
// 46; 47 mines are scattered at random (x 13-121, rows 4-40) and redrawn after every sinking. The
// sub sits on the bottom: a nine-cell hull on row 45, a two-cell tower on row 44 and a periscope on
// row 43 at the hull's fifth cell. The arrows move it one column (hull from x 11 to 121); it cannot
// move while its torpedo runs. The up arrow fires a torpedo straight up from row 42, one at a time;
// it rises a row a step and is spent at row 2; if it meets anything it is destroyed, unless it meets
// a ship's hull inside the kill zone, which sinks the ship. Ships cross one at a time at a random
// depth (hull row 4-35), right to left or left to right, never the same kind and course twice in a
// row: a small fast P.T. boat (six long), a large slow cruiser (ten) and a very large very slow
// tanker (fourteen); a ship plows away the mines it sails through. A ship drops a depth charge as
// its stern passes three columns beyond the periscope; the charge sinks one row each time the ship
// moves and destroys the sub if it reaches row 44 over the hull. The level sets the torpedoes
// (Easy 20, Hard 14, Very Hard 9, Expert 4) and the kill zone: Easy anywhere on the hull, Hard the
// six cells at the stern, Very Hard five, Expert the second to fourth from the stern. The game ends
// when the sub is sunk, or when a new ship is due and no torpedoes are left: then the listing's
// bonus (Hard 8, Very Hard and Expert 10) and its rating.
// Readings: the listing measures the kill zone with one formula for both courses, so on the harder
// levels it misses every ship sailing right to left; here it is measured from each ship's stern,
// as the instructions describe ("hit closer to the ship's rear"). The listing moves the sub,
// torpedo and charge only as fast as the ship crawls; here the sub and torpedo keep one pace.
// Pure rules: no platform imports.

WIDTH :: 128
HEIGHT :: 48
TICK :: f32(1.0 / 30.0)

LEFT_WALL :: 10
RIGHT_WALL :: 122
BOTTOM :: 46
HULL_ROW :: 45
TOWER_ROW :: 44
SCOPE_ROW :: 43
SUB_LEN :: 9
SUB_MIN :: 11 // hull's left cell
SUB_MAX :: 113
TORPEDO_START :: 42
TORPEDO_END :: 2
MINES :: 47
CHARGE_HIT_ROW :: 44

Level :: enum {
	Easy,
	Hard,
	Very_Hard,
	Expert,
}

LEVEL_NAMES := [Level]string{.Easy = "EASY", .Hard = "HARD", .Very_Hard = "VERY HARD", .Expert = "EXPERT"}
TORPEDOES := [Level]int{.Easy = 20, .Hard = 14, .Very_Hard = 9, .Expert = 4}
BONUS := [Level]int{.Easy = 0, .Hard = 8, .Very_Hard = 10, .Expert = 10}

Kind :: enum {
	PT_Boat,
	Cruiser,
	Tanker,
}

KIND_NAMES := [Kind]string{.PT_Boat = "P.T. BOAT", .Cruiser = "CRUISER", .Tanker = "TANKER"}
SHIP_LEN := [Kind]int{.PT_Boat = 6, .Cruiser = 10, .Tanker = 14}
// ticks per column
SHIP_PACE := [Kind]int{.PT_Boat = 1, .Cruiser = 2, .Tanker = 4}

// Decks above the hull, as cell ranges from the bow (row -1, then row -2), from the listing.
Deck :: struct {
	from, to: int, // inclusive, cells counted from the bow; to < from means none
}
DECK1 := [Kind]Deck{.PT_Boat = {1, 4}, .Cruiser = {2, 5}, .Tanker = {5, 11}}
DECK2 := [Kind]Deck{.PT_Boat = {1, 0}, .Cruiser = {4, 4}, .Tanker = {6, 9}}

OCEANS := [6]string{"NORTH ATLANTIC", "NORTH PACIFIC", "INDIAN", "ARCTIC", "SOUTH ATLANTIC", "SOUTH PACIFIC"}

Event :: enum {
	Fire,
	Torpedo_Lost, // hit a mine or a ship outside the zone
	Mine_Hit,
	Glance, // hit a ship, but not in the zone
	Sunk,
	New_Ship,
	Charge_Dropped,
	Charge_Missed,
	Sub_Destroyed,
	Game_Over,
}

Point :: struct {
	x, y: int,
}

Ship :: struct {
	active: bool,
	kind:   Kind,
	ltr:    bool, // sailing left to right
	x:      int, // leftmost hull cell
	z:      int, // hull row
	pace:   int,
	dropped: bool,
}

Torpedo :: struct {
	active: bool,
	x, y:   int,
}

Charge :: struct {
	active: bool,
	x, y:   int,
}

Game :: struct {
	level:     Level,
	ocean:     int,
	sub:       int, // hull's left cell (K2)
	torpedoes: int, // DO
	sunk:      int, // SC
	mines:     [dynamic]Point,
	ship:      Ship,
	last:      int, // last ship's kind*2+course, so no repeat (G<>GB)
	torpedo:   Torpedo,
	charge:    Charge,
	move:      int, // -1, 0, +1 while an arrow is held
	acc:       f32,
	over:      bool,
	destroyed: bool,
	score:     int, // sunk plus the bonus, set at the end
	events:    bit_set[Event],
	hit_at:    Point, // where the last blast was
	pause:     int, // ticks to hold after a sinking
	sunk_kind: Kind,
	rng:       u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

// 0 ..< n
rand_int :: proc(g: ^Game, n: int) -> int {
	return min(n - 1, int(next_random(g) * f32(n)))
}

new_game :: proc(g: ^Game, seed: u64, level: Level) {
	mines := g.mines
	clear(&mines)
	g^ = {}
	g.mines = mines
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.level = level
	g.torpedoes = TORPEDOES[level]
	g.ocean = rand_int(g, len(OCEANS))
	g.sub = 56
	g.last = -1
	scatter_mines(g)
	next_ship(g)
}

destroy :: proc(g: ^Game) {
	delete(g.mines)
	g.mines = nil
}

scatter_mines :: proc(g: ^Game) {
	clear(&g.mines)
	for _ in 0 ..< MINES {
		append(&g.mines, Point{rand_int(g, 109) + 13, rand_int(g, 37) + 4})
	}
}

scope_x :: proc(g: ^Game) -> int {return g.sub + 4}

// The ship's hull cells are x ..< x+len on row z; its stern is the end it sails away from.
stern_x :: proc(s: Ship) -> int {
	return s.ltr ? s.x : s.x + SHIP_LEN[s.kind] - 1
}

// Cells of a ship's decks above the hull, as columns, for row z-1 (deck 1) and z-2 (deck 2).
deck_cells :: proc(s: Ship, d: Deck) -> (lo, hi: int, ok: bool) {
	if d.to < d.from {return 0, 0, false}
	n := SHIP_LEN[s.kind]
	if s.ltr {
		// the bow is the right end
		return s.x + n - 1 - d.to, s.x + n - 1 - d.from, true
	}
	return s.x + d.from, s.x + d.to, true
}

ship_occupies :: proc(s: Ship, x, y: int) -> bool {
	if !s.active {return false}
	n := SHIP_LEN[s.kind]
	if y == s.z {return x >= s.x && x < s.x + n}
	if y == s.z - 1 {
		lo, hi, ok := deck_cells(s, DECK1[s.kind])
		return ok && x >= lo && x <= hi
	}
	if y == s.z - 2 {
		lo, hi, ok := deck_cells(s, DECK2[s.kind])
		return ok && x >= lo && x <= hi
	}
	return false
}

// Whether a torpedo striking the hull at column x sinks the ship on this level.
in_kill_zone :: proc(level: Level, s: Ship, x: int) -> bool {
	d := abs(x - stern_x(s)) // cells from the stern
	switch level {
	case .Easy:
		return true
	case .Hard:
		return d <= 5
	case .Very_Hard:
		return d <= 4
	case .Expert:
		return d >= 1 && d <= 3
	}
	return false
}

mine_at :: proc(g: ^Game, x, y: int) -> int {
	for m, i in g.mines {
		if m.x == x && m.y == y {return i}
	}
	return -1
}

next_ship :: proc(g: ^Game) {
	g.ship = {}
	if g.torpedoes <= 0 {
		end_game(g, false)
		return
	}
	pick := 0
	for {
		pick = rand_int(g, 6)
		if pick != g.last {break}
	}
	g.last = pick
	kind := Kind(pick % 3)
	ltr := pick >= 3
	n := SHIP_LEN[kind]
	g.ship = Ship {
		active = true,
		kind   = kind,
		ltr    = ltr,
		x      = ltr ? LEFT_WALL + 1 : RIGHT_WALL - n,
		z      = rand_int(g, 32) + 4,
	}
	plow(g)
	g.events += {.New_Ship}
}

// A ship sails through mines and sweeps them away.
plow :: proc(g: ^Game) {
	for i := len(g.mines) - 1; i >= 0; i -= 1 {
		m := g.mines[i]
		if ship_occupies(g.ship, m.x, m.y) {unordered_remove(&g.mines, i)}
	}
}

end_game :: proc(g: ^Game, destroyed: bool) {
	if g.over {return}
	g.over = true
	g.destroyed = destroyed
	g.ship.active = false
	g.torpedo.active = false
	g.charge.active = false
	g.score = g.sunk + (destroyed ? 0 : BONUS[g.level])
	g.events += {.Game_Over}
	if destroyed {g.events += {.Sub_Destroyed}}
}

// The listing's ratings, from the score with the bonus.
rating :: proc(score: int) -> string {
	if score > 18 {return "GREAT WORK CAPTAIN! I AM GOING TO RECOMMEND A PROMOTION!!"}
	if score > 14 {return "NOT BAD. COULD BE BETTER, BUT NOT BAD. BETTER LUCK NEXT TIME!!"}
	if score > 10 {return "HOPE YOU'RE A BEGINNER WITH A SCORE LIKE THAT!! IMPROVE ON IT NEXT TIME!"}
	return "A DISGRACE TO THE NAVY!! YOU HAD BETTER DO BETTER NEXT TIME!"
}

can_fire :: proc(g: ^Game) -> bool {
	return !g.over && !g.torpedo.active && g.torpedoes > 0
}

fire :: proc(g: ^Game) {
	if !can_fire(g) {return}
	g.torpedoes -= 1
	g.torpedo = {true, scope_x(g), TORPEDO_START}
	g.events += {.Fire}
}

update :: proc(g: ^Game, dt: f32) {
	g.acc += dt
	for g.acc >= TICK {
		g.acc -= TICK
		tick(g)
	}
}

tick :: proc(g: ^Game) {
	if g.over {return}
	if g.pause > 0 {
		g.pause -= 1
		return
	}
	// the sub, only while no torpedo runs
	if !g.torpedo.active && g.move != 0 {
		g.sub = clamp(g.sub + g.move, SUB_MIN, SUB_MAX)
	}
	step_torpedo(g)
	if g.over {return}
	if g.ship.active {
		g.ship.pace += 1
		if g.ship.pace >= SHIP_PACE[g.ship.kind] {
			g.ship.pace = 0
			step_ship(g)
		}
	} else if g.charge.active {
		step_charge(g) // a charge still sinking holds the next ship back
	} else if g.torpedoes > 0 || !g.torpedo.active {
		next_ship(g)
	}
}

step_torpedo :: proc(g: ^Game) {
	t := &g.torpedo
	if !t.active {return}
	ahead := t.y - 1
	if ship_occupies(g.ship, t.x, ahead) {
		t.active = false
		g.hit_at = {t.x, ahead}
		if ahead == g.ship.z && in_kill_zone(g.level, g.ship, t.x) {
			g.sunk += 1
			g.sunk_kind = g.ship.kind
			g.ship.active = false
			g.charge.active = false
			g.events += {.Sunk}
			g.pause = 30
			scatter_mines(g) // the listing redraws the whole ocean after a sinking
		} else {
			g.events += {.Glance, .Torpedo_Lost}
		}
		return
	}
	if mi := mine_at(g, t.x, ahead); mi >= 0 {
		t.active = false
		g.hit_at = {t.x, ahead}
		g.events += {.Mine_Hit, .Torpedo_Lost}
		return
	}
	t.y = ahead
	if t.y <= TORPEDO_END {t.active = false}
}

step_ship :: proc(g: ^Game) {
	s := &g.ship
	n := SHIP_LEN[s.kind]
	s.x += s.ltr ? 1 : -1
	plow(g)
	// the depth charge, dropped just behind the stern once it is three past the periscope
	behind := s.ltr ? s.x - 1 : s.x + n
	if !g.charge.active && behind == scope_x(g) + (s.ltr ? -3 : 3) {
		g.charge = {true, behind, s.z}
		g.events += {.Charge_Dropped}
	}
	// the charge sinks a row each time the ship moves
	step_charge(g)
	if g.over {return}
	done := s.ltr ? s.x + n - 1 >= RIGHT_WALL - 1 : s.x <= LEFT_WALL + 1
	if done {
		s.active = false
	}
}

step_charge :: proc(g: ^Game) {
	c := &g.charge
	if !c.active {return}
	c.y += 1
	if c.y == CHARGE_HIT_ROW && c.x >= g.sub && c.x < g.sub + SUB_LEN {
		g.hit_at = {c.x, CHARGE_HIT_ROW}
		end_game(g, true)
		return
	}
	if c.y > CHARGE_HIT_ROW {
		c.active = false
		g.events += {.Charge_Missed}
	}
}
