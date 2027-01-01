package volleyball

// Volleyball, after Jim Hilger's program for the Apple (SoftSide, July 1981). Two a side, seen from the side, each in a
// zone they cannot leave. Lengths are the listing's (a court 280 wide, the net at 139.5) and time is in its ticks. A
// ball that comes down near a player is hit by itself: near the middle cleanly, further out badly. New here: where
// the ball meets you decides how far it goes (in the listing that was luck), the server picks the strength, and the
// computer can play a side.

import "core:math"

WIDE :: 280
NET :: 139.5
NET_TOP :: 90
HIT_Y :: 105 // the height at which hands meet the ball
GRAVITY :: 4
CLEAN :: 7
REACH :: 12
SPEED :: 11 // a tick, for everyone but the lower computers
RATE :: 9 // ticks a second

// left back, left front, right front, right back
LOW := [4]f32{5, 94, 145, 194}
HIGH := [4]f32{88, 134, 185, 275}
SERVE_X := [2]f32{85, 194}

PACE := [4]f32{SPEED, 6, 8, SPEED} // by level of computer
STRAY := [4]f32{0, 10, 7.5, 5.5}

Event :: enum {Served, Clean, Poor, Net, Ground, Out, Four, Point, Side_Out, Won}
Events :: bit_set[Event]

Phase :: enum {Serve, Rally, Dead, Over}

Game :: struct {
	phase:  Phase,
	x:      [4]f32,
	dir:    [4]f32, // held keys: -1, 0 or 1
	goal:   [4]f32, // where a finger points, or below 0
	brain:  [2]int, // 0 people, 1 to 3 a computer
	bx, by: f32,
	vx, vy: f32,
	serving: int,
	last:   int, // the side that hit it last
	hits:   int, // in a row, by that side
	score:  [2]int,
	target: int, // points to win, two clear
	winner: int,
	rally:  int, // times over the net... and every other hit
	wait:   f32,
	plan:   [2]f32, // where a computer wants to stand
	planned: bool,
	rng:    u64,
}

rnd :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return f32((g.rng >> 11) % 100000) / 100000
}

start :: proc(g: ^Game, seed: u64, brain: [2]int, target: int) {
	g^ = {rng = seed | 1, brain = brain, target = target}
	for _ in 0 ..< 8 {rnd(g)}
	g.x = {45, 114, 165, 235}
	g.goal = -1
	g.serving = int(rnd(g) * 2)
	ready(g)
}

ready :: proc(g: ^Game) {
	g.phase = .Serve
	g.hits, g.rally = 0, 0
	g.last = g.serving
	g.bx, g.by = SERVE_X[g.serving], 98
	g.vx, g.vy = 0, 0
	g.wait = 9
	g.planned = false
	g.goal = -1
}

// strength 0 to 1: the listing's 5 to 13 a tick, which it left to luck
serve :: proc(g: ^Game, strength: f32) -> Events {
	if g.phase != .Serve {return {}}
	side: f32 = g.serving == 0 ? 1 : -1
	g.vx = side * (5 + 8 * clamp(strength, 0, 1))
	g.vy = -26
	g.phase = .Rally
	g.planned = false
	return {.Served}
}

// Ticks until the ball next comes down to the hands, and where; net included.
landing :: proc(g: ^Game) -> (x, t: f32) {
	t = (-g.vy + math.sqrt(max(g.vy * g.vy + 2 * GRAVITY * (HIT_Y - g.by), 0))) / GRAVITY
	x = g.bx + g.vx * t
	if g.vx != 0 && (g.bx < NET) != (x < NET) {
		edge: f32 = g.vx > 0 ? NET - 4.5 : NET + 4.5
		n := (edge - g.bx) / g.vx
		if n < 0 {n = 0}
		if g.by + g.vy * n + GRAVITY * n * n / 2 > NET_TOP {x = edge - g.vx * (t - n)}
	}
	return
}

// How fast a clean hit leaves: o is how far the ball is ahead of the player, toward the net.
swing :: proc(o, luck: f32) -> f32 {
	return 4 + 8 * (0.8 * clamp((o + CLEAN) / (2 * CLEAN), 0, 1) + 0.2 * luck)
}

lose :: proc(g: ^Game, side: int) -> (e: Events) {
	won := 1 - side
	if g.serving == won {g.score[won] += 1; e += {.Point}} else {e += {.Side_Out}}
	g.serving = won
	g.phase = .Dead
	g.wait = 14
	if g.score[won] >= g.target && g.score[won] - g.score[side] >= 2 {g.phase = .Over; g.winner = won; e += {.Won}}
	return
}

touch :: proc(g: ^Game) -> (e: Events) {
	side := g.bx < NET ? 0 : 1
	ahead: f32 = side == 0 ? 1 : -1
	who, near := -1, f32(REACH)
	for i in side * 2 ..< side * 2 + 2 {if d := abs(g.bx - g.x[i]); d < near {who, near = i, d}}
	if who < 0 {return}
	g.by = HIT_Y
	o := (g.bx - g.x[who]) * ahead
	if near < CLEAN {
		g.vx, g.vy = ahead * swing(o, rnd(g)), -26
		e += {.Clean}
	} else {
		// a bad one goes low, and not always forward
		g.vx, g.vy = ahead * (2 + (rnd(g) * 2 - 1) * 8), -18
		e += {.Poor}
	}
	g.hits = g.last == side ? g.hits + 1 : 1
	g.last = side
	g.rally += 1
	g.planned = false
	if g.hits > 3 {e += {.Four}; e += lose(g, side)}
	return
}

// dt in ticks, small
tick :: proc(g: ^Game, dt: f32) -> (e: Events) {
	if g.phase == .Over {return}
	think(g, dt)
	for i in 0 ..< 4 {
		v: f32 = SPEED
		if b := g.brain[i / 2]; b > 0 {v = PACE[b]}
		if g.phase == .Serve && i == (g.serving == 0 ? 0 : 3) {
			// the server walks to the line by themself
			g.x[i] += clamp(SERVE_X[g.serving] - (g.serving == 0 ? f32(4) : -4) - g.x[i], -v * dt, v * dt)
			continue
		}
		if g.dir[i] != 0 {g.x[i] += g.dir[i] * v * dt; g.goal[i] = -1} else if g.goal[i] >= 0 {
			g.x[i] += clamp(g.goal[i] - g.x[i], -v * dt, v * dt)
		}
		g.x[i] = clamp(g.x[i], LOW[i], HIGH[i])
	}
	switch g.phase {
	case .Serve:
		g.wait = max(g.wait - dt, 0)
		if g.brain[g.serving] > 0 && g.wait <= 0 {return serve(g, 0.1 + 0.75 * rnd(g))}
	case .Dead:
		g.wait -= dt
		if g.by < 115 {g.vy += GRAVITY * dt; g.bx += g.vx * dt; g.by = min(g.by + g.vy * dt, 115)}
		if g.wait <= 0 {ready(g)}
	case .Rally:
		was := g.by
		nx := g.bx + g.vx * dt
		ny := g.by + g.vy * dt + GRAVITY * dt * dt / 2
		g.vy += GRAVITY * dt
		if ny > NET_TOP && abs(nx - NET) < 4.5 && (nx - g.bx) * (NET - g.bx) > 0 {nx = g.bx; g.vx = -g.vx; e += {.Net}; g.planned = false}
		g.bx, g.by = nx, ny
		side := nx < NET ? 0 : 1
		if nx < 4 || nx > WIDE - 4 {
			// past the end: the side that sent it there loses it
			e += {.Out}
			e += lose(g, g.last)
			return
		}
		if g.vy > 0 && was <= HIT_Y && ny > HIT_Y {
			e += touch(g)
			if .Clean in e || .Poor in e {return}
		}
		if ny > 114 {e += {.Ground}; e += lose(g, side)}
	case .Over:
	}
	return
}

// The computer: on each new flight it picks one place for the man whose ball it is. Lower levels are slower and stray.
think :: proc(g: ^Game, dt: f32) {
	if g.phase != .Rally {
		for side in 0 ..< 2 {if g.brain[side] > 0 {home(g, side)}}
		return
	}
	if g.planned {return}
	g.planned = true
	x, _ := landing(g)
	for side in 0 ..< 2 {
		b := g.brain[side]
		if b == 0 {continue}
		home(g, side)
		if (x < NET ? 0 : 1) != side {continue}
		ahead: f32 = side == 0 ? 1 : -1
		if g.last != side && b > 1 && (x < 0 || x > WIDE) {continue} // let it go out
		back, front := side == 0 ? 0 : 3, side == 0 ? 1 : 2
		who := abs(x - clamp(x, LOW[front], HIGH[front])) < abs(x - clamp(x, LOW[back], HIGH[back])) ? front : back
		// where to send it: over the net, or up to the front man while there are hits to spare
		far := abs(x - NET)
		aim := far + 20 + rnd(g) * 100
		if g.last != side || g.hits < 2 {if far > 90 && rnd(g) < 0.5 {aim = far - 25}}
		u := clamp((aim / 13 - 4) / 8, 0.05, 0.9)
		o := clamp((u - 0.1) / 0.8, 0, 1) * 2 * CLEAN - CLEAN
		stray := STRAY[b]
		err := (rnd(g) + rnd(g) + rnd(g) - 1.5) * 2 * stray * 0.8
		g.goal[who] = clamp(x - ahead * (o * 0.8) + err, LOW[who], HIGH[who])
	}
}

home :: proc(g: ^Game, side: int) {
	if side == 0 {g.goal[0], g.goal[1] = 45, 112} else {g.goal[3], g.goal[2] = 235, 167}
}
