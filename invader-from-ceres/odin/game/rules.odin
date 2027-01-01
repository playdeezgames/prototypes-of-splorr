package invader_from_ceres

// Invader from Ceres, after Michael Prescott's "Galaxia" for the Apple (SoftSide, May 1981). The listing's Crinoids
// were plants that meant to do away with animal life; here they are the Cereals of the dwarf planet Ceres, and the
// front rank is Chet-Os, the cereal from the author's cartoon, The Adventures of Chet Wakely. From the listing: ranks that wander, a few at a time that swoop after the base and
// shoot, a flier that gets to the bottom comes back with reinforcements, fliers worth ten times as much as the rest,
// and five hits before the sixth is the last. New here: Chet-Os are worth double, bolts that take time to fly, and waves that get harder.

import "core:math"

W :: 512
TOP :: 24
FLOOR :: 404 // the base's own height
COLS :: 8
ROWS :: 5
GAP_X :: 44
GAP_Y :: 30
HITS :: 5
V :: [2]f32

Kind :: enum {Chet_Os, Corn_Flake, Puffed_Rice, Wheat_Square, Oat}
// Each rank is a cereal; the Chet-Os are at the top.
kind :: proc(row: int) -> Kind {return Kind(row)}

Event :: enum {Fired, Killed, Killed_Flier, Swooped, Spat, Hit, Back, Wave, Over}
Events :: bit_set[Event]

Flier :: struct {
	on:     bool,
	col:    int,
	row:    int,
	at:     V,
	drift:  f32, // sideways speed
	t:      f32,
	spits:  int,
}

Bolt :: struct {
	on: bool,
	at: V,
	v:  V,
}

Game :: struct {
	level:   int, // 0 to 2
	wave:    int,
	alive:   [ROWS][COLS]bool,
	origin:  V, // of the ranks: the top left Cereal
	going:   V, // where they wander to
	t:       f32,
	rest:    f32, // before the next swoop
	flier:   [8]Flier,
	shot:    Bolt,
	spit:    [12]Bolt,
	x:       f32, // the base
	safe:    f32, // seconds it cannot be hit
	hits:    int,
	score:   int,
	shots:   int,
	struck:  int,
	over:    bool,
	pause:   f32, // between waves
	rng:     u64,
}

roll :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return f32((g.rng >> 11) % 1000003) / 1000003
}

start :: proc(g: ^Game, level: int, seed: u64) {
	g^ = {level = level, rng = seed | 1, x = W / 2}
	for _ in 0 ..< 8 {roll(g)}
	muster(g)
}

// The ranks for the next wave: two rows at first, a row more every second wave, up to five.
muster :: proc(g: ^Game) {
	g.wave += 1
	g.alive = {}
	for r in 0 ..< min(2 + g.level / 2 + (g.wave - 1) / 2 + 1, ROWS) {for c in 0 ..< COLS {g.alive[r][c] = true}}
	g.origin = {102, TOP + 24}
	g.going = g.origin
	g.rest = 2.5
	g.flier, g.shot, g.spit = {}, {}, {}
}

place :: proc(g: ^Game, r, c: int) -> V {
	return g.origin + {f32(c * GAP_X), f32(r * GAP_Y)} + {0, math.sin(g.t * 2 + f32(c) * 0.8) * 3}
}

count :: proc(g: ^Game) -> (n: int) {
	for r in g.alive {for a in r {n += int(a)}}
	return
}
flying :: proc(g: ^Game) -> (n: int) {
	for f in g.flier {n += int(f.on)}
	return
}

heat :: proc(g: ^Game) -> f32 {return f32(g.level) * 0.5 + f32(min(g.wave - 1, 9)) * 0.2}

// A Cereal is worth 10, and a flier 100; Chet-Os double, and all of them more at the higher levels.
worth :: proc(g: ^Game, row: int, flier: bool) -> int {return (flier ? 100 : 10) * (kind(row) == .Chet_Os ? 2 : 1) * (g.level + 1)}

fire :: proc(g: ^Game) -> bool {
	if g.shot.on || g.over || g.pause > 0 || g.safe > 1.2 {return false}
	g.shot = {true, {g.x, FLOOR - 10}, {0, -620}}
	g.shots += 1
	return true
}

close :: proc(a, b: V, dx, dy: f32) -> bool {return abs(a.x - b.x) < dx && abs(a.y - b.y) < dy}

hit :: proc(g: ^Game, e: ^Events) {
	if g.safe > 0 || g.over {return}
	g.hits += 1
	g.safe = 2.2
	e^ += {.Hit}
	if g.hits > HITS {g.over = true; e^ += {.Over}}
}

// move is -1, 0 or 1, or anything between for a finger.
step :: proc(g: ^Game, move: f32, trigger: bool, dt: f32) -> (e: Events) {
	if g.over {return}
	g.t += dt
	g.safe = max(g.safe - dt, 0)
	g.x = clamp(g.x + clamp(move, -1, 1) * 270 * dt, 16, W - 16)
	if g.pause > 0 {
		g.pause -= dt
		if g.pause <= 0 {muster(g); e += {.Wave}}
		return
	}
	if trigger && fire(g) {e += {.Fired}}
	h := heat(g)
	// the ranks wander
	d := g.going - g.origin
	n := math.sqrt(d.x * d.x + d.y * d.y)
	if n < 2 {g.going = {20 + roll(g) * (W - 40 - f32(COLS - 1) * GAP_X), TOP + 12 + roll(g) * 46}} else {g.origin += d / n * min((26 + 14 * h) * dt, n)}
	// somebody swoops
	g.rest -= dt
	left := count(g)
	most := min(2 + int(h * 1.6), len(g.flier))
	if g.rest <= 0 && left > 0 && flying(g) < most {
		k := int(roll(g) * f32(left))
		pick: for r in 0 ..< ROWS {
			for c in 0 ..< COLS {
				if !g.alive[r][c] {continue}
				if k > 0 {k -= 1; continue}
				for &f in g.flier {
					if f.on {continue}
					f = {on = true, col = c, row = r, at = place(g, r, c), spits = 1 + int(h)}
					g.alive[r][c] = false
					e += {.Swooped}
					break
				}
				break pick
			}
		}
		g.rest = (0.9 + roll(g) * 1.6) / (1 + h * 0.6)
	}
	for &f in g.flier {
		if !f.on {continue}
		f.t += dt
		// up and over, then down after the base
		want := clamp((g.x - f.at.x) * 1.6, -1, 1) * (70 + 34 * h)
		f.drift += clamp(want - f.drift, -260 * dt, 260 * dt)
		down := f.t < 0.5 ? -50 + f.t * 240 : 105 + 26 * h
		f.at += V{f.drift + math.cos(f.t * 4) * 55, down} * dt
		f.at.x = clamp(f.at.x, 12, W - 12)
		if f.spits > 0 && f.at.y > 130 && f.at.y < 320 && roll(g) < 1.3 * dt {
			f.spits -= 1
			for &s in g.spit {
				if s.on {continue}
				s = {true, f.at + {0, 10}, {clamp(g.x - f.at.x, -60, 60) * 0.5, 190 + 26 * h}}
				e += {.Spat}
				break
			}
		}
		if close(f.at, {g.x, FLOOR}, 20, 14) {
			f.on = false
			hit(g, &e)
			continue
		}
		if f.at.y > FLOOR + 20 {
			// it got past: it goes back to its place, and the gaps in the ranks fill up
			f.on = false
			g.alive[f.row][f.col] = true
			extra := 1 + g.level
			for r in 0 ..< ROWS {
				for c in 0 ..< COLS {
					if extra > 0 && !g.alive[r][c] && !away(g, r, c) && roll(g) < 0.35 {g.alive[r][c] = true; extra -= 1}
				}
			}
			e += {.Back}
		}
	}
	if g.shot.on {
		g.shot.at += g.shot.v * dt
		if g.shot.at.y < TOP {g.shot.on = false}
		for &f in g.flier {
			if f.on && g.shot.on && close(f.at, g.shot.at, 14, 13) {
				f.on, g.shot.on = false, false
				g.score += worth(g, f.row, true)
				g.struck += 1
				e += {.Killed_Flier}
			}
		}
		for r in 0 ..< ROWS {
			for c in 0 ..< COLS {
				if g.alive[r][c] && g.shot.on && close(place(g, r, c), g.shot.at, 14, 11) {
					g.alive[r][c], g.shot.on = false, false
					g.score += worth(g, r, false)
					g.struck += 1
					e += {.Killed}
				}
			}
		}
	}
	for &s in g.spit {
		if !s.on {continue}
		s.at += s.v * dt
		if s.at.y > FLOOR + 16 {s.on = false}
		if close(s.at, {g.x, FLOOR}, 13, 9) {s.on = false; hit(g, &e)}
	}
	if !g.over && count(g) == 0 && flying(g) == 0 {g.pause = 2; g.spit = {}}
	return
}

away :: proc(g: ^Game, r, c: int) -> bool {
	for f in g.flier {if f.on && f.row == r && f.col == c {return true}}
	return false
}
