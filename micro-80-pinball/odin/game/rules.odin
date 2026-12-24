package micro_80_pinball

// Micro-80 Pinball. After "Micro-80 Pinball Machine" by Garth Jensen (SoftSide, July 1980): four tables with two
// flippers, and a harder way to play each.
// From the listing: targets marked 2 to 9 worth ten times their number; Random Targets, where a target that is hit
// moves, and some move whenever a ball is lost; Wipeout, four rows of 3, 5, 7 and 9 that wear away, go all at once
// when few are left, and creep toward the flippers; a safari in which hits raise what the hunter holds, and hits and
// lost balls bring the elephant nearer, with two snakes in the way; the rating by points a ball.
// Changed: the listing's ball goes in straight lines and slants at random. Here it falls, rolls and is thrown by
// flippers that stay up as long as they are held, and it starts from a plunger. The hunter holds a camera, and the
// safari goes on after a good picture, with the elephant starting nearer. The rows of Wipeout are twelve bricks, not
// 54 figures, and a wall that is cleared is followed by another, lower one. The harder way has shorter flippers and a steeper table.

import "core:math"
import "core:math/linalg"

V :: [2]f32

Table :: enum u8 {
	Classic,
	Random,
	Wipeout,
	Safari,
}

// The table, in pixels: the field, and the lane at its right with the plunger.
LEFT :: f32(16)
RIGHT :: f32(284) // of the field; the lane is beyond
LANE :: f32(304) // its far wall
TOP :: f32(12)
FLOOR :: f32(476)
GATE :: f32(96) // the wall between field and lane starts here
R :: f32(5) // the ball
MID :: (LEFT + RIGHT) / 2
PIVOT :: f32(62) // from the middle
HINGE :: f32(418)
REST :: f32(0.48)
SWING :: f32(18) // radians a second
BALLS :: 5
SUB :: f32(1.0 / 400)
FASTEST :: f32(1100)

Bumper :: struct {
	p:   V,
	r:   f32,
	n:   int, // worth ten times this
	lit: f32, // seconds since it was hit, counted down
}

ROWS :: 4
ACROSS :: 12
FIGURE := [ROWS]int{9, 7, 5, 3}
BRICK :: V{(RIGHT - LEFT) / ACROSS, 14}
FEW :: 2 // bricks: with no more than this left, the row goes

SHOTS :: 5 // hits that raise the camera
STRIDES :: 18 // steps the elephant has to go

Event :: enum u8 {
	Launch,
	Bump,
	Wall,
	Flip,
	Brick,
	Row,
	Creep,
	Move,
	Raise,
	Photo,
	Step,
	Snake,
	Lost,
	Over,
	Perfect,
}

End :: enum u8 {
	Going,
	Out, // of balls
	Trampled,
}

Game :: struct {
	table:        Table,
	hard:         bool,
	score:        int,
	ball:         int, // 1 ..
	p, v:         V,
	in_lane:      bool, // waiting on the plunger, or climbing
	waiting:      bool,
	pull:         f32, // 0 to 1
	pulling:      bool,
	held:         [2]bool,
	angle:        [2]f32, // REST down to -REST
	bumps:        [dynamic; 10]Bumper,
	bricks:       [ROWS][ACROSS]bool,
	crept:        int,
	cleared:      int, // walls
	raised:       int,
	strides:      int, // left
	photos:       int,
	snakes:       [2]V,
	snake_v:      [2]f32,
	still:        f32, // how long the ball has hardly moved
	t:            f32,
	carry:        f32,
	events:       bit_set[Event;u32],
	end:          End,
	rng:          u64,
}

roll :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return f32((g.rng >> 20) % 100000) / 100000
}

gravity :: proc(g: ^Game) -> f32 {return g.hard ? 620 : 480}
flipper :: proc(g: ^Game) -> f32 {return g.hard ? 42 : 49}

start :: proc(g: ^Game, table: Table, hard: bool, seed: u64) {
	g^ = Game{table = table, hard = hard, rng = seed | 1, ball = 1}
	for _ in 0 ..< 5 {roll(g)}
	g.angle = {REST, REST}
	switch table {
	case .Classic:
		at := [8]V{{90, 230}, {210, 230}, {60, 170}, {240, 170}, {150, 200}, {110, 120}, {190, 120}, {150, 70}}
		for p, i in at {append(&g.bumps, Bumper{p = p, r = i == 7 ? 13 : 15, n = i + 2})}
	case .Random:
		for n in 1 ..= 9 {
			append(&g.bumps, Bumper{p = {-100, -100}, r = 14, n = n})
			place(g, n - 1)
		}
	case .Wipeout:
		g.bricks = true
	case .Safari:
		g.strides = STRIDES
		g.snakes = {{80, 235}, {200, 300}}
		g.snake_v = {45, -60}
	}
	new_ball(g)
}

place :: proc(g: ^Game, i: int) {
	for _ in 0 ..< 200 {
		p := V{LEFT + 26 + roll(g) * (RIGHT - LEFT - 52), 62 + roll(g) * 230}
		ok := linalg.distance(p, g.p) > 40
		for b, k in g.bumps {if k != i && linalg.distance(b.p, p) < b.r * 2 + 16 {ok = false}}
		if ok {
			g.bumps[i].p = p
			return
		}
	}
}

new_ball :: proc(g: ^Game) {
	g.p = {(RIGHT + LANE) / 2, 440}
	g.v = 0
	g.in_lane, g.waiting, g.pulling, g.pull = true, true, false, 0
	g.still = 0
}

// The plunger: hold and let go.
pull :: proc(g: ^Game, on: bool) {
	if g.end != .Going || !g.waiting {return}
	if on {
		g.pulling = true
		return
	}
	if !g.pulling {return}
	g.pulling, g.waiting = false, false
	g.v = {0, -(620 + 320 * g.pull) * (g.hard ? 1.13 : 1)}
	g.pull = 0
	g.events += {.Launch}
}

flip :: proc(g: ^Game, side: int, on: bool) {
	if on && !g.held[side] && g.end == .Going {g.events += {.Flip}}
	g.held[side] = on
}

hinge :: proc(side: int) -> V {return {MID + (side == 0 ? -PIVOT : PIVOT), HINGE}}
tip :: proc(g: ^Game, side: int) -> V {
	a := g.angle[side]
	return hinge(side) + V{math.cos(a) * (side == 0 ? 1 : -1), math.sin(a)} * flipper(g)
}

// ---- time ----

step :: proc(g: ^Game, dt: f32) {
	if g.end != .Going {return}
	g.carry += min(dt, 0.05)
	for g.carry >= SUB && g.end == .Going {
		g.carry -= SUB
		tick(g)
	}
}

tick :: proc(g: ^Game) {
	g.t += SUB
	for &b in g.bumps {b.lit = max(b.lit - SUB, 0)}
	spin: [2]f32
	for s in 0 ..< 2 {
		was := g.angle[s]
		g.angle[s] = clamp(was + (g.held[s] ? -SWING : SWING * 0.7) * SUB, -REST, REST)
		spin[s] = (g.angle[s] - was) / SUB
	}
	if g.table == .Safari {
		for &p, i in g.snakes {
			p.x += g.snake_v[i] * SUB
			if p.x < LEFT + 24 && g.snake_v[i] < 0 || p.x > RIGHT - 24 && g.snake_v[i] > 0 {g.snake_v[i] = -g.snake_v[i]}
		}
	}
	if g.waiting {
		if g.pulling {g.pull = min(g.pull + SUB * 1.1, 1)}
		return
	}
	g.v.y += gravity(g) * SUB
	if s := linalg.length(g.v); s > FASTEST {g.v *= FASTEST / s}
	g.p += g.v * SUB
	walls(g)
	for s in 0 ..< 2 {flippers(g, s, spin[s])}
	switch g.table {
	case .Classic, .Random:
		for i in 0 ..< len(g.bumps) {
			b := g.bumps[i]
			if !bounce_off(g, b.p, b.r, 300) {continue}
			g.bumps[i].lit = 0.25
			g.score += 10 * b.n
			g.events += {.Bump}
			if g.table == .Random {
				place(g, i)
				g.events += {.Move}
			}
			break
		}
	case .Wipeout:
		wipeout(g)
	case .Safari:
		safari(g)
	}
	if g.in_lane && g.p.x < RIGHT - R {g.in_lane = false}
	if g.in_lane && g.p.y >= 440 && g.v.y > 0 {
		new_ball(g) // not hard enough: again, and no harm done
		return
	}
	if g.p.y > FLOOR + 10 {
		lose(g)
		return
	}
	// a ball that lies still where no flipper holds it gets a nudge
	if linalg.length(g.v) < 12 && !g.held[0] && !g.held[1] {g.still += SUB} else {g.still = 0}
	if g.still > 1 {
		g.v = {(roll(g) - 0.5) * 200, -160}
		g.still = 0
	}
}

lose :: proc(g: ^Game) {
	g.events += {.Lost}
	if g.table == .Random {for i in 0 ..< len(g.bumps) {if roll(g) < 0.5 {place(g, i)}}}
	if g.table == .Safari {
		stride(g)
		if g.end != .Going {return}
	}
	if g.ball == BALLS {
		g.end = .Out
		g.events += {.Over}
		return
	}
	g.ball += 1
	new_ball(g)
}

bounce :: proc(g: ^Game, n: V, give: f32) {
	d := linalg.dot(g.v, n)
	if d < 0 {g.v -= n * d * (1 + give)}
}

// Away from a round thing, with at least this speed. True for a hit.
bounce_off :: proc(g: ^Game, c: V, r: f32, kick: f32) -> bool {
	d := g.p - c
	l := linalg.length(d)
	if l >= r + R {return false}
	n := l > 0.01 ? d / l : V{0, -1}
	// never straight up and down for ever
	g.p = c + n * (r + R + 0.1)
	bounce(g, n, 0.8)
	along := linalg.dot(g.v, n)
	if along < kick {g.v += n * (kick - along)}
	g.v.x += (roll(g) - 0.5) * 30
	return true
}

line :: proc(g: ^Game, a, b: V, give: f32, r: f32 = 0) -> (hit: bool, along: f32) {
	ab := b - a
	along = clamp(linalg.dot(g.p - a, ab) / linalg.dot(ab, ab), 0, 1)
	c := a + ab * along
	d := g.p - c
	l := linalg.length(d)
	if l >= R + r || l < 0.001 {return}
	n := d / l
	hard := linalg.dot(g.v, n) < -120
	g.p = c + n * (R + r)
	bounce(g, n, give)
	if hard {g.events += {.Wall}}
	return true, along
}

// The fixed lines: the slopes to the flippers, the rounded top, and the wall of the lane.
WALLS := [?][2]V {
	{{LEFT, 372}, {MID - PIVOT, HINGE - 6}},
	{{RIGHT, 372}, {MID + PIVOT, HINGE - 6}},
	{{RIGHT, GATE}, {RIGHT, FLOOR + 40}},
	{{LEFT, 62}, {LEFT + 16, 30}},
	{{LEFT + 16, 30}, {LEFT + 52, TOP}},
	{{LANE - 52, TOP}, {LANE - 16, 30}},
	{{LANE - 16, 30}, {LANE, 62}},
}

walls :: proc(g: ^Game) {
	hit := false
	if g.p.x < LEFT + R {hit = g.v.x < -120; g.p.x = LEFT + R; bounce(g, {1, 0}, 0.6)}
	if g.p.x > LANE - R {hit = g.v.x > 120; g.p.x = LANE - R; bounce(g, {-1, 0}, 0.6)}
	if g.p.y < TOP + R {hit = g.v.y < -120; g.p.y = TOP + R; bounce(g, {0, 1}, 0.6)}
	if hit {g.events += {.Wall}}
	for w in WALLS {line(g, w[0], w[1], 0.45)}
	// the gate: out of the lane, never back in
	if !g.in_lane && g.p.x > RIGHT - R {
		g.p.x = RIGHT - R
		bounce(g, {-1, 0}, 0.5)
	}
}

flippers :: proc(g: ^Game, side: int, spin: f32) {
	h, e := hinge(side), tip(g, side)
	ab := e - h
	along := clamp(linalg.dot(g.p - h, ab) / linalg.dot(ab, ab), 0, 1)
	c := h + ab * along
	d := g.p - c
	l := linalg.length(d)
	if l >= R + 4 || l < 0.001 {return}
	n := d / l
	// how the flipper moves where it is touched
	w := side == 0 ? spin : -spin
	at := c - h
	m := V{-at.y * w, at.x * w}
	g.p = c + n * (R + 4)
	rel := linalg.dot(g.v - m, n)
	if rel < 0 {g.v -= n * rel * (abs(spin) > 1 ? 1.35 : 1.25)}
}

// ---- Wipeout ----

row_top :: proc(g: ^Game, row: int) -> f32 {return 70 + f32(row) * (BRICK.y + 4) + f32(g.crept) * 9}

brick_at :: proc(g: ^Game, row, i: int) -> (lo, hi: V) {
	lo = {LEFT + f32(i) * BRICK.x + 1, row_top(g, row)}
	return lo, lo + BRICK - {2, 0}
}

wipeout :: proc(g: ^Game) {
	for row in 0 ..< ROWS {
		top := row_top(g, row)
		if g.p.y < top - R || g.p.y > top + BRICK.y + R {continue}
		for i in 0 ..< ACROSS {
			if !g.bricks[row][i] {continue}
			lo, hi := brick_at(g, row, i)
			c := V{clamp(g.p.x, lo.x, hi.x), clamp(g.p.y, lo.y, hi.y)}
			d := g.p - c
			l := linalg.length(d)
			if l >= R {continue}
			n := l > 0.01 ? d / l : V{0, g.v.y > 0 ? -1 : 1}
			g.p = c + n * (R + 0.1)
			bounce(g, n, 0.45)
			g.bricks[row][i] = false
			g.score += 10 * FIGURE[row]
			g.events += {.Brick}
			left, all := 0, 0
			for r in g.bricks {for b in r {if b {all += 1}}}
			for b in g.bricks[row] {if b {left += 1}}
			if left > 0 && left <= FEW {
				g.bricks[row] = false
				g.score += 10 * FIGURE[row] * left
				g.events += {.Row}
				all -= left
			}
			if all == 0 {
				g.score += 1000
				g.cleared += 1
				g.crept = min(g.cleared * 2, 8)
				g.bricks = true
				g.p.y = max(g.p.y, row_top(g, ROWS) + 10)
				g.events += {.Perfect}
				return
			}
			if g.crept < 14 && roll(g) < 0.22 {
				g.crept += 1
				g.events += {.Creep}
			}
			return
		}
	}
}

// ---- Safari ----

CAMERA :: V{228, 118}
elephant :: proc(g: ^Game) -> V {return {46 + f32(STRIDES - g.strides) * 7.5, 122}}

stride :: proc(g: ^Game) {
	g.strides -= 1
	g.events += {.Step}
	if g.strides == 0 {
		g.end = .Trampled
		g.events += {.Over}
	}
}

safari :: proc(g: ^Game) {
	if bounce_off(g, CAMERA, 17, 260) {
		g.raised += 1
		g.score += 50
		g.events += {.Raise}
		if g.raised == SHOTS {
			g.photos += 1
			g.score += 500 + 50 * g.strides
			g.raised = 0
			g.strides = max(STRIDES - 2 * g.photos, 8)
			g.events += {.Photo}
		}
	}
	if bounce_off(g, elephant(g), 24, 260) {
		g.score += 10
		stride(g)
	}
	for s in g.snakes {if bounce_off(g, s, 9, 180) {
		g.score += 10
		g.events += {.Snake}
	}}
}

// By points a ball, as in the listing: 0 to 3.
rating :: proc(g: ^Game) -> int {
	each := g.score / max(g.ball, 1)
	bars := MARKS[g.table]
	n := 0
	for b in bars {if each >= b {n += 1}}
	return n
}
MARKS := [Table][3]int{.Classic = {200, 600, 1500}, .Random = {200, 600, 1500}, .Wipeout = {200, 500, 1000}, .Safari = {150, 400, 1000}}
