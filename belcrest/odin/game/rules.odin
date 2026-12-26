package belcrest

import "core:math"

// Belcrest, after "Computer Space" by William Edmunds (SoftSide, January 1981): turn, thrust and fire at a pirate
// ship before the clock runs out. The listing's pixels, 280 by 155, all edges joined; its loop is taken as twelve
// turns a second. Pure rules.

W, H :: 280, 155
TICK :: f32(1) / 12
TIME :: 90.0 // seconds
TURN :: 2.6 // radians a second
THRUST :: 75.0
FASTEST :: 130.0
TORPEDO :: 5 / TICK // on top of the ship's own speed
RANGE :: 15 * TICK // seconds
PIRATE :: 3 / TICK
Level :: enum u8 {Easy, Listing, Hard}

Input :: struct {
	left, right, thrust, fire: bool,
}

Shot :: struct {
	at, v: [2]f32,
	left:  f32, // seconds
}

Game :: struct {
	level:   Level,
	at, v:   [2]f32,
	angle:   f32, // 0 to the right, growing clockwise
	mine:    Shot,
	reload:  f32,
	spin:    f32, // after being hit
	pirate:  [2]f32,
	pv:      [2]f32,
	think:   f32,
	theirs:  Shot,
	hurt:    f32, // the pirate is a new one
	score:   [2]int,
	time:    f32,
	over:    bool,
	rng:     u64,
}

Event :: enum u8 {Fired, Answered, Hit, Struck, Over}
Events :: bit_set[Event;u8]

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n)) // int is 32 bits in wasm
}

start :: proc(g: ^Game, level: Level, seed: u64) {
	g^ = {level = level, at = {100, 80}, pirate = {207, 52}, time = TIME, think = 0.5, rng = seed * 0x9E3779B97F4A7C15 | 1}
	for _ in 0 ..< 4 {rnd(g, 2)}
}

wrap :: proc(p: [2]f32) -> [2]f32 {
	q := p
	if q.x < 0 {q.x += W} else if q.x >= W {q.x -= W}
	if q.y < 0 {q.y += H} else if q.y >= H {q.y -= H}
	return q
}

// The short way from a to b.
toward :: proc(a, b: [2]f32) -> [2]f32 {
	d := b - a
	if d.x > W / 2 {d.x -= W} else if d.x < -W / 2 {d.x += W}
	if d.y > H / 2 {d.y -= H} else if d.y < -H / 2 {d.y += H}
	return d
}

length :: proc(v: [2]f32) -> f32 {return math.sqrt(v.x * v.x + v.y * v.y)}
heading :: proc(a: f32) -> [2]f32 {return {math.cos(a), math.sin(a)}}

// Where to shoot to meet something at d moving at v, with a shot of that speed.
lead :: proc(d, v: [2]f32, speed: f32) -> [2]f32 {
	t := length(d) / speed
	for _ in 0 ..< 3 {t = length(d + v * t) / speed}
	return d + v * t
}

SHOT_SPEED := [Level]f32{.Easy = 62, .Listing = 80, .Hard = 92}
// Line 190: every sixteen turns it may fire.
THINK :: 16 * TICK

step :: proc(g: ^Game, in_: Input, dt: f32) -> (e: Events) {
	if g.over {return}
	g.time -= dt
	if g.time <= 0 {
		g.time, g.over = 0, true
		return {.Over}
	}
	g.reload -= dt
	g.hurt = max(g.hurt - dt, 0)
	// the ship
	if g.spin > 0 {
		g.spin -= dt
		g.angle += 5 * dt
	} else {
		if in_.left {g.angle -= TURN * dt}
		if in_.right {g.angle += TURN * dt}
		if in_.thrust {
			g.v += heading(g.angle) * THRUST * dt
			if s := length(g.v); s > FASTEST {g.v *= FASTEST / s}
		}
		if in_.fire && g.mine.left <= 0 && g.reload <= 0 {
			d := heading(g.angle)
			g.mine = {wrap(g.at + d * 8), g.v + d * TORPEDO, RANGE}
			g.reload = 0.25
			e += {.Fired}
		}
	}
	g.at = wrap(g.at + g.v * dt)
	// the pirate
	g.pirate = wrap(g.pirate + g.pv * dt)
	g.think -= dt
	if g.think <= 0 {
		g.think += THINK
		g.pv = {f32(rnd(g, 3) - 1), f32(rnd(g, 3) - 1)} * PIRATE
		d := toward(g.pirate, g.at)
		// 190: far off, it mostly holds its fire; 200: ahead, it gives you a chance
		far := length(d) > 80 && rnd(g, 5) > 0
		kind := g.score[1] > g.score[0] && rnd(g, 3) > 0
		if g.level == .Hard {far = far && rnd(g, 3) > 0}
		if g.level == .Easy && rnd(g, 3) == 0 {kind = true}
		if g.theirs.left <= 0 && !far && !kind && g.spin <= 0 {
			// 210: the listing aims where you will be in five turns, however far you are; hard aims true
			a := g.level == .Easy ? d : g.level == .Listing ? d + g.v * 5 * TICK : lead(d, g.v, SHOT_SPEED[.Hard])
			// nobody's aim is perfect
			a += [2]f32{-a.y, a.x} * f32(rnd(g, 201) - 100) / 100 * (g.level == .Easy ? 0.2 : 0.16)
			if l := length(a); l > 1 {
				g.theirs = {g.pirate, a / l * SHOT_SPEED[g.level], g.level == .Easy ? 1.6 : 1.5}
				e += {.Answered}
			}
		}
	}
	// the shots
	if g.mine.left > 0 {
		g.mine.left -= dt
		g.mine.at = wrap(g.mine.at + g.mine.v * dt)
		if d := toward(g.pirate, g.mine.at); g.hurt <= 0 && abs(d.x) < 9.5 && abs(d.y) < 5.5 {
			g.score[0] += 1
			g.mine.left, g.hurt = 0, 1.2
			e += {.Hit}
		}
	}
	if g.theirs.left > 0 {
		g.theirs.left -= dt
		g.theirs.at = wrap(g.theirs.at + g.theirs.v * dt)
		if d := toward(g.at, g.theirs.at); g.spin <= 0 && abs(d.x) < 6 && abs(d.y) < 6 {
			// 470: it stops you dead and turns you round
			g.score[1] += 1
			g.theirs.left, g.spin, g.v = 0, 0.8, {}
			e += {.Struck}
		}
	}
	return
}
