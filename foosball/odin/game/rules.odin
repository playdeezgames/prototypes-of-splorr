package foosball

// Foosball. After "Foosball" (inside the listing, "Grid Ball") by Douglas Johnson (SoftSide, September 1980): a ball,
// two ends without goalkeepers, and three rods of men for each side, which all move together.
// From the listing: the field of 40 by 40, the rods at 4, 16 and 28 for orange and 10, 22 and 34 for yellow, men every
// 12 squares, so that a man who leaves at the top is followed by one from the bottom, their three sizes (3, 6 or 9
// of the 12), the ball that turns back from any man, whoever's he is, the slant that depends on where it hits him, and
// 15 goals to win.
// Changed: everything moves smoothly instead of a square at a time, the slant has every value between the listing's
// three, the ball gets a little faster with every touch, a goal sends the next ball toward whoever scored, and a game
// may also be to 5. A computer can play yellow, at three levels.

import "core:math"

SIZE :: 40
EVERY :: 12
REACH :: 0.9 // from a rod's middle to where the ball turns
RODS := [2][3]f32{{4.5, 16.5, 28.5}, {10.5, 22.5, 34.5}}
SPEEDS := [3]f32{13, 18, 24}
TOUCH :: 0.5
MOST :: 1.9 // times the first speed
HAND :: 60 // how fast a pointer can pull the rods

Level :: enum u8 {
	Easy,
	Fair,
	Hard,
}

QUICK := [Level]f32{.Easy = 8, .Fair = 15, .Hard = 24}
SHAKY := [Level]f32{.Easy = 4, .Fair = 1.8, .Hard = 0.4}

Event :: enum u8 {
	Kick,
	Wall,
	Goal,
}

Game :: struct {
	x, y:     f32,
	dx:       f32, // -1 or 1
	slant:    f32, // -1 to 1
	pace:     f32,
	base:     f32,
	at:       [2]f32, // where the men's upper edges are, 0 to 12
	men:      f32, // how tall
	score:    [2]int,
	to:       int,
	playing:  bool, // the ball is moving
	touches:  int,
	level:    Level,
	plan:     [2]f32, // the computer's: where on the man to take the ball
	planned:  [2]bool,
	events:   bit_set[Event],
	scorer:   int,
	rng:      u64,
}

roll :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return f32((g.rng >> 20) % 100000) / 100000
}

start :: proc(g: ^Game, men, speed, to: int, level: Level, seed: u64) {
	g^ = Game{men = f32(men * 3), base = SPEEDS[speed], to = to, level = level, rng = seed | 1}
	for _ in 0 ..< 5 {roll(g)}
	g.at = {4, 4}
	place(g, roll(g) < 0.5 ? 1 : -1)
}

place :: proc(g: ^Game, dx: f32) {
	g.x, g.y = 19.5, 19.5
	g.dx, g.slant, g.pace = dx, 0, g.base
	g.playing, g.touches = false, 0
	g.planned = {}
}

serve :: proc(g: ^Game) {
	if g.playing || won(g) >= 0 {return}
	g.playing = true
	g.slant = (roll(g) - 0.5) * 1.2
}

won :: proc(g: ^Game) -> int {
	for p in 0 ..< 2 {if g.score[p] >= g.to {return p}}
	return -1
}

around :: proc(v: f32) -> f32 {return v - math.floor(v / EVERY) * EVERY}

move :: proc(g: ^Game, p: int, by: f32) {g.at[p] = around(g.at[p] + by)}

// Pulls the rods so that a man's middle comes to y, by the shorter way.
pull :: proc(g: ^Game, p: int, y, most: f32) {
	d := around(y - g.men / 2 - g.at[p])
	if d > EVERY / 2 {d -= EVERY}
	move(g, p, clamp(d, -most, most))
}

// How far down a man the point y is, and whether there is a man there.
on_man :: proc(g: ^Game, p: int, y: f32) -> (f32, bool) {
	o := around(y - g.at[p])
	return o, o <= g.men
}

step :: proc(g: ^Game, dt: f32, computer := false) {
	if computer {think(g, 1, dt)}
	if !g.playing {return}
	left := dt
	for left > 0 && g.playing {
		d := min(left, 0.01)
		left -= d
		glide(g, d)
	}
}

@(private)
glide :: proc(g: ^Game, d: f32) {
	was := g.x
	g.x += g.dx * g.pace * d
	g.y += g.slant * g.pace * d
	if g.y < 0.5 || g.y > SIZE - 0.5 {
		g.y = g.y < 0.5 ? 1 - g.y : 2 * SIZE - 1 - g.y
		g.slant = -g.slant
		g.events += {.Wall}
	}
	for p in 0 ..< 2 {
		for r in RODS[p] {
			face := r - g.dx * REACH
			if !(g.dx > 0 && was < face && g.x >= face || g.dx < 0 && was > face && g.x <= face) {continue}
			o, hit := on_man(g, p, g.y)
			if !hit {continue}
			g.x = face
			g.dx = -g.dx
			g.slant = clamp(o / g.men * 2 - 1, -1, 1)
			g.touches += 1
			g.pace = min(g.pace + TOUCH, g.base * MOST)
			g.planned = {}
			g.events += {.Kick}
			return
		}
	}
	if g.x < 0 || g.x > SIZE {
		g.scorer = g.x < 0 ? 1 : 0
		g.score[g.scorer] += 1
		g.events += {.Goal}
		place(g, g.scorer == 0 ? -1 : 1)
	}
}

// ---- the computer ----

// Where the ball will be when it gets to x.
ahead :: proc(g: ^Game, x: f32) -> f32 {
	y := g.y + g.slant * abs(x - g.x) - 0.5
	span := f32(SIZE - 1)
	y = y - math.floor(y / (2 * span)) * 2 * span
	return (y > span ? 2 * span - y : y) + 0.5
}

think :: proc(g: ^Game, p: int, dt: f32) {
	if !g.playing {return}
	// the next of its own rods that the ball comes to
	home := p == 0 ? f32(-1) : 1
	next, found := f32(0), false
	for r in RODS[p] {
		face := r - g.dx * REACH
		if (face - g.x) * g.dx > 0 && (!found || abs(face - g.x) < abs(next - g.x)) {next, found = face, true}
	}
	if !found {return}
	if !g.planned[p] {
		g.planned[p] = true
		// where to take the ball: off the middle, to give it a slant, and never quite where it means to
		g.plan[p] = (roll(g) - 0.5) * g.men * 0.6 + (roll(g) * 2 - 1) * SHAKY[g.level] * g.men / 6
	}
	y := ahead(g, next)
	want: f32
	if g.dx == home {want = y - g.plan[p]} else {
		// going the right way: out of its path
		want = y + EVERY / 2 + g.plan[p] * 0.2
	}
	pull(g, p, want, QUICK[g.level] * dt)
}
