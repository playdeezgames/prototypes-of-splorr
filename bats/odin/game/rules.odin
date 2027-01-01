package bats

// Bats, after John Baker, D.V.M.'s program for the S-80 (SoftSide, June 1981). A field of electric fences, and bats
// that fly straight at you whatever is in the way. A bat that meets a fence or another bat is gone; you win when none
// are left. Step in eight directions, wait, or jump to somewhere at random, which may be a fence. New here: a run of
// caves with two more bats in each, three lives, points, and no cave that is lost before you have moved.

FW :: 21
FH :: 13
FENCES :: 38
MAX :: 40
LIVES :: 3

Event :: enum {Moved, Jumped, Zapped_Bat, Bumped_Bat, Fence, Bitten, Cleared, Over}
Events :: bit_set[Event]

Bat :: struct {
	on:     bool,
	x, y:   int,
	px, py: int, // where it was before this turn
	fell:   bool, // gone this very turn
}

Game :: struct {
	fence:  [FH][FW]bool,
	bat:    [MAX]Bat,
	x, y:   int,
	px, py: int,
	cave:   int,
	lives:  int,
	score:  int,
	killed: int, // in this cave
	moves:  int,
	jumps:  int,
	bonus:  int, // what the last cave paid on top
	down:   bool, // a life is lost; begin() again
	clear:  bool,
	over:   bool,
	rng:    u64,
}

roll :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

swarm :: proc(cave: int) -> int {return min(4 + 2 * cave, MAX)}

start :: proc(g: ^Game, seed: u64) {
	g^ = {rng = seed | 1, cave = 1, lives = LIVES}
	for _ in 0 ..< 8 {roll(g, 2)}
	begin(g)
}

left :: proc(g: ^Game) -> (n: int) {
	for b in g.bat {n += int(b.on)}
	return
}

// Deals the cave again until there is a step that lives through the first two turns.
begin :: proc(g: ^Game) {
	for {
		g.fence, g.bat = {}, {}
		for x in 0 ..< FW {g.fence[0][x] = true; g.fence[FH - 1][x] = true}
		for y in 0 ..< FH {g.fence[y][0] = true; g.fence[y][FW - 1] = true}
		for _ in 0 ..< FENCES {g.fence[1 + roll(g, FH - 2)][1 + roll(g, FW - 2)] = true}
		spot :: proc(g: ^Game) -> (x, y: int) {
			for {
				x, y = 1 + roll(g, FW - 2), 1 + roll(g, FH - 2)
				if g.fence[y][x] || bat_at(g, x, y) >= 0 {continue}
				return
			}
		}
		g.x, g.y = spot(g)
		g.px, g.py = g.x, g.y
		for i in 0 ..< swarm(g.cave) {
			for {
				x, y := spot(g)
				if max(abs(x - g.x), abs(y - g.y)) < 3 {continue}
				g.bat[i] = {on = true, x = x, y = y, px = x, py = y}
				break
			}
		}
		g.killed, g.moves, g.jumps, g.bonus, g.down, g.clear = 0, 0, 0, 0, false, false
		if outlook(g, 2) > 0 {return}
	}
}

bat_at :: proc(g: ^Game, x, y: int) -> int {
	for b, i in g.bat {if b.on && b.x == x && b.y == y {return i}}
	return -1
}

// One turn: you, then every bat in order.
turn :: proc(g: ^Game, dx, dy: int, jump := false) -> (e: Events) {
	if g.down || g.clear || g.over {return}
	g.moves += 1
	g.px, g.py = g.x, g.y
	for &b in g.bat {b.px, b.py, b.fell = b.x, b.y, false}
	if jump {
		g.jumps += 1
		e += {.Jumped}
		g.x, g.y = 1 + roll(g, FW - 2), 1 + roll(g, FH - 2)
	} else {
		e += {.Moved}
		g.x += clamp(dx, -1, 1)
		g.y += clamp(dy, -1, 1)
	}
	if g.fence[g.y][g.x] {return e + {.Fence} + die(g)}
	if bat_at(g, g.x, g.y) >= 0 {return e + {.Bitten} + die(g)}
	for &b in g.bat {
		if !b.on {continue}
		x := b.x + clamp(g.x - b.x, -1, 1)
		y := b.y + clamp(g.y - b.y, -1, 1)
		hit := g.fence[y][x]
		other := bat_at(g, x, y) >= 0
		b.x, b.y = x, y
		if x == g.x && y == g.y {return e + {.Bitten} + die(g)}
		if hit || other {
			b.on, b.fell = false, true
			g.killed += 1
			g.score += 10
			e += {hit ? .Zapped_Bat : .Bumped_Bat}
		}
	}
	if left(g) == 0 {
		g.clear = true
		g.bonus = 20 * g.cave
		if g.jumps == 0 {g.bonus += 50}
		if g.moves <= g.killed {g.bonus += 50}
		g.score += g.bonus
		e += {.Cleared}
	}
	return
}

@(private)
die :: proc(g: ^Game) -> Events {
	g.lives -= 1
	g.down = true
	if g.lives <= 0 {g.over = true; return {.Over}}
	return {}
}

// After a cave is cleared, or a life is lost.
next :: proc(g: ^Game) {
	if g.over || !g.down && !g.clear {return}
	if g.clear {g.cave += 1}
	begin(g)
}

// The most bats that can be got rid of in so many turns, plus one; 0 when every way is death.
outlook :: proc(g: ^Game, deep: int) -> int {
	best := 0
	for dy in -1 ..= 1 {for dx in -1 ..= 1 {best = max(best, judge(g, dx, dy, deep))}}
	return best
}

judge :: proc(g: ^Game, dx, dy, deep: int) -> int {
	if g.fence[g.y + dy][g.x + dx] {return 0}
	c := g^
	turn(&c, dx, dy)
	if c.down {return 0}
	if c.clear || deep <= 1 {return 1 + c.killed - g.killed}
	more := outlook(&c, deep - 1)
	return more == 0 ? 0 : more + c.killed - g.killed
}
