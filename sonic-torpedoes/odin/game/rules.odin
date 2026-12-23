package game

// Sonic Torpedoes, after Phillip Case's listing (SoftSide, March 1980): a fixed launcher, twenty
// torpedoes, 799 units of time, and three kinds of ship passing over one at a time. The screen is the
// listing's 128 by 48 pixels, and a hit is a torpedo beside a lit one, as there.
//
// Patrol is the listing. Two are added: Raid (each kind of ship has its own speed, they come at three
// heights and from both sides) and Sonar (ships of any speed that show themselves only at a ping).
// As printed the game ends as the twentieth torpedo leaves, so that Ace Shot cannot be had; here it
// is let finish.

SHOTS :: 20
TIME :: 799
STEPS_A_SECOND :: 14.0
LAUNCHER_X :: 62 // line 130
FROM_Y :: 40 // line 180
BLAST :: 15 // line 270
PING_EVERY :: 9 // steps

Class :: enum {
	Patrol,
	Raid,
	Sonar,
}

Event :: enum {
	None,
	Passed,
	Missed, // the torpedo has gone off the top
	Hit,
	No_Time,
	No_Shots,
}

Game :: struct {
	class: Class,
	kind:  int, // 0 to 2
	x:     f32, // the ship's left edge, in pixels
	speed: f32, // pixels a step, negative from the right
	y:     int, // its top
	q:     int, // the torpedo's height, or 0
	blast: int, // steps left of an explosion
	steps: int, // since this ship came
	hits:  int,
	shots: int,
	time:  int,
	over:  bool,
	rng:   u64,
}

// The ships' graphics characters, two rows of up to eight (lines 40 to 60).
SHIPS := [3][2][8]u8 {
	{{0, 0, 0, 152, 179, 164, 0, 0}, {0, 138, 131, 138, 131, 133, 131, 133}},
	{{0, 160, 188, 144, 0, 0, 0, 0}, {131, 131, 131, 131, 131, 0, 0, 0}},
	{{0, 168, 169, 0, 0, 0, 0, 0}, {138, 139, 139, 139, 0, 0, 0, 0}},
}
WIDTH := [3]int{16, 10, 8}
RAID_SPEED := [3]f32{1.5, 2, 3}
SONAR_SPEED := [4]f32{1.5, 2, 2.5, 3}

next :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 20) % u64(n))
}

start :: proc(g: ^Game, class: Class, seed: u64) {
	g^ = {class = class, shots = SHOTS, time = TIME, rng = seed | 1}
	for _ in 0 ..< 6 {next(g, 2)}
	new_ship(g)
}

new_ship :: proc(g: ^Game) {
	g.kind = next(g, 3)
	g.steps = 0
	g.y = 0
	g.speed = 2
	switch g.class {
	case .Patrol:
	case .Raid:
		g.speed = RAID_SPEED[g.kind]
		g.y = next(g, 3) * 6
	case .Sonar:
		g.speed = SONAR_SPEED[next(g, 4)]
	}
	g.x = 4 // line 170 counts from the second character
	if g.class != .Patrol && next(g, 2) == 0 {
		g.speed = -g.speed
		g.x = f32(124 - WIDTH[g.kind])
	}
}

// Is this pixel of the screen part of the ship?
lit :: proc(g: ^Game, px, py: int) -> bool {
	x, y := px - int(g.x), py - g.y
	if x < 0 || x >= 16 || y < 0 || y >= 6 {return false}
	c := SHIPS[g.kind][y / 3][x / 2]
	return c > 128 && (c - 128) & (1 << uint((y % 3) * 2 + x % 2)) != 0
}

can_fire :: proc(g: ^Game) -> bool {return !g.over && g.q == 0 && g.blast == 0 && g.shots > 0}

fire :: proc(g: ^Game) -> bool {
	if !can_fire(g) {return false}
	g.q = FROM_Y
	g.shots -= 1
	return true
}

pinged :: proc(g: ^Game) -> bool {return g.class != .Sonar || g.blast > 0 || g.steps % PING_EVERY < 2}

// One step of the ship, and two pixels of the torpedo's climb.
advance :: proc(g: ^Game) -> Event {
	if g.over {return .None}
	g.time -= 1
	if g.time < 1 {
		g.time = 0
		g.over = true
		return .No_Time
	}
	if g.blast > 0 {
		g.blast -= 1
		if g.blast == 0 {
			if g.shots == 0 {g.over = true; return .No_Shots}
			new_ship(g)
		}
		return .None
	}
	e := Event.None
	if g.q > 0 {
		g.q = max(g.q - 2, 0)
		if g.q > 0 && (lit(g, LAUNCHER_X, g.q - 1) || lit(g, LAUNCHER_X, g.q) || lit(g, LAUNCHER_X, g.q + 1)) {
			g.hits += 1
			g.q = 0
			g.blast = BLAST
			return .Hit
		}
		if g.q == 0 {
			if g.shots == 0 {g.over = true; return .No_Shots}
			e = .Missed
		}
	}
	g.x += g.speed
	g.steps += 1
	if g.speed > 0 ? g.x > 110 : g.x < 2 {
		new_ship(g)
		return .Passed
	}
	return e
}

// Line 340.
rating :: proc(hits: int) -> string {
	switch {
	case hits > 19:
		return "ACE SHOT"
	case hits > 16:
		return "MARKSMAN"
	case hits > 13:
		return "VERY GOOD"
	case hits > 9:
		return "GOOD"
	case hits > 7:
		return "FAIR"
	}
	return "GRANNY"
}
